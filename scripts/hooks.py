#!/usr/bin/env python3
"""Adds or removes the Claude Code hooks that nudge Soft Gaze.

  hooks.py install            on the Mac that runs Soft Gaze
  hooks.py install --remote   on a machine listed under "watch" in config.json
  hooks.py remove
"""
import argparse
import json
import os
import pathlib
import shutil
import sys
import time

MARK = "# soft-gaze"
LOCAL = f'touch "$HOME/Library/Application Support/SoftGaze/nudge" 2>/dev/null || true {MARK}'
REMOTE = f"echo nudge >> ~/.soft-gaze-nudge {MARK}"

# When it's your turn: Claude finished, failed, wants permission, or asked a question.
EVENTS = [("Stop", None), ("StopFailure", None), ("PermissionRequest", None), ("PreToolUse", "AskUserQuestion")]


def strip_group(group):
    """The group without our command, or None if ours was all it had."""
    hooks = group.get("hooks", [])
    kept = [hook for hook in hooks if not hook.get("command", "").endswith(MARK)]
    if len(kept) == len(hooks):
        return group
    return {**group, "hooks": kept} if kept else None


def without_ours(settings):
    hooks = {}
    for event, groups in settings.get("hooks", {}).items():
        kept = [group for group in map(strip_group, groups) if group is not None]
        if kept or not groups:
            hooks[event] = kept
    result = dict(settings)
    if hooks or settings.get("hooks") == {}:
        result["hooks"] = hooks
    else:
        result.pop("hooks", None)
    return result


def with_ours(settings, command):
    result = without_ours(settings)
    result["hooks"] = dict(result.get("hooks", {}))
    for event, matcher in EVENTS:
        group = {"hooks": [{"type": "command", "command": command}]}
        if matcher:
            group = {"matcher": matcher, **group}
        result["hooks"][event] = result["hooks"].get(event, []) + [group]
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["install", "remove"])
    parser.add_argument("--remote", action="store_true", help="for a machine reached over SSH")
    parser.add_argument("--settings", type=pathlib.Path, default=pathlib.Path.home() / ".claude" / "settings.json")
    options = parser.parse_args()

    path = options.settings.resolve()  # so a symlinked settings file stays a symlink
    before = {}
    if path.exists():
        try:
            before = json.loads(path.read_text())
        except ValueError as error:
            sys.exit(f"{path} isn't valid JSON, so it was left alone: {error}")

    if options.action == "install":
        after = with_ours(before, REMOTE if options.remote else LOCAL)
    else:
        after = without_ours(before)
    if after == before:
        print("nothing to change")
        return

    path.parent.mkdir(parents=True, exist_ok=True)
    draft = path.with_name(path.name + ".soft-gaze-draft")
    if path.exists():
        backup = path.with_name(f"{path.name}.bak-{time.strftime('%Y%m%d-%H%M%S')}")
        shutil.copy2(path, backup)
        shutil.copy2(path, draft)  # brings the file's permissions along
        print(f"backup: {backup}")
    draft.write_text(json.dumps(after, indent=2, ensure_ascii=False) + "\n")
    os.replace(draft, path)
    print(f"{options.action}: done, in {path}")


if __name__ == "__main__":
    main()
