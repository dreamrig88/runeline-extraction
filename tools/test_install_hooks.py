#!/usr/bin/env python3
"""Unit tests for tools/install_hooks.py (local Git pre-commit hook installer)."""

from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import install_hooks  # noqa: E402


class InstallHooksTests(unittest.TestCase):
    def test_install_creates_managed_lf_pre_commit_and_is_idempotent(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = Path(td) / "repo"
            (repo / ".git" / "hooks").mkdir(parents=True)

            ok, msg = install_hooks.install_pre_commit(repo, force=False)
            self.assertTrue(ok, msg)

            hook = repo / ".git" / "hooks" / "pre-commit"
            self.assertTrue(hook.is_file())
            raw = hook.read_bytes()
            self.assertIn(b"\n", raw)
            self.assertNotIn(b"\r\n", raw)

            text = raw.decode("utf-8")
            self.assertIn(install_hooks.HOOK_MARKER, text)
            self.assertIn("tools/check_project.py --quick", text)

            # Idempotent re-install without --force succeeds
            ok2, msg2 = install_hooks.install_pre_commit(repo, force=False)
            self.assertTrue(ok2, msg2)

    def test_install_refuses_foreign_hook_and_writes_lf(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = Path(td) / "repo"
            hooks_dir = repo / ".git" / "hooks"
            hooks_dir.mkdir(parents=True)
            hook = hooks_dir / "pre-commit"
            foreign = "#!/bin/sh\necho custom\n"
            hook.write_bytes(foreign.encode("utf-8"))

            ok, msg = install_hooks.install_pre_commit(repo, force=False)
            self.assertFalse(ok)
            self.assertIn("--force", msg)
            self.assertEqual(hook.read_bytes().decode("utf-8"), foreign)

            ok_force, msg_force = install_hooks.install_pre_commit(repo, force=True)
            self.assertTrue(ok_force, msg_force)
            raw = hook.read_bytes()
            self.assertNotIn(b"\r\n", raw)
            self.assertIn(install_hooks.HOOK_MARKER.encode("utf-8"), raw)

    def test_uninstall_removes_managed_hook_but_refuses_foreign_hook(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = Path(td) / "repo"
            hooks_dir = repo / ".git" / "hooks"
            hooks_dir.mkdir(parents=True)
            hook = hooks_dir / "pre-commit"

            # Missing hook -> uninstall succeeds cleanly
            ok_missing, msg_missing = install_hooks.uninstall_pre_commit(repo)
            self.assertTrue(ok_missing, msg_missing)

            # Managed hook -> uninstall deletes it
            ok_inst, _ = install_hooks.install_pre_commit(repo)
            self.assertTrue(ok_inst)
            ok_un, msg_un = install_hooks.uninstall_pre_commit(repo)
            self.assertTrue(ok_un, msg_un)
            self.assertFalse(hook.exists())

            # Foreign hook -> uninstall refuses and preserves file
            foreign = "#!/bin/sh\necho keep-me\n"
            hook.write_bytes(foreign.encode("utf-8"))
            ok_for, _ = install_hooks.uninstall_pre_commit(repo)
            self.assertFalse(ok_for)
            self.assertEqual(hook.read_bytes().decode("utf-8"), foreign)

    def test_install_supports_linked_worktree_git_file(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            common_git = base / "main" / ".git"
            wt_gitdir = common_git / "worktrees" / "wt1"
            (common_git / "hooks").mkdir(parents=True)
            wt_gitdir.mkdir(parents=True)
            (wt_gitdir / "commondir").write_text("../..\n", encoding="utf-8")

            wt_root = base / "wt1"
            wt_root.mkdir(parents=True)
            (wt_root / ".git").write_text(f"gitdir: {wt_gitdir.as_posix()}\n", encoding="utf-8")

            ok, msg = install_hooks.install_pre_commit(wt_root)
            self.assertTrue(ok, msg)
            hook = common_git / "hooks" / "pre-commit"
            self.assertTrue(hook.is_file())
            self.assertNotIn(b"\r\n", hook.read_bytes())

    def test_cli_handles_cp1252_stdout_without_unicode_error(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            repo = Path(td) / "repo"
            (repo / ".git" / "hooks").mkdir(parents=True)
            env = {**os.environ, "PYTHONUTF8": "0", "PYTHONIOENCODING": "cp1252"}
            proc = subprocess.run(
                [sys.executable, str(TOOLS_DIR / "install_hooks.py"), "--repo", str(repo)],
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            self.assertNotIn("UnicodeEncodeError", proc.stderr)


if __name__ == "__main__":
    unittest.main()
