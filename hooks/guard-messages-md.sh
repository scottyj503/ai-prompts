#!/bin/bash
#
# guard-messages-md.sh - PreToolUse(Edit|MultiEdit|Write) hook for Claude Code.
#
# MESSAGES.md in a slice folder is an append-only log (~/.claude/knowledge/slice-process.md).
# Edits in place have rewritten history before, so this blocks Edit/MultiEdit on any file named
# MESSAGES.md, and Write to one that already exists. Creating a new MESSAGES.md is allowed.
# Appends go through `slice-msg`, which uses >> from Bash.
#
# Exit 2 = block (stderr goes back to Claude). Exit 0 = allow.

INPUT=$(cat 2>/dev/null) || exit 0
[ -z "$INPUT" ] && exit 0

printf '%s' "$INPUT" | python3 -I -c '
import json, os, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
tool = d.get("tool_name") or ""
path = str((d.get("tool_input") or {}).get("file_path") or "")
if os.path.basename(path) != "MESSAGES.md":
    sys.exit(0)
if tool in ("Edit", "MultiEdit") or (tool == "Write" and os.path.exists(path)):
    print(
        f"BLOCKED: {path} is an append-only log. Append with:\n"
        "  slice-msg <slice-dir> <from> <to> <note> \"<exact text>\" [<section>]\n"
        "or mark a failed send with: slice-msg --failed <slice-dir> \"<error>\"",
        file=sys.stderr,
    )
    sys.exit(2)
sys.exit(0)
'
