#!/usr/bin/env python3
"""Compile theme-tinted SVG hyprcursor packs (Colloid, Graphite, Phinger, Rosé Pine)."""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path

HYPRCURSOR_UTIL = shutil.which("hyprcursor-util") or "/usr/bin/hyprcursor-util"
CURSOR_SRC_ROOT = Path(__file__).resolve().parent / "cursor-src"
ICONS_DIR = Path.home() / ".local" / "share" / "icons"

DEFAULT_PACK = "colloid"
DEFAULT_SIZE = 28


def cursor_theme_name(slug: str) -> str:
    clean = (slug or "custom").strip().lower()
    return f"aurora-{clean}"


def _blend(hex_a: str, hex_b: str, t: float) -> str:
    a = hex_a.lstrip("#")
    b = hex_b.lstrip("#")
    ra, ga, ba = int(a[0:2], 16), int(a[2:4], 16), int(a[4:6], 16)
    rb, gb, bb = int(b[0:2], 16), int(b[2:4], 16), int(b[4:6], 16)
    return f"#{round(ra * (1 - t) + rb * t):02x}{round(ga * (1 - t) + gb * t):02x}{round(ba * (1 - t) + bb * t):02x}"


def resolve_cursor_spec(c: dict[str, str], cursor_cfg: dict | None = None) -> dict[str, str | int]:
    cfg = cursor_cfg or {}
    pack = str(cfg.get("pack") or DEFAULT_PACK).strip().lower()
    if not (CURSOR_SRC_ROOT / pack / "hyprcursors").is_dir():
        pack = DEFAULT_PACK
    size = int(cfg.get("size") or DEFAULT_SIZE)
    # Visibility-first defaults if a preset omits explicit body/outline:
    # lifted elevated surface + bright aurora highlight so it never vanishes into bg.
    body = str(cfg.get("body") or _blend(c["bg_elevated_hi"], c["fg"], 0.14)).lower()
    outline = str(cfg.get("outline") or _blend(c["aurora_start"], c["fg"], 0.25)).lower()
    return {
        "pack": pack,
        "size": size,
        "body": body,
        "outline": outline,
        "accent1": str(cfg.get("accent1") or c["aurora_start"]).lower(),
        "accent2": str(cfg.get("accent2") or c["aurora_end"]).lower(),
        "danger": str(cfg.get("danger") or c["coral"]).lower(),
        "warn": str(cfg.get("warn") or c["amber"]).lower(),
        "ok": str(cfg.get("ok") or c["mint"]).lower(),
    }


def build_hyprcursor_theme(
    slug: str,
    display_name: str,
    c: dict[str, str],
    cursor_cfg: dict | None = None,
    icons_dir: Path = ICONS_DIR,
) -> tuple[str, int] | None:
    """Compile theme-tinted SVG hyprcursor theme into ~/.local/share/icons/aurora-<slug>."""
    if not Path(HYPRCURSOR_UTIL).is_file():
        return None

    spec = resolve_cursor_spec(c, cursor_cfg)
    pack_dir = CURSOR_SRC_ROOT / str(spec["pack"]) / "hyprcursors"
    if not pack_dir.is_dir():
        return None

    theme_name = cursor_theme_name(slug)
    size = int(spec["size"])
    tokens = {
        "__CURSOR_BODY__": str(spec["body"]),
        "__CURSOR_OUTLINE__": str(spec["outline"]),
        "__CURSOR_ACCENT1__": str(spec["accent1"]),
        "__CURSOR_ACCENT2__": str(spec["accent2"]),
        "__CURSOR_DANGER__": str(spec["danger"]),
        "__CURSOR_WARN__": str(spec["warn"]),
        "__CURSOR_OK__": str(spec["ok"]),
    }

    with tempfile.TemporaryDirectory(prefix="aurora-cursor-") as tmp:
        tmp_path = Path(tmp)
        src_dir = tmp_path / "src"
        out_dir = tmp_path / "out"
        cursors_dir = src_dir / "hyprcursors"
        cursors_dir.mkdir(parents=True)
        out_dir.mkdir(parents=True)

        (src_dir / "manifest.hl").write_text(
            f"name = {theme_name}\n"
            f"description = Aurora {spec['pack']} SVG cursor ({display_name})\n"
            "version = 0.3\n"
            "cursors_directory = hyprcursors\n",
            encoding="utf-8",
        )

        for shape_src in sorted(pack_dir.iterdir()):
            if not shape_src.is_dir():
                continue
            shape_dst = cursors_dir / shape_src.name
            shape_dst.mkdir()
            for f in shape_src.iterdir():
                if not f.is_file():
                    continue
                if f.suffix == ".svg":
                    txt = f.read_text(encoding="utf-8")
                    for tok, val in tokens.items():
                        txt = txt.replace(tok, val)
                    (shape_dst / f.name).write_text(txt, encoding="utf-8")
                else:
                    shutil.copy2(f, shape_dst / f.name)

        subprocess.run(
            [HYPRCURSOR_UTIL, "--create", str(src_dir), "-o", str(out_dir)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )

        compiled = out_dir / f"theme_{theme_name}"
        if not compiled.is_dir():
            candidates = [p for p in out_dir.iterdir() if p.is_dir()]
            if not candidates:
                return None
            compiled = candidates[0]

        icons_dir.mkdir(parents=True, exist_ok=True)
        dest = icons_dir / theme_name
        staging = icons_dir / f".{theme_name}.tmp"
        if staging.exists():
            shutil.rmtree(staging)
        shutil.copytree(compiled, staging)
        if dest.exists():
            shutil.rmtree(dest)
        staging.rename(dest)

    return theme_name, size
