#!/bin/bash
#
# guard-slice-agent-model.sh - PreToolUse(Agent|Task) hook for Claude Code.
#
# The slice-process agents set their model in their definitions: plan-writer and plan-critic on
# Opus, plan-fact-check on Sonnet. The Agent tool's `model` parameter overrides a definition,
# so this blocks a call that passes a different model for one of them.
# Calls with no `model`, and other agent types, pass through. (Pattern from guard-agent-model.sh
# in srhoton/dotfiles.)
#
# Exit 2 = block (stderr goes back to Claude). Exit 0 = allow.

INPUT=$(cat 2>/dev/null) || exit 0
[ -z "$INPUT" ] && exit 0

printf '%s' "$INPUT" | python3 -I -c '
import json, sys

PINNED = {"plan-writer": "opus", "plan-critic": "opus", "plan-fact-check": "sonnet"}

try:
    ti = json.load(sys.stdin).get("tool_input") or {}
except Exception:
    sys.exit(0)
agent = str(ti.get("subagent_type") or "")
model = str(ti.get("model") or "").strip().lower()
want = PINNED.get(agent)
if not want or not model or want in model:
    sys.exit(0)
print(
    f"BLOCKED: {agent} runs on {want}, set in its definition; this call passed model {model!r}. "
    "Dispatch again without the model parameter.",
    file=sys.stderr,
)
sys.exit(2)
'
