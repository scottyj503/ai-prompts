#!/bin/bash
#
# guard-tmp-writes.sh - PreToolUse(Write|Edit|MultiEdit|NotebookEdit|Bash) hook for Claude Code.
#
# The sandbox denies writes to /tmp, and the denial has lost reports before (a review written to
# /tmp/... just vanished). This blocks the write up front, with a pointer to the session scratchpad.
# The scratchpad itself lives under /private/tmp/claude-<uid>/ and is allowed. When claude starts
# through shell/claude-tmpdir.zsh it lives in ./.claude-tmp of the launch folder instead, which
# this hook never blocks.
#
# Bash coverage is best-effort: redirects (> >>), tee, --out/-o, and cp/mv whose last argument is
# under /tmp. Reads from /tmp are not blocked.
#
# Exit 2 = block (stderr goes back to Claude). Exit 0 = allow.

INPUT=$(cat 2>/dev/null) || exit 0
[ -z "$INPUT" ] && exit 0

printf '%s' "$INPUT" | python3 -I -c '
import json, re, shlex, sys

TMP = r"/(?:private/)?tmp/(?!claude-\d+/)"
MSG = ("BLOCKED: writes to /tmp are denied by the sandbox. Use the session scratchpad directory "
       "given in the system prompt (or ./.scratch/, gitignored), and pass its absolute path to subagents.")

try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
tool = d.get("tool_name") or ""
ti = d.get("tool_input") or {}

if tool in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
    p = str(ti.get("file_path") or ti.get("notebook_path") or "")
    if re.match(TMP, p) or p in ("/tmp", "/private/tmp"):
        print(MSG, file=sys.stderr); sys.exit(2)
    sys.exit(0)

if tool == "Bash":
    cmd = str(ti.get("command") or "")
    patterns = [
        r">>?\s*" + TMP,                    # > /tmp/x, >> /tmp/x
        r"\btee\s+(?:-a\s+)?" + TMP,         # tee /tmp/x
        r"(?:--out(?:put)?[=\s]|\s-o\s+)" + TMP,  # --out /tmp/x, -o /tmp/x
    ]
    if any(re.search(p, cmd) for p in patterns):
        print(MSG, file=sys.stderr); sys.exit(2)
    for seg in re.split(r"[;&|]+", cmd):
        try:
            words = shlex.split(seg)
        except ValueError:
            continue
        if len(words) >= 3 and words[0] in ("cp", "mv") and re.match(TMP, words[-1]):
            print(MSG, file=sys.stderr); sys.exit(2)
sys.exit(0)
'
