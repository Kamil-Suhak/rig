"""Unit tests for configs/bin/briefing-fetch."""

from __future__ import annotations

import importlib.machinery
import importlib.util
import io
import json
import os
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPT_PATH = REPO_ROOT / "configs" / "bin" / "briefing-fetch"


def _load_briefing_module():
    loader = importlib.machinery.SourceFileLoader("briefing_fetch", str(SCRIPT_PATH))
    spec = importlib.util.spec_from_loader(loader.name, loader)
    assert spec is not None
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


bf = _load_briefing_module()


SAMPLE_RSS = """<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <title>Arch Linux News</title>
    <item>
      <title>Manual intervention for &amp;quot;foo&amp;quot;</title>
      <link>https://archlinux.org/news/foo-intervention/</link>
      <pubDate>Fri, 18 Dec 2026 12:00:00 +0000</pubDate>
      <description>&lt;p&gt;Run &lt;code&gt;pacman -Syu&lt;/code&gt; &amp;amp; verify hooks.&lt;/p&gt;</description>
    </item>
    <item>
      <title>Duplicate title summary</title>
      <link>https://archlinux.org/news/dup-summary/</link>
      <pubDate>Thu, 17 Dec 2026 09:00:00 +0000</pubDate>
      <description>Duplicate title summary</description>
    </item>
  </channel>
</rss>
"""

SAMPLE_ATOM = """<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Google DeepMind</title>
  <entry>
    <title>Gemini Reasoning Update</title>
    <link rel="self" href="https://blog.google/self-link" />
    <link rel="alternate" href="https://blog.google/deepmind/gemini-reasoning/" />
    <published>2026-12-18T08:30:00Z</published>
    <summary type="html">&lt;div&gt;New &lt;b&gt;benchmarks&lt;/b&gt; across math &amp;amp; code.&lt;/div&gt;</summary>
  </entry>
</feed>
"""

SAMPLE_POE2_JSON = json.dumps(
    {
        "data": [
            {
                "id": 42,
                "slug": "dawn-of-the-hunt-patch-notes",
                "title": "0.2.0f Patch Notes",
                "createTime": "2026-12-18 18:00:00",
                "leadIn": "<p>Balance adjustments for <b>endgame</b> &amp; crafting.</p>",
            },
            {
                "id": 41,
                "slug": None,
                "title": "Server Maintenance Window",
                "createTime": "2026-12-17T10:15:00Z",
                "leadIn": None,
                "content": {
                    "type": "doc",
                    "content": [
                        {
                            "type": "paragraph",
                            "content": [
                                {"type": "text", "text": "Realms will restart for "},
                                {"type": "text", "text": "15 minutes."},
                            ],
                        },
                        {
                            "type": "paragraph",
                            "content": [
                                {"type": "text", "text": "No client download required."},
                            ],
                        },
                    ],
                },
            },
            {
                "id": 42,
                "slug": "dawn-of-the-hunt-patch-notes",
                "title": "Duplicate entry should be skipped",
                "createTime": "2026-12-18 18:00:00",
            },
        ]
    }
)


class SummaryAndParsingTests(unittest.TestCase):
    def test_clean_summary_strips_html_entities_and_truncates(self):
        raw = "<p>Affected by <a href='x'>CVE-1</a>, see (<code>foo</code>).</p><script>alert(1)</script>"
        self.assertEqual(bf._clean_summary(raw), "Affected by CVE-1, see (foo).")

        long_raw = "Word " * 40
        trimmed = bf._clean_summary(long_raw, max_len=140)
        self.assertLessEqual(len(trimmed), 140)
        self.assertTrue(trimmed.endswith("…"))
        self.assertFalse(trimmed.endswith(" …"))

    def test_clean_summary_suppresses_title_duplicate(self):
        self.assertEqual(bf._clean_summary("  Same Title ", title="Same Title"), "")

    def test_parse_rss_xml(self):
        feed = {"id": "arch", "label": "Arch"}
        items = bf._parse_rss_xml(SAMPLE_RSS, feed)
        self.assertEqual(len(items), 2)
        self.assertEqual(items[0]["sourceId"], "arch")
        self.assertEqual(items[0]["title"], 'Manual intervention for "foo"')
        self.assertEqual(items[0]["summary"], "Run pacman -Syu & verify hooks.")
        self.assertEqual(items[0]["date"], "18 Dec")
        self.assertEqual(items[1]["summary"], "")

    def test_parse_atom_xml_prefers_alternate_link(self):
        feed = {"id": "deepmind", "label": "DeepMind"}
        items = bf._parse_rss_xml(SAMPLE_ATOM, feed)
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["url"], "https://blog.google/deepmind/gemini-reasoning/")
        self.assertEqual(items[0]["summary"], "New benchmarks across math & code.")
        self.assertEqual(items[0]["date"], "18 Dec")

    def test_parse_poe2_json_leadin_and_prosemirror(self):
        feed = {"id": "poe2", "label": "PoE 2", "siteUrl": "https://pathofexile2.com/news"}
        items = bf._parse_poe2_json(SAMPLE_POE2_JSON, feed)
        self.assertEqual(len(items), 2)

        first, second = items[0], items[1]
        self.assertEqual(first["title"], "0.2.0f Patch Notes")
        self.assertEqual(first["url"], "https://pathofexile2.com/news/dawn-of-the-hunt-patch-notes")
        self.assertEqual(first["summary"], "Balance adjustments for endgame & crafting.")
        self.assertEqual(first["date"], "18 Dec")

        self.assertEqual(second["title"], "Server Maintenance Window")
        self.assertEqual(second["url"], "https://pathofexile2.com/news/41")
        self.assertEqual(second["summary"], "Realms will restart for 15 minutes. No client download required.")
        self.assertEqual(second["date"], "17 Dec")


class Poe2FallbackAndOverrideTests(unittest.TestCase):
    def test_poe2_uses_configured_rss_worker_when_reachable(self):
        feed = {"id": "poe2", "label": "PoE 2", "type": "poe2"}
        worker_rss = """<?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0"><channel><item>
            <title>Worker PoE2 Post</title>
            <link>https://pathofexile2.com/news/worker-post</link>
            <pubDate>Fri, 18 Dec 2026 20:00:00 +0000</pubDate>
            <description>Served via Cloudflare Worker</description>
        </item></channel></rss>""".encode("utf-8")

        calls: list[str] = []

        def fake_get(url: str, accept: str = "*/*", timeout: int = 8) -> bytes:
            calls.append(url)
            return worker_rss

        with mock.patch.object(bf, "_http_get", side_effect=fake_get):
            items = bf._fetch_poe2_feed(feed, poe2_rss_url="https://poe2-rss.example.workers.dev/rss.xml")

        self.assertEqual(calls, ["https://poe2-rss.example.workers.dev/rss.xml"])
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["title"], "Worker PoE2 Post")
        self.assertEqual(items[0]["summary"], "Served via Cloudflare Worker")

    def test_poe2_falls_back_to_internal_api_when_worker_fails(self):
        feed = {"id": "poe2", "label": "PoE 2", "type": "poe2"}
        calls: list[str] = []

        def fake_get(url: str, accept: str = "*/*", timeout: int = 8) -> bytes:
            calls.append(url)
            if "workers.dev" in url:
                raise OSError("worker unreachable")
            return SAMPLE_POE2_JSON.encode("utf-8")

        with mock.patch.object(bf, "_http_get", side_effect=fake_get):
            items = bf._fetch_poe2_feed(feed, poe2_rss_url="https://poe2-rss.example.workers.dev/rss.xml")

        self.assertEqual(
            calls,
            [
                "https://poe2-rss.example.workers.dev/rss.xml",
                bf.POE2_INTERNAL_API_URL,
            ],
        )
        self.assertEqual(len(items), 2)
        self.assertEqual(items[0]["title"], "0.2.0f Patch Notes")

    def test_poe2_env_overrides_config_url(self):
        with mock.patch.dict(os.environ, {"POE2_RSS_URL": "https://env.workers.dev/rss.xml"}, clear=False):
            _, url = bf._resolve_feeds_and_poe2_url({"poe2RssUrl": "https://cfg.workers.dev/rss.xml"})
            self.assertEqual(url, "https://env.workers.dev/rss.xml")

        with mock.patch.dict(os.environ, {}, clear=False):
            os.environ.pop("POE2_RSS_URL", None)
            _, url = bf._resolve_feeds_and_poe2_url({"poe2RssUrl": "https://cfg.workers.dev/rss.xml"})
            self.assertEqual(url, "https://cfg.workers.dev/rss.xml")


class ReadStateAndCliTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.cache_path = root / "briefing.json"
        self.seen_path = root / "briefing-seen.json"
        self.config_path = root / "config.json"

        self.sample_cache = {
            "items": [
                {
                    "sourceId": "arch",
                    "sourceLabel": "Arch",
                    "title": "Arch 1",
                    "summary": "Summary A",
                    "url": "https://archlinux.org/news/1/",
                    "date": "18 Dec",
                    "ts": 300.0,
                },
                {
                    "sourceId": "deepmind",
                    "sourceLabel": "DeepMind",
                    "title": "DM 1",
                    "summary": "Summary D",
                    "url": "https://blog.google/dm/1/",
                    "date": "17 Dec",
                    "ts": 200.0,
                },
                {
                    "sourceId": "poe2",
                    "sourceLabel": "PoE 2",
                    "title": "PoE 1",
                    "summary": "Summary P",
                    "url": "https://pathofexile2.com/news/1",
                    "date": "16 Dec",
                    "ts": 100.0,
                },
            ],
            "errors": [],
            "updatedAt": 1700000000,
        }
        self.cache_path.write_text(json.dumps(self.sample_cache), encoding="utf-8")

    def tearDown(self):
        self.tmp.cleanup()

    def _run_cli(self, argv: list[str]) -> dict:
        buf = io.StringIO()
        with (
            mock.patch.object(bf, "CACHE_PATH", self.cache_path),
            mock.patch.object(bf, "SEEN_PATH", self.seen_path),
            mock.patch.object(bf, "CONFIG_PATH", self.config_path),
            redirect_stdout(buf),
        ):
            code = bf.main(argv)
        self.assertEqual(code, 0)
        return json.loads(buf.getvalue())

    def test_mark_read_and_mark_all_read_never_hit_network(self):
        with mock.patch.object(bf, "_http_get", side_effect=AssertionError("network should not be called")):
            initial = self._run_cli([])
            self.assertEqual(initial["unreadCount"], 3)
            self.assertEqual(initial["unreadBySource"], {"arch": 1, "deepmind": 1, "poe2": 1})
            self.assertTrue(all(not it["seen"] for it in initial["items"]))

            after_one = self._run_cli(["--mark-read", "https://archlinux.org/news/1/"])
            self.assertEqual(after_one["unreadCount"], 2)
            self.assertEqual(after_one["unreadBySource"], {"arch": 0, "deepmind": 1, "poe2": 1})
            self.assertTrue(after_one["items"][0]["seen"])
            self.assertFalse(after_one["items"][1]["seen"])

            after_all = self._run_cli(["--mark-all-read"])
            self.assertEqual(after_all["unreadCount"], 0)
            self.assertEqual(after_all["unreadBySource"], {"arch": 0, "deepmind": 0, "poe2": 0})
            self.assertTrue(all(it["seen"] for it in after_all["items"]))

    def test_seen_list_is_capped_to_max_seen(self):
        urls = [f"https://example.com/item/{i}" for i in range(250)]
        saved = bf._mark_urls_seen(urls, self.seen_path)
        self.assertEqual(len(saved), bf.MAX_SEEN)
        self.assertEqual(saved[0], "https://example.com/item/50")
        self.assertEqual(saved[-1], "https://example.com/item/249")

        # Re-marking an old URL refreshes its recency to the tail
        saved2 = bf._mark_urls_seen(["https://example.com/item/50"], self.seen_path)
        self.assertEqual(len(saved2), bf.MAX_SEEN)
        self.assertEqual(saved2[-1], "https://example.com/item/50")


if __name__ == "__main__":
    unittest.main()
