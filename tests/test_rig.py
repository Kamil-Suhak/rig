#!/usr/bin/env python3
"""Comprehensive test suite for rig (Python CLIs, sync engine, and shell modules)."""

from __future__ import annotations

import base64
import http.server
import importlib.util
import json
import os
import py_compile
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPTS_DIR = REPO_ROOT / "scripts"
BIN_DIR = REPO_ROOT / "configs" / "bin"
WORK_BIN_DIR = REPO_ROOT / "workspaces" / "work" / "bin"

sys.path.insert(0, str(SCRIPTS_DIR))
sys.path.insert(0, str(BIN_DIR))

import local_state  # noqa: E402
import profile_groups  # noqa: E402


def load_extensionless_module(name: str, path: Path):
    """Load an extensionless Python CLI file as a module for unit testing."""
    spec = importlib.util.spec_from_loader(
        name,
        importlib.machinery.SourceFileLoader(name, str(path)),
    )
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def find_bash() -> str | None:
    """Locate GNU Bash 5 executable (preferring Git Bash on Windows over WSL shim)."""
    if os.name == "nt":
        for candidate in (
            r"C:\Program Files\Git\bin\bash.exe",
            r"C:\Program Files (x86)\Git\bin\bash.exe",
        ):
            if Path(candidate).is_file():
                return candidate
    found = shutil.which("bash")
    if found and os.name == "nt" and "system32" in found.lower():
        return None
    return found


def make_jwt(payload: dict, header: dict | None = None) -> str:
    """Create a base64url-encoded JWT token without signature verification."""
    hdr = header or {"alg": "HS256", "typ": "JWT"}

    def _enc(obj: dict) -> str:
        raw = json.dumps(obj, separators=(",", ":")).encode("utf-8")
        return base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")

    return f"{_enc(hdr)}.{_enc(payload)}.fakesig"


def init_git_repo(repo_dir: Path, initial_branch: str = "main", with_commit: bool = True) -> None:
    """Create an isolated sandbox git repository independent of host ~/.gitconfig."""
    repo_dir.mkdir(parents=True, exist_ok=True)
    subprocess.run(["git", "init", "-b", initial_branch, str(repo_dir)], check=True, capture_output=True)
    subprocess.run(["git", "-C", str(repo_dir), "config", "user.name", "Test User"], check=True, capture_output=True)
    subprocess.run(["git", "-C", str(repo_dir), "config", "user.email", "test@example.com"], check=True, capture_output=True)
    # Prevent host ~/.gitconfig core.hooksPath from running global hooks in temp test repos
    subprocess.run(["git", "-C", str(repo_dir), "config", "core.hooksPath", ".git/hooks"], check=True, capture_output=True)
    if with_commit:
        readme = repo_dir / "README.md"
        readme.write_text("# Sandbox\n", encoding="utf-8", newline="\n")
        subprocess.run(["git", "-C", str(repo_dir), "add", "README.md"], check=True, capture_output=True)
        subprocess.run(
            ["git", "-C", str(repo_dir), "commit", "-m", "chore: initial commit"],
            check=True,
            capture_output=True,
        )


def run_cli(script_path: Path, args: list[str], *, cwd: Path | None = None, env: dict[str, str] | None = None, stdin_text: str | None = None) -> subprocess.CompletedProcess[str]:
    """Run a Python CLI script using the active interpreter."""
    merged_env = os.environ.copy()
    merged_env["NO_COLOR"] = "1"
    if env:
        merged_env.update(env)
    kwargs: dict = {
        "cwd": str(cwd) if cwd else None,
        "env": merged_env,
        "capture_output": True,
        "text": True,
        "encoding": "utf-8",
        "errors": "replace",
    }
    if stdin_text is None:
        kwargs["stdin"] = subprocess.DEVNULL
    else:
        kwargs["input"] = stdin_text
    return subprocess.run([sys.executable, str(script_path), *args], **kwargs)


class TestSyntaxAndMetadata(unittest.TestCase):
    def test_python_files_compile(self) -> None:
        targets = [
            REPO_ROOT / "rig",
            SCRIPTS_DIR / "local_state.py",
            SCRIPTS_DIR / "profile_groups.py",
            BIN_DIR / "_rig_common.py",
            BIN_DIR / "st",
            BIN_DIR / "unpushed",
            BIN_DIR / "git-rig-diff",
            BIN_DIR / "jwt",
            BIN_DIR / "decide",
            BIN_DIR / "ask-helper",
            BIN_DIR / "p-helper",
            BIN_DIR / "workset",
            REPO_ROOT / "configs" / "git" / "hooks" / "validate_commit_msg.py",
            REPO_ROOT / "configs" / "skills" / "visualize" / "scripts" / "prepare-d2-svg.py",
            Path(__file__).resolve(),
        ]
        for path in targets:
            self.assertTrue(path.is_file(), f"Missing Python file: {path}")
            py_compile.compile(str(path), doraise=True)

    def test_shell_scripts_bash_syntax(self) -> None:
        bash = find_bash()
        self.assertIsNotNone(bash, "GNU Bash (Git Bash on Windows) is required to syntax-check shell files.")
        shell_files = [
            REPO_ROOT / "bootstrap.sh",
            REPO_ROOT / "configs" / "git" / "hooks" / "commit-msg",
            *sorted((REPO_ROOT / "configs" / "zsh").glob("*.zsh")),
            REPO_ROOT / "workspaces" / "personal" / "zsh" / "profile.zsh",
            REPO_ROOT / "workspaces" / "work" / "zsh" / "profile.zsh",
        ]
        for sf in shell_files:
            self.assertTrue(sf.is_file(), f"Missing shell file: {sf}")
            res = subprocess.run([bash, "-n", str(sf)], capture_output=True, text=True, encoding="utf-8", errors="replace")
            self.assertEqual(res.returncode, 0, f"bash -n failed for {sf}:\n{res.stderr}")

    def test_pty_ring_preexec_emits_hex_encoded_command(self) -> None:
        zsh = shutil.which("zsh")
        if not zsh:
            self.skipTest("zsh is required for pty-ring integration test")

        command = "printf 'héllo $HOME; done' && true"
        expected = f"\x1b]777;pty-ring-cmd;{command.encode().hex()}\x07\x1b]133;C\x07"
        with tempfile.TemporaryDirectory() as tmp:
            env = {
                **os.environ,
                "PTY_RING_SOCK": str(Path(tmp) / "pty-ring.sock"),
                "RIG_NO_PTY_RING_EXEC": "1",
                "RIG_STATE_HOME": str(Path(tmp) / "state"),
                "RIG_TEST_COMMAND": command,
            }
            result = subprocess.run(
                [
                    zsh,
                    "-fic",
                    'source "$PWD/configs/zsh/init.zsh"; _rig_pty_ring_preexec_osc133 "$RIG_TEST_COMMAND"',
                ],
                cwd=REPO_ROOT,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(expected, result.stdout)

    def test_all_public_shell_functions_have_cmd_headers(self) -> None:
        zsh_files = [
            *sorted((REPO_ROOT / "configs" / "zsh").glob("*.zsh")),
            REPO_ROOT / "workspaces" / "personal" / "zsh" / "profile.zsh",
            REPO_ROOT / "workspaces" / "work" / "zsh" / "profile.zsh",
        ]
        func_re = re.compile(r"^([a-zA-Z0-9_.]+)\s*\(\)\s*\{")
        cmd_re = re.compile(r"^#\s*@cmd:\s*(\S+)\s+[—-]+\s+(.+)$")

        for zf in zsh_files:
            lines = zf.read_text(encoding="utf-8", errors="replace").splitlines()
            discovered_names = {c["name"] for c in profile_groups.extract_group_commands(zf)}
            for idx, line in enumerate(lines):
                m = func_re.match(line.strip())
                if not m:
                    continue
                fname = m.group(1)
                if fname.startswith("_"):
                    continue
                prev = lines[idx - 1].strip() if idx > 0 else ""
                cm = cmd_re.match(prev)
                self.assertIsNotNone(cm, f"Public function '{fname}' in {zf.name}:{idx+1} missing '# @cmd: {fname} — ...' header (prev='{prev}')")
                assert cm is not None
                self.assertEqual(cm.group(1), fname)
                self.assertIn(fname, discovered_names, f"profile_groups failed to extract '{fname}' from {zf.name}")


class TestLocalStateAndProfileGroups(unittest.TestCase):
    def test_state_paths_and_migration(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            checkout = root / "repo"
            checkout.mkdir()
            state_home = root / "state" / "rig"
            (checkout / ".workspace.local").write_text("work\n", encoding="utf-8")
            (root / ".project-roots").write_text(f"{root / 'projects'}\n", encoding="utf-8")

            paths = local_state.get_local_state_paths(checkout, state_home=state_home, home_dir=root)
            self.assertEqual(paths["root"], state_home)

            preview = local_state.migrate_legacy_local_state(paths, checkout, home_dir=root, what_if=True)
            self.assertGreaterEqual(len(preview), 2)
            self.assertFalse(paths["workspace"].exists())

            migrated = local_state.migrate_legacy_local_state(paths, checkout, home_dir=root, what_if=False)
            self.assertEqual(paths["workspace"].read_text(encoding="utf-8").strip(), "work")
            self.assertFalse((checkout / ".workspace.local").exists())
            self.assertFalse((root / ".project-roots").exists())
            self.assertTrue(any("project-roots" in m or "workspace" in m for m in migrated))

            # Conflict safety: legacy file differs from already-migrated destination -> raise & preserve both
            (checkout / ".workspace.local").write_text("personal\n", encoding="utf-8")
            with self.assertRaises(RuntimeError):
                local_state.migrate_legacy_local_state(paths, checkout, home_dir=root, what_if=False)
            self.assertEqual(paths["workspace"].read_text(encoding="utf-8").strip(), "work")
            self.assertEqual((checkout / ".workspace.local").read_text(encoding="utf-8").strip(), "personal")

    def test_profile_groups_personal_vs_work(self) -> None:
        personal_groups = profile_groups.get_profile_groups(REPO_ROOT, "personal")
        work_groups = profile_groups.get_profile_groups(REPO_ROOT, "work")
        self.assertEqual([g["name"] for g in personal_groups], ["shared", "git", "navigation", "search", "ai", "worksets", "personal"])
        self.assertEqual([g["name"] for g in work_groups], ["shared", "git", "navigation", "search", "ai", "worksets", "work"])

        res = run_cli(
            SCRIPTS_DIR / "profile_groups.py",
            ["--root", str(REPO_ROOT), "--workspace", "work", "--project-roots", "~/.local/state/rig/project-roots", "--profile-help"],
        )
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("[git]", res.stdout)
        self.assertIn("[worksets]", res.stdout)
        self.assertIn("unpushed", res.stdout)


class TestRigCli(unittest.TestCase):
    def _create_sandbox_checkout(self, root: Path) -> Path:
        sandbox_repo = root / "rig-repo"
        sandbox_repo.mkdir()
        shutil.copy2(REPO_ROOT / "rig", sandbox_repo / "rig")
        shutil.copy2(REPO_ROOT / "rig.apps.json", sandbox_repo / "rig.apps.json")
        shutil.copy2(REPO_ROOT / "rig.dotfiles.json", sandbox_repo / "rig.dotfiles.json")
        shutil.copytree(REPO_ROOT / "scripts", sandbox_repo / "scripts", symlinks=True)
        shutil.copytree(REPO_ROOT / "configs", sandbox_repo / "configs", symlinks=True)
        shutil.copytree(REPO_ROOT / "workspaces", sandbox_repo / "workspaces", symlinks=True)
        return sandbox_repo

    def test_workspace_inheritance_rbc_extends_work(self) -> None:
        common = load_extensionless_module("rig_common_ws_mod", BIN_DIR / "_rig_common.py")
        self.assertEqual(common.resolve_workspace_chain(REPO_ROOT, "rbc"), ["work", "rbc"])

        rbc_groups = profile_groups.get_profile_groups(REPO_ROOT, "rbc")
        self.assertEqual([g["name"] for g in rbc_groups], ["shared", "git", "navigation", "search", "ai", "worksets", "work", "rbc"])

        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            sandbox_repo = self._create_sandbox_checkout(tpath)
            home_dir = tpath / "home"
            state_home = tpath / "state" / "rig"
            home_dir.mkdir(parents=True)
            env = {"HOME": str(home_dir), "RIG_STATE_HOME": str(state_home)}

            self.assertEqual(run_cli(sandbox_repo / "rig", ["workspace", "use", "rbc", "--no-apply"], env=env).returncode, 0)
            self.assertEqual(run_cli(sandbox_repo / "rig", ["apply"], env=env).returncode, 0)

            # Git includes shared + work + rbc
            gitconfig = (home_dir / ".gitconfig").read_text(encoding="utf-8")
            self.assertIn("workspaces/work/git/.gitconfig", gitconfig)
            self.assertIn("workspaces/rbc/git/.gitconfig", gitconfig)

            # rbc skips AGENTS.md and deploys copilot-instructions.md (shared + work + rbc)
            self.assertFalse((home_dir / ".gemini" / "AGENTS.md").exists())
            copilot = (home_dir / ".copilot" / "copilot-instructions.md").read_text(encoding="utf-8")
            self.assertIn("shared + work + rbc", copilot)
            self.assertIn("Work Workspace Context", copilot)
            self.assertIn("RBC Workspace Context", copilot)

            # Apps list inherits work-scoped DotnetSdk10
            apps_res = run_cli(sandbox_repo / "rig", ["apps", "list"], env=env)
            self.assertEqual(apps_res.returncode, 0, apps_res.stderr)
            self.assertIn("dotnet-sdk", apps_res.stdout)

    def test_apps_mode_filtering_and_setup_what_if(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            sandbox_repo = self._create_sandbox_checkout(tpath)
            home_dir = tpath / "home"
            state_home = tpath / "state" / "rig"
            home_dir.mkdir(parents=True)
            rig_bin = sandbox_repo / "rig"
            base_args = ["--home-override", str(home_dir), "--state-home-override", str(state_home)]

            res_use = run_cli(rig_bin, [*base_args, "workspace", "use", "personal", "--no-apply"])
            self.assertEqual(res_use.returncode, 0, res_use.stderr)

            res_term = run_cli(rig_bin, [*base_args, "apps", "list", "--mode", "terminal"])
            self.assertEqual(res_term.returncode, 0, res_term.stderr)
            self.assertIn("spotatui", res_term.stdout)
            self.assertIn("micro", res_term.stdout)
            self.assertIn("rustup", res_term.stdout)
            self.assertNotIn("arch=spotify\n", res_term.stdout)
            self.assertNotIn("visual-studio-code-bin", res_term.stdout)

            res_full = run_cli(rig_bin, [*base_args, "apps", "list", "--mode", "full"])
            self.assertEqual(res_full.returncode, 0, res_full.stderr)
            self.assertIn("spotatui", res_full.stdout)
            self.assertIn("arch=spotify", res_full.stdout)
            self.assertIn("visual-studio-code-bin", res_full.stdout)

            res_setup = run_cli(rig_bin, [*base_args, "setup", "--mode", "terminal", "--what-if"])
            self.assertEqual(res_setup.returncode, 0, res_setup.stderr)
            self.assertIn("mode=terminal", res_setup.stdout)

            res_fonts = run_cli(rig_bin, [*base_args, "fonts", "--what-if"])
            self.assertEqual(res_fonts.returncode, 0, res_fonts.stderr)

            res_add = run_cli(rig_bin, [*base_args, "apps", "add", "lazygit-demo", "--workspace", "personal", "--gui", "--name", "Lazygit Demo"])
            self.assertEqual(res_add.returncode, 0, res_add.stderr)
            self.assertIn("Added 'lazygit-demo'", res_add.stdout)
            cfg_after = json.loads((sandbox_repo / "rig.apps.json").read_text(encoding="utf-8"))
            added_entries = [p for p in cfg_after["packages"] if p.get("arch") == "lazygit-demo"]
            self.assertEqual(len(added_entries), 1)
            self.assertEqual(added_entries[0]["workspaces"], ["personal"])
            self.assertTrue(added_entries[0]["gui"])

            res_add_dup = run_cli(rig_bin, [*base_args, "apps", "add", "lazygit-demo"])
            self.assertEqual(res_add_dup.returncode, 0, res_add_dup.stderr)
            self.assertIn("already in rig.apps.json", res_add_dup.stdout)

            fake_bin = sandbox_repo.parent / "fake-bin"
            fake_bin.mkdir()
            fake_pacman = fake_bin / "pacman"
            fake_pacman.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            fake_pacman.chmod(0o755)
            res_try = run_cli(
                sandbox_repo / "configs" / "bin" / "try",
                ["--what-if", "git"],
                env={"PATH": f"{fake_bin}{os.pathsep}{os.environ.get('PATH', '')}"},
            )
            self.assertEqual(res_try.returncode, 0, res_try.stderr)
            self.assertIn("WHAT-IF", res_try.stdout)

    def test_workspace_status_apply_diff_and_backups(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            sandbox_repo = self._create_sandbox_checkout(tmp_path)
            home_dir = tmp_path / "home"
            home_dir.mkdir()
            state_home = home_dir / ".local" / "state" / "rig"

            env = {
                "HOME": str(home_dir),
                "USERPROFILE": str(home_dir),
                "XDG_CONFIG_HOME": str(home_dir / ".config"),
                "XDG_STATE_HOME": str(home_dir / ".local" / "state"),
                "RIG_STATE_HOME": str(state_home),
            }

            # Select personal workspace without applying yet
            res_ws = run_cli(sandbox_repo / "rig", ["workspace", "use", "personal", "--no-apply"], env=env)
            self.assertEqual(res_ws.returncode, 0, res_ws.stdout + res_ws.stderr)
            expected_ws_file = local_state.get_local_state_paths(sandbox_repo, state_home=state_home, home_dir=home_dir)["workspace"]
            self.assertEqual(expected_ws_file.read_text(encoding="utf-8").strip(), "personal")

            # Seed an existing ~/.zshrc and ~/.config/starship.toml to verify backup behavior
            (home_dir / ".zshrc").write_text("# unmanaged user zshrc\n", encoding="utf-8")
            (home_dir / ".config").mkdir(parents=True)
            (home_dir / ".config" / "starship.toml").write_text("# old starship\n", encoding="utf-8")

            # Status before apply should show Unmanaged/File/Missing
            res_st1 = run_cli(sandbox_repo / "rig", ["status", "--include", "zsh,starship,git,agents"], env=env)
            self.assertEqual(res_st1.returncode, 0, res_st1.stderr)
            self.assertIn("Unmanaged Local File", res_st1.stdout)

            # Diff should catch Starship mismatch too
            res_diff1 = run_cli(sandbox_repo / "rig", ["diff", "--include", "zsh,starship"], env=env)
            self.assertEqual(res_diff1.returncode, 0, res_diff1.stderr)
            self.assertIn("Starship Prompt", res_diff1.stdout)
            self.assertIn("Zsh Profile", res_diff1.stdout)

            # Apply all subsystems in sandbox
            res_apply = run_cli(sandbox_repo / "rig", ["apply", "--force", "--yes"], env=env)
            self.assertEqual(res_apply.returncode, 0, res_apply.stdout + res_apply.stderr)

            # Verify backup created for overwritten files
            backups_root = sandbox_repo / ".backups"
            self.assertTrue(backups_root.is_dir())
            snapshots = sorted(p for p in backups_root.iterdir() if p.is_dir())
            self.assertGreaterEqual(len(snapshots), 1)
            self.assertTrue((snapshots[-1] / "zsh" / ".zshrc").is_file())
            self.assertTrue((snapshots[-1] / "starship" / "starship.toml").is_file())

            # Verify .zshrc loader + .gitconfig includes + starship link
            zshrc_txt = (home_dir / ".zshrc").read_text(encoding="utf-8")
            self.assertIn("Managed by rig (rig)", zshrc_txt)
            self.assertIn("configs/zsh/init.zsh", zshrc_txt)
            gitconfig_txt = (home_dir / ".gitconfig").read_text(encoding="utf-8")
            self.assertIn("configs/git/.gitconfig.shared", gitconfig_txt)
            self.assertIn("workspaces/personal/git/.gitconfig", gitconfig_txt)

            # Diff on zsh+starship+git should now show 0 differences
            res_diff2 = run_cli(sandbox_repo / "rig", ["diff", "--include", "zsh,starship,git"], env=env)
            self.assertEqual(res_diff2.returncode, 0, res_diff2.stderr)
            self.assertIn("All inspected configurations are in sync", res_diff2.stdout)

            # Switch to work workspace and apply
            res_work = run_cli(sandbox_repo / "rig", ["workspace", "use", "work"], env=env)
            self.assertEqual(res_work.returncode, 0, res_work.stdout + res_work.stderr)
            gitconfig_work = (home_dir / ".gitconfig").read_text(encoding="utf-8")
            self.assertIn("workspaces/work/git/.gitconfig", gitconfig_work)


class TestGitHelpers(unittest.TestCase):
    def test_st_unpushed_and_diff_across_repos(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            remote = tmp_path / "remote.git"
            subprocess.run(["git", "init", "--bare", str(remote)], check=True, capture_output=True)

            repo_ahead = tmp_path / "projects" / "repo-ahead"
            init_git_repo(repo_ahead, "main")
            subprocess.run(["git", "-C", str(repo_ahead), "remote", "add", "origin", str(remote)], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(repo_ahead), "push", "-u", "origin", "main"], check=True, capture_output=True)

            # Create feature branch and make ahead commit + dirty files
            subprocess.run(["git", "-C", str(repo_ahead), "switch", "-c", "feat/demo"], check=True, capture_output=True)
            (repo_ahead / "app.txt").write_text("v1\n", encoding="utf-8", newline="\n")
            subprocess.run(["git", "-C", str(repo_ahead), "add", "app.txt"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(repo_ahead), "commit", "-m", "feat: add app"], check=True, capture_output=True)
            (repo_ahead / "untracked.txt").write_text("u\n", encoding="utf-8")

            # Clean synced repo
            repo_clean = tmp_path / "projects" / "repo-clean"
            init_git_repo(repo_clean, "main")
            subprocess.run(["git", "-C", str(repo_clean), "remote", "add", "origin", str(remote)], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(repo_clean), "push", "-u", "origin", "main:refs/heads/clean-main"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(repo_clean), "branch", "--set-upstream-to=origin/clean-main"], check=True, capture_output=True)

            # st tests
            res_st = run_cli(BIN_DIR / "st", ["-n"], cwd=repo_ahead)
            self.assertEqual(res_st.returncode, 0, res_st.stderr)
            self.assertIn("feat/demo", res_st.stdout)
            self.assertIn("1 untracked", res_st.stdout)
            self.assertIn("Base branch: not compared", res_st.stdout)

            res_st_cmp = run_cli(BIN_DIR / "st", ["main", "-Files", "-NoFetch"], cwd=repo_ahead)
            self.assertEqual(res_st_cmp.returncode, 0, res_st_cmp.stderr)
            self.assertIn("Commits ahead: 1", res_st_cmp.stdout)
            self.assertIn("app.txt", res_st_cmp.stdout)

            # unpushed tests using RIG_PROJECT_ROOTS
            roots_file = tmp_path / "project-roots"
            roots_file.write_text(f"{tmp_path / 'projects'}\n", encoding="utf-8", newline="\n")
            env = {"RIG_PROJECT_ROOTS": str(roots_file)}

            res_unp = run_cli(BIN_DIR / "unpushed", ["--commits", "--files"], env=env)
            self.assertEqual(res_unp.returncode, 0, res_unp.stderr)
            self.assertIn("repo-ahead", res_unp.stdout)
            self.assertNotIn("repo-clean", res_unp.stdout)
            self.assertIn("1 ahead", res_unp.stdout)
            self.assertIn("untracked.txt", res_unp.stdout)

            res_unp_all = run_cli(BIN_DIR / "unpushed", ["--all"], env=env)
            self.assertEqual(res_unp_all.returncode, 0, res_unp_all.stderr)
            self.assertIn("repo-clean", res_unp_all.stdout)

            # git-rig-diff tests
            res_outside = run_cli(BIN_DIR / "git-rig-diff", [], cwd=tmp_path)
            self.assertNotEqual(res_outside.returncode, 0)
            self.assertIn("Use 'cmp <file1> <file2>'", res_outside.stderr)

            (repo_ahead / "README.md").write_text("# Changed\n", encoding="utf-8", newline="\n")
            (repo_ahead / "staged.txt").write_text("s\n", encoding="utf-8", newline="\n")
            subprocess.run(["git", "-C", str(repo_ahead), "add", "staged.txt"], check=True, capture_output=True)

            res_diff_u = run_cli(BIN_DIR / "git-rig-diff", [], cwd=repo_ahead)
            self.assertEqual(res_diff_u.returncode, 0, res_diff_u.stderr)
            self.assertIn("1 staged", res_diff_u.stdout)
            self.assertIn("# Changed", res_diff_u.stdout)

            res_diff_pr = run_cli(BIN_DIR / "git-rig-diff", ["pr", "main", "--stat"], cwd=repo_ahead)
            self.assertEqual(res_diff_pr.returncode, 0, res_diff_pr.stderr)
            self.assertIn("GitHub PR preview -> origin/main", res_diff_pr.stdout)
            self.assertIn("Commits included (1):", res_diff_pr.stdout)


class TestClipboardJwtAndDecide(unittest.TestCase):
    def test_jwt_arg_stdin_and_clipboard(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            clip = Path(tmp) / "clip.txt"
            env = {"RIG_CLIPBOARD_FILE": str(clip)}

            valid_tok = make_jwt({"sub": "123", "exp": int(time.time()) + 3600})
            expired_tok = make_jwt({"sub": "999", "exp": 1000000})

            r1 = run_cli(BIN_DIR / "jwt", [f"Bearer {valid_tok}"], env=env)
            self.assertEqual(r1.returncode, 0, r1.stderr)
            self.assertIn('"sub": "123"', r1.stdout)
            self.assertIn("[VALID]", r1.stdout)

            r2 = run_cli(BIN_DIR / "jwt", [], env=env, stdin_text=expired_tok)
            self.assertEqual(r2.returncode, 0, r2.stderr)
            self.assertIn("[EXPIRED]", r2.stdout)

            clip.write_text(valid_tok, encoding="utf-8")
            r3 = run_cli(BIN_DIR / "jwt", [], env=env)
            self.assertEqual(r3.returncode, 0, r3.stderr)
            self.assertIn("[VALID]", r3.stdout)

    def test_decide_requires_key_and_renders_mock_verdict(self) -> None:
        env_nokey = {"GEMINI_API_KEY": ""}
        r_fail = run_cli(BIN_DIR / "decide", ["Should we deploy?"], env=env_nokey)
        self.assertNotEqual(r_fail.returncode, 0)
        self.assertIn("GEMINI_API_KEY", r_fail.stderr)

        captured_requests: list[dict] = []

        class _Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, format, *args):  # noqa: A002
                pass

            def do_POST(self):
                length = int(self.headers.get("Content-Length", "0"))
                body = json.loads(self.rfile.read(length).decode("utf-8"))
                captured_requests.append(body)
                payload = {
                    "answers": {
                        "verdict": {
                            "choice": "fast",
                            "confidence": 0.86,
                            "probabilities": {"fast": 0.86, "safe": 0.10, "cheap": 0.04},
                        }
                    }
                }
                raw = json.dumps(payload).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(raw)))
                self.end_headers()
                self.wfile.write(raw)

        server = http.server.HTTPServer(("127.0.0.1", 0), _Handler)
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            env = {
                "GEMINI_API_KEY": "test-key",
                "RIG_DECIDE_ENDPOINT": f"http://127.0.0.1:{port}/v1beta/decisions",
            }
            res = run_cli(
                BIN_DIR / "decide",
                ["--choices", "fast,safe,cheap", "Which option wins?"],
                env=env,
                stdin_text="Latency matters most",
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("[FAST]", res.stdout)
            self.assertIn("86%", res.stdout)
            self.assertIn("fast 86%", res.stdout)
            self.assertEqual(len(captured_requests), 1)
            self.assertEqual(captured_requests[0]["model"], "gemini-decision-2")
            self.assertIn("Latency matters most", captured_requests[0]["input"])
        finally:
            server.shutdown()
            server.server_close()

    def test_triage_files_extension_and_safety_guards(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            old_ts = time.time() - 300
            for fname in ("archive.zip", "app.AppImage", "partial.crdownload", "fresh.zip"):
                p = tdir / fname
                p.write_text("demo", encoding="utf-8")
                if fname != "fresh.zip":
                    os.utime(p, (old_ts, old_ts))

            triage_bin = REPO_ROOT / "workspaces" / "personal" / "bin" / "triage-files"
            dry = run_cli(triage_bin, ["--dir", str(tdir), "--dry-run"], env={"GEMINI_API_KEY": ""})
            self.assertEqual(dry.returncode, 0, dry.stderr)
            self.assertIn("[DRY-RUN] archive.zip -> archives/archive.zip", dry.stdout)
            self.assertTrue((tdir / "archive.zip").is_file())

            real = run_cli(triage_bin, ["--dir", str(tdir)], env={"GEMINI_API_KEY": ""})
            self.assertEqual(real.returncode, 0, real.stderr)
            self.assertTrue((tdir / "archives" / "archive.zip").is_file())
            self.assertTrue((tdir / "installers" / "app.AppImage").is_file())
            self.assertTrue((tdir / "partial.crdownload").is_file())
            self.assertTrue((tdir / "fresh.zip").is_file())

    def test_ask_helper_isolated_home_local_and_resume_guard(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ask_home = tpath / "ask-home"
            proj_dir = tpath / "proj"
            proj_dir.mkdir()
            fake_agy = tpath / "fake-agy.py"
            fake_agy.write_text(
                "\n".join(
                    [
                        "import json, os, sys",
                        "msg = 'cwd=' + os.getcwd() + ' home=' + os.environ.get('HOME', '') + ' args=' + repr(sys.argv[1:])",
                        "print(json.dumps({'event': 'result', 'result': {'conversation_id': 'conv-123', 'status': 'SUCCESS', 'response': msg}}))",
                    ]
                ),
                encoding="utf-8",
            )
            fake_bin = tpath / "fake-agy"
            fake_bin.write_text(f"#!/usr/bin/env sh\nexec {sys.executable} {fake_agy} \"$@\"\n", encoding="utf-8")
            os.chmod(fake_bin, 0o755)

            env = {"RIG_ASK_HOME": str(ask_home), "RIG_ASK_EXECUTABLE": str(fake_bin)}

            # 1. -r + --local must error before reaching agent
            r_err = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "-r", "--local", "hi"], env=env, cwd=proj_dir)
            self.assertEqual(r_err.returncode, 2)
            self.assertIn("cannot combine -r/--reply with --local", r_err.stderr)

            # 2. --local runs in proj_dir with isolated ask-home
            r_loc = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "--local", "hello"], env=env, cwd=proj_dir)
            self.assertEqual(r_loc.returncode, 0, r_loc.stderr)
            self.assertIn(f"cwd={proj_dir}", r_loc.stdout, f"STDERR:\n{r_loc.stderr}")
            self.assertIn(f"home={ask_home}", r_loc.stdout)
            self.assertTrue((ask_home / ".gemini" / "GEMINI.md").is_symlink())
            self.assertFalse((ask_home / ".gemini" / "skills").exists())

            # 3. -r from anywhere inherits proj_dir, passes --conversation conv-123, omits --model, and prints tooltip
            r_res = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "-r", "follow up"], env=env, cwd=tpath)
            self.assertEqual(r_res.returncode, 0, r_res.stderr)
            self.assertIn(f"cwd={proj_dir}", r_res.stdout)
            self.assertIn("'--conversation', 'conv-123'", r_res.stdout)
            self.assertNotIn("'--model'", r_res.stdout)
            self.assertIn("Follow-up: ask -r", r_res.stderr)

            # 4. -c --local errors before reaching agent; -c launches interactive agy in proj_dir
            r_cerr = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "-c", "--local"], env=env, cwd=tpath)
            self.assertEqual(r_cerr.returncode, 2)
            r_cont = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "-c"], env=env, cwd=tpath)
            self.assertEqual(r_cont.returncode, 0, r_cont.stderr)
            self.assertIn(f"cwd={proj_dir}", r_cont.stdout)
            self.assertIn("'--conversation', 'conv-123'", r_cont.stdout)
            self.assertNotIn("'-p'", r_cont.stdout)

    def test_agy_picker_loads_top_level_conversations(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ws_dir = tpath / "my-repo"
            ws_dir.mkdir()
            conv_dir = tpath / "conversations"
            conv_dir.mkdir()
            (conv_dir / "cid-top.db").write_text("db", encoding="utf-8")
            (conv_dir / "cid-sub.db").write_text("db", encoding="utf-8")
            (conv_dir / "cid-empty.db").write_text("db", encoding="utf-8")
            db_path = tpath / "conversation_summaries.db"
            con = sqlite3.connect(str(db_path))
            con.execute(
                """
                CREATE TABLE conversation_summaries (
                    conversation_id TEXT PRIMARY KEY,
                    title TEXT NOT NULL DEFAULT "",
                    preview TEXT NOT NULL DEFAULT "",
                    step_count INTEGER NOT NULL DEFAULT 0,
                    workspace_uris TEXT NOT NULL,
                    last_modified_time TEXT NOT NULL,
                    parent_conversation_id TEXT NOT NULL DEFAULT ""
                )
                """
            )
            con.execute(
                "INSERT INTO conversation_summaries VALUES (?, ?, ?, ?, ?, ?, ?)",
                ("cid-top", "Fix Picker", "ignored preview", 4, json.dumps([ws_dir.as_uri()]), "2026-11-22T00:10:00Z", ""),
            )
            con.execute(
                "INSERT INTO conversation_summaries VALUES (?, ?, ?, ?, ?, ?, ?)",
                ("cid-sub", "Subagent", "", 2, "[]", "2026-11-22T00:11:00Z", "cid-top"),
            )
            con.execute(
                "INSERT INTO conversation_summaries VALUES (?, ?, ?, ?, ?, ?, ?)",
                ("cid-empty", "", "", 0, "[]", "0001-01-01 00:00:00+00:00", ""),
            )
            con.commit()
            con.close()

            res = run_cli(BIN_DIR / "agy-picker", ["--list"], env={"RIG_AGY_CLI_DIR": str(tpath)})
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("cid-top", res.stdout)
            self.assertIn(str(ws_dir), res.stdout)
            self.assertIn("Fix Picker  [my-repo]", res.stdout)
            self.assertNotIn("cid-sub", res.stdout)
            self.assertNotIn("cid-empty", res.stdout)

            # Verify --ask points at RIG_ASK_HOME/.gemini/antigravity-cli
            ask_cli = tpath / "ask-home" / ".gemini" / "antigravity-cli"
            (ask_cli / "conversations").mkdir(parents=True)
            (ask_cli / "conversations" / "cid-ask.db").write_text("db", encoding="utf-8")
            shutil.copy2(db_path, ask_cli / "conversation_summaries.db")
            con2 = sqlite3.connect(str(ask_cli / "conversation_summaries.db"))
            con2.execute("DELETE FROM conversation_summaries")
            con2.execute(
                "INSERT INTO conversation_summaries VALUES (?, ?, ?, ?, ?, ?, ?)",
                ("cid-ask", "", '@[conversation:"Thesis"] Quick ask question', 2, json.dumps([ws_dir.as_uri()]), "2026-11-22T00:15:00Z", ""),
            )
            con2.commit()
            con2.close()
            res_ask = run_cli(BIN_DIR / "agy-picker", ["--ask", "--list"], env={"RIG_ASK_HOME": str(tpath / "ask-home")})
            self.assertEqual(res_ask.returncode, 0, res_ask.stderr)
            self.assertIn("cid-ask", res_ask.stdout)
            self.assertIn("Quick ask question", res_ask.stdout)
            self.assertNotIn('@[conversation:"Thesis"]', res_ask.stdout)

            # Verify --rofi-mode prepends [NEW] and launches fresh session on selection
            res_mode = run_cli(
                BIN_DIR / "agy-picker",
                ["--rofi-mode"],
                env={"RIG_AGY_CLI_DIR": str(tpath)},
            )
            self.assertEqual(res_mode.returncode, 0, res_mode.stderr)
            self.assertIn("[NEW] Start new session", res_mode.stdout)
            res_new = run_cli(
                BIN_DIR / "agy-picker",
                ["--rofi-mode", "--dry-run", "[NEW] Start new session"],
                env={"ROFI_INFO": f"__new__\t{tpath}\tmain", "RIG_AGY_CLI_DIR": str(tpath)},
            )
            self.assertEqual(res_new.returncode, 0, res_new.stderr)
            self.assertTrue(res_new.stdout.strip().endswith("-e agy"), res_new.stdout)


class TestAskHelper(unittest.TestCase):
    def test_pty_ring_slices_out_and_streaming_cleanup(self) -> None:
        ask_mod = load_extensionless_module("ask_helper_mod", BIN_DIR / "ask-helper")

        self.assertEqual(ask_mod.resolve_block_indices("@2", 4), [2])
        self.assertEqual(ask_mod.resolve_block_indices("~2", 4), [2])
        self.assertEqual(ask_mod.resolve_block_indices("2", 4), [2, 3])
        self.assertEqual(ask_mod.resolve_block_indices("3..2", 4), [1, 2])
        self.assertEqual(ask_mod.resolve_block_indices("@3..2", 4), [1, 2])
        self.assertEqual(ask_mod.resolve_block_indices("~3..2", 4), [1, 2])
        self.assertEqual(ask_mod.resolve_block_indices("~3..~1", 4), [1, 2, 3])

        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ring_json = tpath / "ring.json"
            ring_json.write_text(
                json.dumps(
                    [
                        {"command": "ls", "exit_code": 0, "output": ["a.txt", "b.txt"]},
                        {"command": "pytest", "exit_code": 1, "output": ["2 passed"]},
                        {"command": "last", "exit_code": 0, "output": ["2 passed"]},
                    ]
                ),
                encoding="utf-8",
            )
            env = {"RIG_TEST_PTY_RING_JSON": str(ring_json)}

            res_out_default = run_cli(BIN_DIR / "ask-helper", ["last"], env=env)
            self.assertEqual(res_out_default.returncode, 0, res_out_default.stderr)
            self.assertEqual(res_out_default.stdout.splitlines(), ["$ pytest", "2 passed"])

            res_out = run_cli(BIN_DIR / "ask-helper", ["last", "@2", "-o"], env=env)
            self.assertEqual(res_out.returncode, 0, res_out.stderr)
            self.assertEqual(res_out.stdout.splitlines(), ["a.txt", "b.txt"])

            res_prompt = run_cli(BIN_DIR / "ask-helper", ["build-prompt", "--ctx", "2", "why?"], env=env)
            self.assertEqual(res_prompt.returncode, 0, res_prompt.stderr)
            self.assertIn('[Context: Terminal Commands & Output ("2")]', res_prompt.stdout)
            self.assertIn("$ ls", res_prompt.stdout)
            self.assertIn("$ pytest", res_prompt.stdout)

            # Test streaming runner + ephemeral agy cleanup
            cli_dir = tpath / "agy-cli"
            conv_dir = cli_dir / "conversations"
            brain_dir = cli_dir / "brain"
            conv_dir.mkdir(parents=True)
            brain_dir.mkdir(parents=True)
            db_sum = cli_dir / "conversation_summaries.db"
            con = sqlite3.connect(str(db_sum))
            con.execute("CREATE TABLE conversation_summaries (conversation_id TEXT PRIMARY KEY)")
            con.execute("INSERT INTO conversation_summaries VALUES ('conv-ephem')")
            con.commit()
            con.close()

            mock_agy = tpath / "mock_agy.py"
            mock_agy.write_text(
                "\n".join(
                    [
                        "import json, sys",
                        "from pathlib import Path",
                        f"conv_dir = Path({repr(str(conv_dir))})",
                        f"brain_dir = Path({repr(str(brain_dir))})",
                        "(conv_dir / 'conv-ephem.db').write_text('x', encoding='utf-8')",
                        "(brain_dir / 'conv-ephem').mkdir(exist_ok=True)",
                        "events = [",
                        "  {'event': 'step_update', 'conversation_id': 'conv-ephem', 'step_update': {'step_type': 'agent_response', 'step_index': 0, 'text_delta': 'Hello '}},",
                        "  {'event': 'step_update', 'step_update': {'step_type': 'agent_response', 'step_index': 1, 'text_delta': 'World'}},",
                        "  {'event': 'step_update', 'step_update': {'step_type': 'error_message'}},",
                        "  {'event': 'result', 'result': {'status': 'SUCCESS', 'conversation_id': 'conv-ephem'}},",
                        "]",
                        "for e in events:",
                        "  print(json.dumps(e), flush=True)",
                    ]
                ),
                encoding="utf-8",
            )
            launcher = tpath / ("mock_agy.cmd" if os.name == "nt" else "mock_agy.sh")
            if os.name == "nt":
                launcher.write_text(f'@echo off\r\n"{sys.executable}" "{mock_agy}" %*\r\n', encoding="utf-8")
            else:
                launcher.write_text(f'#!/bin/sh\nexec "{sys.executable}" "{mock_agy}" "$@"\n', encoding="utf-8")
                launcher.chmod(0o755)

            run_env = {**env, "RIG_AGY_CLI_DIR": str(cli_dir)}
            res_run = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy", "--executable", str(launcher), "say", "hi"],
                env=run_env,
            )
            self.assertEqual(res_run.returncode, 0, res_run.stderr)
            self.assertEqual(res_run.stdout.strip().splitlines(), ["Hello ", "World"])
            self.assertIn("▸ ask (gemini-helium-low)", res_run.stderr)
            self.assertIn("[agy step interrupted — retrying]", res_run.stderr)
            # Ephemeral state must be cleaned up
            self.assertFalse((conv_dir / "conv-ephem.db").exists())
            self.assertFalse((brain_dir / "conv-ephem").exists())
            con_check = sqlite3.connect(str(db_sum))
            rows = con_check.execute("SELECT conversation_id FROM conversation_summaries").fetchall()
            con_check.close()
            self.assertEqual(rows, [])


class TestWorkset(unittest.TestCase):
    def test_workset_lifecycle_and_safety(self) -> None:
        ws_mod = load_extensionless_module("workset_mod", BIN_DIR / "workset")

        self.assertEqual(ws_mod.convert_to_workset_name("Feat / Ticket-42 "), "feat-ticket-42")
        with self.assertRaises(ValueError):
            ws_mod.convert_to_workset_name("CON")
        with self.assertRaises(ValueError):
            ws_mod.convert_to_workset_name("x" * 101)

        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ws_root = tpath / "worksets-store"
            repo = tpath / "service-repo"
            init_git_repo(repo, "feat/ticket-99")
            target_file = repo / "src.txt"
            target_file.write_text("code\n", encoding="utf-8")

            env = {"RIG_WORKSETS_ROOT": str(ws_root)}

            r_new = run_cli(BIN_DIR / "workset", ["new", "--url", "https://github.com/org/repo/issues/99"], cwd=repo, env=env)
            self.assertEqual(r_new.returncode, 0, r_new.stderr)
            self.assertIn("feat-ticket-99", r_new.stdout)

            r_gh = run_cli(BIN_DIR / "workset", ["gh", "feat-ticket-99", "--what-if"], env=env)
            self.assertEqual(r_gh.returncode, 0, r_gh.stderr)
            self.assertIn("https://github.com/org/repo/issues/99", r_gh.stdout)

            r_add = run_cli(BIN_DIR / "workset", ["add", "-Files", str(target_file)], cwd=repo, env=env)
            self.assertEqual(r_add.returncode, 0, r_add.stderr)

            r_cur = run_cli(
                BIN_DIR / "workset",
                ["--current-name", "--root", str(repo.resolve()), "--branch", "feat/ticket-99"],
                env=env,
            )
            self.assertEqual(r_cur.stdout.strip(), "feat-ticket-99")

            # Switch branch and verify 'open --what-if' warns without mutating current branch
            subprocess.run(["git", "-C", str(repo), "switch", "-c", "other-branch"], check=True, capture_output=True)
            r_open = run_cli(
                BIN_DIR / "workset",
                ["open", "feat-ticket-99", "--what-if"],
                cwd=repo,
                env=env,
            )
            self.assertEqual(r_open.returncode, 0, r_open.stderr)
            self.assertIn("Branch mismatch", r_open.stderr)
            self.assertIn("WHAT-IF: Open workset 'feat-ticket-99' in VS Code", r_open.stdout)

            # Confirm branch did NOT change
            cur_branch = subprocess.run(["git", "-C", str(repo), "branch", "--show-current"], capture_output=True, text=True).stdout.strip()
            self.assertEqual(cur_branch, "other-branch")

            self.assertEqual(run_cli(BIN_DIR / "workset", ["archive", "feat-ticket-99"], env=env).returncode, 0)
            self.assertIn("feat-ticket-99", run_cli(BIN_DIR / "workset", ["list", "--archived"], env=env).stdout)
            self.assertEqual(run_cli(BIN_DIR / "workset", ["restore", "feat-ticket-99"], env=env).returncode, 0)
            self.assertIn("feat-ticket-99", run_cli(BIN_DIR / "workset", ["list"], env=env).stdout)
            self.assertEqual(run_cli(BIN_DIR / "workset", ["delete", "feat-ticket-99"], env=env).returncode, 0)

    def test_workset_multirepo_badge_rm_relative_and_split(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ws_root = tpath / "worksets-store"
            backend = tpath / "backend-repo"
            frontend = tpath / "frontend-repo"
            init_git_repo(backend, "feat/ticket-101")
            init_git_repo(frontend, "feat/ui-101")

            (backend / "App.sln").write_text("", encoding="utf-8")
            cs_file = backend / "Program.cs"
            cs_file.write_text("class Program {}\n", encoding="utf-8")
            ts_file = frontend / "index.ts"
            ts_file.write_text("export const x = 1;\n", encoding="utf-8")

            env = {"RIG_WORKSETS_ROOT": str(ws_root)}

            self.assertEqual(run_cli(BIN_DIR / "workset", ["new"], cwd=backend, env=env).returncode, 0)
            self.assertEqual(run_cli(BIN_DIR / "workset", ["add", str(cs_file), str(ts_file)], cwd=backend, env=env).returncode, 0)

            # Repo-relative paths stored in markdown note
            note_md = (ws_root / "active" / "feat-ticket-101.md").read_text(encoding="utf-8")
            self.assertIn("backend-repo/Program.cs", note_md)
            self.assertIn("frontend-repo/index.ts", note_md)

            # Multi-repo badge tracking works from secondary frontend repo too
            r_badge_be = run_cli(
                BIN_DIR / "workset",
                ["--prompt-badge", "--root", str(backend.resolve()), "--branch", "feat/ticket-101"],
                env=env,
            )
            self.assertEqual(r_badge_be.stdout.strip(), "✦2")

            r_badge_fe = run_cli(
                BIN_DIR / "workset",
                ["--prompt-badge", "--root", str(frontend.resolve()), "--branch", "feat/ui-101"],
                env=env,
            )
            self.assertEqual(r_badge_fe.stdout.strip(), "feat-ticket-101 ✦2")

            # Hybrid split open --what-if (on Linux without devenv, falls back cleanly to VS Code; with --code opens all in VS Code)
            r_split = run_cli(BIN_DIR / "workset", ["open", "feat-ticket-101", "--what-if"], env=env)
            self.assertEqual(r_split.returncode, 0, r_split.stderr)
            self.assertIn("WHAT-IF: Open workset 'feat-ticket-101'", r_split.stdout)

            # Remove one file via workset rm
            r_rm = run_cli(BIN_DIR / "workset", ["rm", "feat-ticket-101", str(ts_file)], env=env)
            self.assertEqual(r_rm.returncode, 0, r_rm.stderr)
            r_badge_after = run_cli(
                BIN_DIR / "workset",
                ["--prompt-badge", "--root", str(backend.resolve()), "--branch", "feat/ticket-101"],
                env=env,
            )
            self.assertEqual(r_badge_after.stdout.strip(), "✦1")

            # Vault-backed paths: personal -> wiki/Projects/<repo>/<name>.md, rbc -> wiki/Worksets/<name>.md
            personal_vault = tpath / "personal-vault"
            rbc_vault = tpath / "rbc-vault"
            self.assertEqual(
                run_cli(BIN_DIR / "workset", ["new"], cwd=backend, env={"RIG_WORKSPACE": "personal", "RIG_NOTES_VAULT": str(personal_vault)}).returncode,
                0,
            )
            p_note = personal_vault / "wiki" / "Projects" / "backend-repo" / "feat-ticket-101.md"
            self.assertTrue(p_note.is_file())
            self.assertIn("Parent: [[backend-repo]]", p_note.read_text(encoding="utf-8"))

            self.assertEqual(
                run_cli(BIN_DIR / "workset", ["new"], cwd=backend, env={"RIG_WORKSPACE": "rbc", "RIG_NOTES_VAULT": str(rbc_vault)}).returncode,
                0,
            )
            r_note = rbc_vault / "wiki" / "Worksets" / "feat-ticket-101.md"
            self.assertTrue(r_note.is_file())
            self.assertIn("Parent: [[DodgeOptifyRequirements]]", r_note.read_text(encoding="utf-8"))

    def test_workset_dirty_sync_ask_local_and_badge_cache(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            ws_root = tpath / "worksets-store"
            state_home = tpath / "state"
            ask_home = tpath / "ask-home"
            fake_bin = tpath / "fake-bin"
            fake_bin.mkdir()

            repo = tpath / "demo-repo"
            init_git_repo(repo, "feat/demo-1")
            f1 = repo / "alpha.py"
            f2 = repo / "beta.py"
            f1.write_text("print('a')\n", encoding="utf-8")
            f2.write_text("print('b')\n", encoding="utf-8")

            env = {
                "RIG_WORKSETS_ROOT": str(ws_root),
                "RIG_STATE_HOME": str(state_home),
                "RIG_ASK_HOME": str(ask_home),
            }

            # Create empty workset and verify ask --local skips injecting empty template
            self.assertEqual(run_cli(BIN_DIR / "workset", ["new"], cwd=repo, env=env).returncode, 0)

            fake_agy = fake_bin / "fake-agy"
            fake_agy.write_text(
                "#!/usr/bin/env python3\n"
                "import json, sys\n"
                "prompt = sys.argv[sys.argv.index('-p') + 1]\n"
                "print(json.dumps({'event': 'result', 'result': {'conversation_id': 'ws-conv-1', 'status': 'SUCCESS', 'response': prompt}}))\n",
                encoding="utf-8",
            )
            fake_agy.chmod(0o755)

            r_empty = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy", "--local", "--executable", str(fake_agy), "explain"],
                cwd=repo,
                env=env,
            )
            self.assertEqual(r_empty.returncode, 0, r_empty.stderr)
            self.assertNotIn("[Workset Context:", r_empty.stdout)
            self.assertNotIn("Loaded workset:", r_empty.stderr)

            # workset add --dirty appends f1 & f2 and deduplicates relative vs absolute
            r_dirty = run_cli(BIN_DIR / "workset", ["add", "--dirty"], cwd=repo, env=env)
            self.assertEqual(r_dirty.returncode, 0, r_dirty.stderr)
            r_dup = run_cli(BIN_DIR / "workset", ["add", str(f1.resolve())], cwd=repo, env=env)
            self.assertEqual(r_dup.returncode, 0, r_dup.stderr)
            note_txt = (ws_root / "active" / "feat-demo-1.md").read_text(encoding="utf-8")
            self.assertEqual(note_txt.count("demo-repo/alpha.py"), 1)
            self.assertIn("demo-repo/beta.py", note_txt)

            # Badge cache updated automatically
            cache_txt = (state_home / "workset-badges.tsv").read_text(encoding="utf-8")
            self.assertIn(f"{repo.resolve()}\tfeat/demo-1\t✦2", cache_txt)

            # Now ask --local loads non-empty workset and prints explicit status
            r_loaded = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy", "--local", "--executable", str(fake_agy), "explain"],
                cwd=repo,
                env=env,
            )
            self.assertEqual(r_loaded.returncode, 0, r_loaded.stderr)
            self.assertIn("Loaded workset: feat-demo-1", r_loaded.stderr)
            self.assertIn("[Workset Context: feat-demo-1]", r_loaded.stdout)
            self.assertIn("demo-repo/alpha.py", r_loaded.stdout)

            # Commit f1 and delete f2, then workset sync replaces list with only dirty/unpushed files
            subprocess.run(["git", "-C", str(repo), "add", "alpha.py"], check=True, capture_output=True)
            subprocess.run(["git", "-C", str(repo), "commit", "-m", "feat: commit alpha"], check=True, capture_output=True)
            f2.unlink()
            r_sync = run_cli(BIN_DIR / "workset", ["sync"], cwd=repo, env=env)
            self.assertEqual(r_sync.returncode, 0, r_sync.stderr)
            synced_txt = (ws_root / "active" / "feat-demo-1.md").read_text(encoding="utf-8")
            self.assertNotIn("demo-repo/alpha.py", synced_txt)
            self.assertNotIn("demo-repo/beta.py", synced_txt)

    def test_clipboard_shared_transforms(self) -> None:
        common = load_extensionless_module("rig_common_mod", BIN_DIR / "_rig_common.py")
        raw = "  \033[36mhello\033[0m\nworld  \n"
        self.assertEqual(
            common.transform_clipboard_text(raw, trim=True, single_line=True, strip_ansi=True),
            "hello world",
        )

    def test_note_helper_and_vault_resolution(self) -> None:
        common = load_extensionless_module("rig_common_note_mod", BIN_DIR / "_rig_common.py")
        self.assertEqual(common.resolve_workspace_vault(REPO_ROOT, "personal"), Path.home() / "notes")
        self.assertEqual(common.resolve_workspace_vault(REPO_ROOT, "rbc"), Path.home() / "work-notes")

        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            vault = tpath / "vault"
            repo = tpath / "state-machine-app"
            init_git_repo(repo, "main")

            env = {"RIG_NOTES_VAULT": str(vault), "RIG_WORKSPACE": "personal"}

            # Append raw thought via `note -a` inside a git repo — still defaults to YYYY-MM-DD.md
            from datetime import datetime
            today_str = datetime.now().strftime("%Y-%m-%d")
            r_add = run_cli(BIN_DIR / "note", ["-a", "state machine bug on retry"], cwd=repo, env=env)
            self.assertEqual(r_add.returncode, 0, r_add.stderr)
            raw_file = vault / "raw" / f"{today_str}.md"
            self.assertTrue(raw_file.is_file())
            self.assertIn("state machine bug on retry", raw_file.read_text(encoding="utf-8"))

            # Piped `note -r <topic>` emits raw file content to stdout (no --cat needed)
            r_raw = run_cli(BIN_DIR / "note", ["-r", today_str], cwd=repo, env=env)
            self.assertEqual(r_raw.returncode, 0, r_raw.stderr)
            self.assertIn("state machine bug on retry", r_raw.stdout)

            # Piped `note <topic>` emits wiki hub note content to stdout
            wiki_hub = vault / "wiki" / "Projects" / "state-machine-bug" / "state-machine-bug.md"
            wiki_hub.parent.mkdir(parents=True, exist_ok=True)
            wiki_hub.write_text("# state-machine-bug\n\nFix transition guard.\n", encoding="utf-8")
            r_wiki = run_cli(BIN_DIR / "note", ["state machine bug".replace(" ", "-")], env=env)
            self.assertEqual(r_wiki.returncode, 0, r_wiki.stderr)
            self.assertIn("Fix transition guard.", r_wiki.stdout)

            # `note -l` includes both topics
            r_list = run_cli(BIN_DIR / "note", ["-l"], env=env)
            self.assertEqual(r_list.returncode, 0, r_list.stderr)
            self.assertIn(today_str, r_list.stdout)
            self.assertIn("state-machine-bug", r_list.stdout)

            # `note -a` outside a git repo also defaults to YYYY-MM-DD.md
            non_repo = tpath / "not-a-repo"
            non_repo.mkdir()
            r_date_add = run_cli(BIN_DIR / "note", ["-a", "quick stray thought"], cwd=non_repo, env=env)
            self.assertEqual(r_date_add.returncode, 0, r_date_add.stderr)
            self.assertIn("quick stray thought", raw_file.read_text(encoding="utf-8"))


class TestZshFunctionsViaBash(unittest.TestCase):
    def _run_bash_snippet(self, body: str, *, env: dict[str, str] | None = None, cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
        bash = find_bash()
        self.assertIsNotNone(bash)
        init_posix = REPO_ROOT.as_posix() + "/configs/zsh/init.zsh"
        if os.name == "nt":
            # Convert drive path C:/... to /c/... cleanly inside Git Bash via cygpath if needed
            preamble = f'RIG_INIT_FILE="$(cygpath -u "{init_posix}")"\nsource "$RIG_INIT_FILE"\n'
        else:
            preamble = f'source "{init_posix}"\n'

        full_script = preamble + body
        merged_env = os.environ.copy()
        merged_env["NO_COLOR"] = "1"
        merged_env["RIG_PYTHON"] = sys.executable
        if env:
            merged_env.update(env)

        with tempfile.TemporaryDirectory() as tmp:
            script_file = Path(tmp) / "test_snippet.sh"
            script_file.write_text(full_script, encoding="utf-8", newline="\n")
            return subprocess.run(
                [bash, str(script_file)],
                cwd=str(cwd) if cwd else str(REPO_ROOT),
                env=merged_env,
                stdin=subprocess.DEVNULL,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )

    def test_shell_functions_end_to_end(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            state_home = tpath / "state" / "rig"
            state_home.mkdir(parents=True)
            (state_home / "workspace").write_text("personal\n", encoding="utf-8")

            roots_file = state_home / "project-roots"
            proj_parent = tpath / "projects"
            proj_alpha = proj_parent / "alpha-app"
            proj_alpha.mkdir(parents=True)
            clip_file = tpath / "clipboard.txt"
            hist_file = tpath / "rerun_history.txt"
            sln_dir = tpath / "dotnet-sol" / "sub"
            sln_dir.mkdir(parents=True)
            (tpath / "dotnet-sol" / "Demo.sln").write_text("", encoding="utf-8")

            env = {
                "RIG_STATE_HOME": str(state_home),
                "RIG_PROJECT_ROOTS": str(roots_file),
                "RIG_WORKSPACE": "personal",
                "RIG_CLIPBOARD_FILE": str(clip_file),
                "RIG_TEST_RERUN_HISTORY_FILE": str(hist_file),
            }

            # 1. Help checks, p, mkcd, gdiff, work-workspace vs --what-if
            proj_parent_posix = proj_parent.as_posix()
            tpath_posix = tpath.as_posix()
            sln_sub_posix = sln_dir.as_posix()

            script1 = "\n".join(
                [
                    "set -e",
                    "for fn in gdiff b nb lg wip unwip stashes groot mkcd p open lst rerun venv ask try; do",
                    '  "$fn" -h >/dev/null',
                    "done",
                    f'p --add "$(cygpath -u "{proj_parent_posix}" 2>/dev/null || echo "{proj_parent_posix}")"',
                    "p --list",
                    "p alpha",
                    "pwd",
                    "p --remove projects",
                    f'cd "$(cygpath -u "{tpath_posix}" 2>/dev/null || echo "{tpath_posix}")"',
                    "mkcd nested/dir",
                    "pwd",
                ]
            )
            r1 = self._run_bash_snippet(script1, env=env)
            self.assertEqual(r1.returncode, 0, f"STDOUT:\n{r1.stdout}\nSTDERR:\n{r1.stderr}")
            self.assertIn("alpha-app", r1.stdout)

            work_env = {**env, "RIG_WORKSPACE": "work"}
            r_vs = self._run_bash_snippet(
                f'vs -h >/dev/null && vs "$(cygpath -u "{sln_sub_posix}" 2>/dev/null || echo "{sln_sub_posix}")" --what-if',
                env=work_env,
            )
            self.assertEqual(r_vs.returncode, 0, f"STDOUT:\n{r_vs.stdout}\nSTDERR:\n{r_vs.stderr}")
            self.assertIn('What if: Performing the operation "Open', r_vs.stdout)
            self.assertIn("Demo.sln", r_vs.stdout)

            # 2. Git shell workflow (nb, wip, unwip, b)
            repo = tpath / "git-work"
            init_git_repo(repo, "main")
            script2 = "\n".join(
                [
                    "set -e",
                    "nb feat/shell-test",
                    "echo hi > hello.txt",
                    'git add -A && git commit -m "feat: add hello"',
                    "echo tmp > wip.txt",
                    "wip",
                    "unwip",
                    "b main",
                    "git branch --show-current",
                ]
            )
            r2 = self._run_bash_snippet(script2, env=env, cwd=repo)
            self.assertEqual(r2.returncode, 0, f"STDOUT:\n{r2.stdout}\nSTDERR:\n{r2.stderr}")
            self.assertEqual(r2.stdout.strip().splitlines()[-1], "main")

            # 3. rerun filtering + nesting guard
            hist_file.write_text(
                "echo FIRST_CMD\nrerun ~1\necho rerun\n",
                encoding="utf-8",
                newline="\n",
            )
            script3 = "\n".join(
                [
                    "rerun -y ~2..1",
                    "if __RIG_IN_RERUN=1 rerun -y >/dev/null 2>&1; then exit 99; fi",
                ]
            )
            r3 = self._run_bash_snippet(script3, env=env)
            self.assertEqual(r3.returncode, 0, f"STDOUT:\n{r3.stdout}\nSTDERR:\n{r3.stderr}")
            self.assertIn("FIRST_CMD", r3.stdout, f"STDOUT:\n{r3.stdout}\nSTDERR:\n{r3.stderr}")
            self.assertIn("> echo rerun", r3.stdout, f"STDOUT:\n{r3.stdout}\nSTDERR:\n{r3.stderr}")


class TestProjectHelper(unittest.TestCase):
    def test_typo_tolerance_subsequence_and_frecency(self) -> None:
        p_mod = load_extensionless_module("p_helper_mod", BIN_DIR / "p-helper")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            names = ["rig", "pty-ring", "work-hours-tracker", "quickshell-demo", "app-alpha", "app-beta"]
            dirs = {}
            for name in names:
                d = root / name
                d.mkdir()
                dirs[name] = d
            projects = p_mod.discover_projects([root])
            now = 1_750_000_000.0

            # Exact, prefix, substring, subsequence
            self.assertEqual(p_mod.match_project("rig", projects, {}, now=now), dirs["rig"])
            self.assertEqual(p_mod.match_project("pty", projects, {}, now=now), dirs["pty-ring"])
            self.assertEqual(p_mod.match_project("hours", projects, {}, now=now), dirs["work-hours-tracker"])
            self.assertEqual(p_mod.match_project("wht", projects, {}, now=now), dirs["work-hours-tracker"])

            # Typo tolerance (transposition / substitution / omission)
            self.assertEqual(p_mod.match_project("rgi", projects, {}, now=now), dirs["rig"])
            self.assertEqual(p_mod.match_project("pty-rign", projects, {}, now=now), dirs["pty-ring"])
            self.assertEqual(p_mod.match_project("quikshl", projects, {}, now=now), dirs["quickshell-demo"])
            # 2-char typo should not wildly match unrelated dirs
            self.assertIsNone(p_mod.match_project("zz", projects, {}, now=now))

            # Frecency breaks ties between prefix matches and orders interactive list
            frec = {
                str(dirs["app-beta"].resolve()): {"count": 5.0, "last_used": now - 60.0},
                str(dirs["app-alpha"].resolve()): {"count": 2.0, "last_used": now - 3600.0 * 48.0},
            }
            self.assertEqual(p_mod.match_project("app", projects, frec, now=now), dirs["app-beta"])
            ranked = p_mod.rank_projects(projects, frec, now=now)
            self.assertEqual(ranked[0], dirs["app-beta"])
            self.assertEqual(ranked[1], dirs["app-alpha"])

    def test_p_helper_cli_record_list_and_resolve(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "projects"
            root.mkdir()
            (root / "demo-one").mkdir()
            (root / "demo-two").mkdir()
            frec_file = Path(tmp) / "p-frecency.json"
            env = {"RIG_PROJECT_FRECENCY": str(frec_file)}

            self.assertEqual(run_cli(BIN_DIR / "p-helper", ["record", str(root / "demo-two")], env=env).returncode, 0)
            res_resolve = run_cli(BIN_DIR / "p-helper", ["resolve", "demo", str(root)], env=env)
            self.assertEqual(res_resolve.returncode, 0, res_resolve.stderr)
            self.assertEqual(res_resolve.stdout.strip(), str(root / "demo-two"))

            res_typo = run_cli(BIN_DIR / "p-helper", ["resolve", "dmeo-one", str(root)], env=env)
            self.assertEqual(res_typo.returncode, 0, res_typo.stderr)
            self.assertEqual(res_typo.stdout.strip(), str(root / "demo-one"))

            res_list = run_cli(BIN_DIR / "p-helper", ["list", str(root)], env=env)
            self.assertEqual(res_list.returncode, 0, res_list.stderr)
            self.assertEqual(res_list.stdout.strip().splitlines()[0], str(root / "demo-two"))


class TestAskInteractiveAndPreview(unittest.TestCase):
    def _make_fake_agy(self, path: Path, log_file: Path) -> None:
        path.write_text(
            "#!/usr/bin/env python3\n"
            "import json, sys\n"
            f"with open({str(log_file)!r}, 'a', encoding='utf-8') as f:\n"
            "    f.write(json.dumps(sys.argv[1:]) + '\\n')\n"
            "print(json.dumps({'type': 'result', 'conversation_id': 'conv-test-1', 'text': 'mock answer'}))\n",
            encoding="utf-8",
        )
        path.chmod(0o755)

    def test_preview_confirm_and_interactive_prompt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            fake_agy = tpath / "fake-agy"
            log_file = tpath / "invocations.jsonl"
            ask_home = tpath / "ask-home"
            self._make_fake_agy(fake_agy, log_file)
            base_env = {
                "HOME": str(tpath / "home"),
                "RIG_ASK_HOME": str(ask_home),
                "RIG_ASK_EXECUTABLE": str(fake_agy),
            }
            (tpath / "home").mkdir()

            # 1. --preview prints assembled prompt without invoking agy
            res_prev = run_cli(BIN_DIR / "ask-helper", ["run", "--engine", "agy", "--preview", "explain", "rust"], env=base_env)
            self.assertEqual(res_prev.returncode, 0, res_prev.stderr)
            self.assertIn("ask preview", res_prev.stdout)
            self.assertIn("explain rust", res_prev.stdout)
            self.assertFalse(log_file.exists())

            # 2. --confirm with 'n' aborts without invoking agy
            res_no = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy", "--confirm", "check", "this"],
                env={**base_env, "RIG_TEST_CONFIRM_REPLY": "n"},
            )
            self.assertEqual(res_no.returncode, 0, res_no.stderr)
            self.assertIn("Aborted", res_no.stderr)
            self.assertFalse(log_file.exists())

            # 3. --confirm with 'y' proceeds and invokes agy
            res_yes = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy", "--confirm", "check", "this"],
                env={**base_env, "RIG_TEST_CONFIRM_REPLY": "y"},
            )
            self.assertEqual(res_yes.returncode, 0, res_yes.stderr)
            self.assertTrue(log_file.exists())
            logged = log_file.read_text(encoding="utf-8")
            self.assertIn("check this", logged)

            # 4. Interactive TTY mode with no args reads prompt from stdin
            log_file.unlink()
            res_tty = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy"],
                env={**base_env, "RIG_TEST_INTERACTIVE_TTY": "1"},
                stdin_text="what is a borrow checker?\n",
            )
            self.assertEqual(res_tty.returncode, 0, res_tty.stderr)
            self.assertIn("ask>", res_tty.stderr)
            self.assertIn("what is a borrow checker?", log_file.read_text(encoding="utf-8"))

            # 5. Interactive TTY mode with empty line aborts cleanly
            log_file.unlink()
            res_empty = run_cli(
                BIN_DIR / "ask-helper",
                ["run", "--engine", "agy"],
                env={**base_env, "RIG_TEST_INTERACTIVE_TTY": "1"},
                stdin_text="\n",
            )
            self.assertEqual(res_empty.returncode, 0, res_empty.stderr)
            self.assertFalse(log_file.exists())

    def test_lst_uses_ansi_when_color_forced_and_plain_when_piped(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            ring_file = Path(tmp) / "ring.json"
            ring_file.write_text(
                json.dumps([
                    {
                        "command": "cargo test",
                        "exit_code": 0,
                        "output": ["test result: ok."],
                        "output_ansi": ["test result: \x1b[32mok\x1b[0m."],
                    }
                ]),
                encoding="utf-8",
            )
            res_plain = run_cli(BIN_DIR / "ask-helper", ["lst", "1"], env={"RIG_TEST_PTY_RING_JSON": str(ring_file)})
            self.assertEqual(res_plain.returncode, 0, res_plain.stderr)
            self.assertNotIn("\x1b[32m", res_plain.stdout)
            self.assertIn("test result: ok.", res_plain.stdout)

            res_color = run_cli(
                BIN_DIR / "ask-helper",
                ["lst", "1"],
                env={"RIG_TEST_PTY_RING_JSON": str(ring_file), "NO_COLOR": "", "CLICOLOR_FORCE": "1"},
            )
            self.assertEqual(res_color.returncode, 0, res_color.stderr)
            self.assertIn("\x1b[32mok\x1b[0m", res_color.stdout)


class TestRigConfigSplit(unittest.TestCase):
    def test_split_configs_have_no_apt_or_plugins_and_legacy_fallback_works(self) -> None:
        apps = json.loads((REPO_ROOT / "rig.apps.json").read_text(encoding="utf-8"))
        dotfiles = json.loads((REPO_ROOT / "rig.dotfiles.json").read_text(encoding="utf-8"))
        self.assertFalse((REPO_ROOT / "rig.config.json").exists())
        self.assertTrue(apps.get("packages"))
        self.assertTrue(all("apt" not in p for p in apps["packages"]))
        self.assertNotIn("plugins", dotfiles.get("subsystems", {}))

        # Verify legacy single-file rig.config.json fallback still works
        with tempfile.TemporaryDirectory() as tmp:
            tpath = Path(tmp)
            sandbox_repo = tpath / "legacy-rig"
            sandbox_repo.mkdir()
            shutil.copy2(REPO_ROOT / "rig", sandbox_repo / "rig")
            shutil.copytree(REPO_ROOT / "scripts", sandbox_repo / "scripts", symlinks=True)
            shutil.copytree(REPO_ROOT / "configs", sandbox_repo / "configs", symlinks=True)
            shutil.copytree(REPO_ROOT / "workspaces", sandbox_repo / "workspaces", symlinks=True)
            merged = {**dotfiles, "packages": apps["packages"], "fonts": apps["fonts"]}
            (sandbox_repo / "rig.config.json").write_text(json.dumps(merged, indent=2) + "\n", encoding="utf-8")

            home_dir = tpath / "home"
            state_home = tpath / "state" / "rig"
            home_dir.mkdir(parents=True)
            base_args = ["--home-override", str(home_dir), "--state-home-override", str(state_home)]
            self.assertEqual(run_cli(sandbox_repo / "rig", [*base_args, "workspace", "use", "personal", "--no-apply"]).returncode, 0)
            res = run_cli(
                sandbox_repo / "rig",
                [*base_args, "apps", "list", "--mode", "terminal"],
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("arch=git", res.stdout)


if __name__ == "__main__":
    unittest.main(verbosity=2)
