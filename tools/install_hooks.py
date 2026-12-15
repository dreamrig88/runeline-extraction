#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》本地 Git pre-commit 钩子安装与卸载工具（零第三方依赖）

用法：
  python tools/install_hooks.py              # 安装/更新受控 pre-commit 钩子（秒级跑 check_project.py --quick）
  python tools/install_hooks.py --force      # 强制覆写已有的非受控 pre-commit 钩子
  python tools/install_hooks.py --uninstall  # 安全卸载受控 pre-commit 钩子（不误删非受控钩子）
"""

from __future__ import annotations

import argparse
import os
import stat
import sys
from pathlib import Path

HOOK_MARKER: str = "# managed-by: runeline-install-hooks"

_HOOK_CONTENT: str = (
    "#!/bin/sh\n"
    f"{HOOK_MARKER}\n"
    "# Run governance static guard before every commit (emergency bypass: git commit --no-verify).\n"
    "\n"
    'if [ ! -f "tools/check_project.py" ]; then\n'
    "  exit 0\n"
    "fi\n"
    "\n"
    "if command -v python >/dev/null 2>&1; then\n"
    "  exec python tools/check_project.py --quick\n"
    "elif command -v python3 >/dev/null 2>&1; then\n"
    "  exec python3 tools/check_project.py --quick\n"
    "else\n"
    '  echo "[pre-commit] ERROR: python/python3 not found; cannot run tools/check_project.py --quick" >&2\n'
    "  exit 1\n"
    "fi\n"
)


def _resolve_hooks_dir(repo_root: Path) -> Path | None:
    dot_git = repo_root / ".git"
    if dot_git.is_dir():
        return dot_git / "hooks"
    if dot_git.is_file():
        first_line = dot_git.read_text(encoding="utf-8").splitlines()
        if not first_line or not first_line[0].startswith("gitdir:"):
            return None
        raw_gitdir = first_line[0].split(":", 1)[1].strip()
        gitdir = Path(raw_gitdir)
        if not gitdir.is_absolute():
            gitdir = (repo_root / gitdir).resolve()
        commondir_file = gitdir / "commondir"
        if commondir_file.is_file():
            raw_common = commondir_file.read_text(encoding="utf-8").strip()
            common = Path(raw_common)
            if not common.is_absolute():
                common = (gitdir / common).resolve()
            return common / "hooks"
        return gitdir / "hooks"
    return None


def _is_managed_hook(hook_path: Path) -> bool:
    try:
        return HOOK_MARKER in hook_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return False


def install_pre_commit(repo_root: Path, force: bool = False) -> tuple[bool, str]:
    """Install (or idempotently refresh) the managed LF-only Git pre-commit hook."""
    hooks_dir = _resolve_hooks_dir(repo_root)
    if hooks_dir is None:
        return False, f"未在 {repo_root} 找到有效的 .git 目录或 worktree 指针"

    hooks_dir.mkdir(parents=True, exist_ok=True)
    hook_path = hooks_dir / "pre-commit"

    if hook_path.exists() and not _is_managed_hook(hook_path) and not force:
        return (
            False,
            f"检测到已存在的非受控钩子 {hook_path}；为防误覆盖已停止。如确认替换请加 --force。",
        )

    with hook_path.open("w", encoding="utf-8", newline="\n") as fh:
        fh.write(_HOOK_CONTENT)

    try:
        mode = os.stat(hook_path).st_mode
        os.chmod(hook_path, mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    except OSError:
        pass

    return True, f"已安装受控 pre-commit 钩子: {hook_path}"


def uninstall_pre_commit(repo_root: Path) -> tuple[bool, str]:
    """Safely remove the managed Git pre-commit hook without touching foreign hooks."""
    hooks_dir = _resolve_hooks_dir(repo_root)
    if hooks_dir is None:
        return False, f"未在 {repo_root} 找到有效的 .git 目录或 worktree 指针"

    hook_path = hooks_dir / "pre-commit"
    if not hook_path.exists():
        return True, f"未发现 pre-commit 钩子，无需卸载: {hook_path}"

    if not _is_managed_hook(hook_path):
        return False, f"拒绝删除非受控钩子（缺少 {HOOK_MARKER}）: {hook_path}"

    hook_path.unlink()
    return True, f"已卸载受控 pre-commit 钩子: {hook_path}"


def _ensure_utf8_streams() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except OSError:
                pass


def main(argv: list[str] | None = None) -> int:
    _ensure_utf8_streams()
    parser = argparse.ArgumentParser(description="安装/卸载《灵纹产线：深渊撤离》本地 pre-commit 钩子")
    parser.add_argument(
        "--repo",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Git 仓库或 worktree 根目录（默认自动定位）",
    )
    parser.add_argument("--force", action="store_true", help="强制覆盖已存在的非受控 pre-commit 钩子")
    parser.add_argument("--uninstall", action="store_true", help="安全卸载受控 pre-commit 钩子")
    args = parser.parse_args(argv)

    repo = args.repo.resolve()
    if args.uninstall:
        ok, msg = uninstall_pre_commit(repo)
    else:
        ok, msg = install_pre_commit(repo, force=args.force)

    print(f"[{'PASS' if ok else 'FAIL'}] {msg}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
