#!/bin/bash
#
# install.sh - link this repo into ~/.claude and register its hooks.
#
#   ./install.sh             make the changes
#   ./install.sh --check     report only; exits 1 if anything would change
#   ./install.sh --dry-run   print what would change, change nothing
#   ./install.sh --no-hooks  skip ~/.claude/settings.json
#
# What it links:
#   agents/*.md    -> ~/.claude/agents/<file>
#   commands/*.md  -> ~/.claude/commands/<file>
#   skills/<n>.md  -> ~/.claude/skills/<n>/SKILL.md
#   workflows/ knowledge/ bin/  -> ~/.claude/<dir>   (whole directories)
#   bin/slice-*    -> ~/.local/bin/<name>              (commands call them by bare name)
# and registers each hook listed in hooks/hooks.json.
#
# It also checks, and only warns about, two things it does not change: that ~/.zshrc loads
# shell/claude-tmpdir.zsh (Claude Code temp files in ./.claude-tmp instead of /tmp), and that
# the global git ignore file lists .claude-tmp/.
#
# Safe to re-run: correct links are left alone. It never replaces a real file or a link that points
# somewhere else; it reports those and moves on. Paths listed in install.exclude are skipped.
# settings.json is merged, not rewritten, and backed up first.
#
# Restart Claude Code afterwards: agents, commands and hooks load at session start.
# Compatible with macOS /bin/bash 3.2. Needs python3 for the settings merge.

set -u

REPO=$(cd "$(dirname "$0")" && pwd -P)
CLAUDE="$HOME/.claude"
LOCALBIN="$HOME/.local/bin"
SETTINGS="$CLAUDE/settings.json"

MODE=apply
HOOKS=yes
for arg in "$@"; do
  case "$arg" in
    --check)    MODE=check ;;
    --dry-run)  MODE=dry ;;
    --no-hooks) HOOKS=no ;;
    -h|--help)  sed -n '3,28p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
  esac
done

CHANGES=0
WARNINGS=0

excluded() {
  [ -f "$REPO/install.exclude" ] || return 1
  grep -v '^[[:space:]]*#' "$REPO/install.exclude" | grep -qxF "$1"
}

# link <repo-relative source> <absolute target>
link() {
  src="$REPO/$1"
  dst="$2"
  if excluded "$1"; then
    return
  fi
  if [ -L "$dst" ]; then
    cur=$(readlink "$dst")
    if [ "$cur" = "$src" ]; then
      return
    fi
    echo "WARN   $dst links to $cur, not $src; left as is"
    WARNINGS=$((WARNINGS + 1))
    return
  fi
  if [ -e "$dst" ]; then
    echo "WARN   $dst is a real file or directory; left as is"
    WARNINGS=$((WARNINGS + 1))
    return
  fi
  CHANGES=$((CHANGES + 1))
  if [ "$MODE" = apply ]; then
    mkdir -p "$(dirname "$dst")" && ln -s "$src" "$dst" && echo "LINK   $dst -> $src"
  else
    echo "WOULD  link $dst -> $src"
  fi
}

for f in "$REPO"/agents/*.md; do
  [ -e "$f" ] && link "agents/$(basename "$f")" "$CLAUDE/agents/$(basename "$f")"
done
for f in "$REPO"/commands/*.md; do
  [ -e "$f" ] && link "commands/$(basename "$f")" "$CLAUDE/commands/$(basename "$f")"
done
for f in "$REPO"/skills/*.md; do
  [ -e "$f" ] || continue
  n=$(basename "$f" .md)
  link "skills/$n.md" "$CLAUDE/skills/$n/SKILL.md"
done
for d in workflows knowledge bin; do
  [ -d "$REPO/$d" ] && link "$d" "$CLAUDE/$d"
done
for f in "$REPO"/bin/slice-*; do
  [ -f "$f" ] && link "bin/$(basename "$f")" "$LOCALBIN/$(basename "$f")"
done

case ":$PATH:" in
  *":$LOCALBIN:"*) ;;
  *) echo "WARN   $LOCALBIN is not on PATH; the slice commands call slice-msg, slice-snap and slice-mutate by name"
     WARNINGS=$((WARNINGS + 1)) ;;
esac

# Claude Code temp folder: checked only; install.sh never edits shell startup files or git config.
if [ -f "$HOME/.zshrc" ] && ! grep -qE 'claude-tmpdir\.zsh|CLAUDE_CODE_TMPDIR' "$HOME/.zshrc"; then
  echo "WARN   ~/.zshrc does not load shell/claude-tmpdir.zsh; Claude Code temp files stay in /tmp. Add:"
  echo "         source \"$REPO/shell/claude-tmpdir.zsh\""
  WARNINGS=$((WARNINGS + 1))
fi
if command -v git >/dev/null 2>&1; then
  ignorefile=$(git config --global --path core.excludesFile 2>/dev/null)
  [ -n "$ignorefile" ] || ignorefile="${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore"
  if ! { [ -f "$ignorefile" ] && grep -qxE '/?\.claude-tmp/?' "$ignorefile"; }; then
    echo "WARN   $ignorefile does not list .claude-tmp/; the wrapper's temp folders would show in git status"
    WARNINGS=$((WARNINGS + 1))
  fi
fi

if [ "$HOOKS" = yes ]; then
  if ! command -v python3 >/dev/null 2>&1; then
    echo "WARN   python3 not found; hooks not registered"
    WARNINGS=$((WARNINGS + 1))
  else
    # Prefer a $HOME-relative command so settings.json stays portable across machines.
    case "$REPO" in
      "$HOME"/*) HOOKDIR="\$HOME/${REPO#"$HOME"/}/hooks" ;;
      *)         HOOKDIR="$REPO/hooks" ;;
    esac
    read -r -d '' MERGE_PY <<'PYEOF'
import json, os, shutil, sys, time

manifest, settings, hookdir, mode = sys.argv[1:5]
wanted = json.load(open(manifest))["hooks"]

if os.path.exists(settings):
    with open(settings) as f:
        data = json.load(f)
else:
    data = {}

hooks = data.setdefault("hooks", {})
changes = []
for h in wanted:
    cmd = hookdir + "/" + h["script"]
    groups = hooks.setdefault(h["event"], [])
    found = None
    for g in groups:
        for entry in g.get("hooks", []):
            if entry.get("type") == "command" and entry.get("command", "").endswith("/" + h["script"]):
                found = (g, entry)
    if found is None:
        groups.append({"matcher": h["matcher"], "hooks": [{"type": "command", "command": cmd}]})
        changes.append("add    %s %s -> %s" % (h["event"], h["matcher"], h["script"]))
        continue
    g, entry = found
    if g.get("matcher") != h["matcher"] or entry["command"] != cmd:
        if len(g["hooks"]) == 1:
            g["matcher"] = h["matcher"]
            entry["command"] = cmd
            changes.append("update %s %s -> %s" % (h["event"], h["matcher"], h["script"]))
        else:
            print("WARN   %s shares a hook group with other hooks; not changed" % h["script"])

for c in changes:
    print(("HOOK   " if mode == "apply" else "WOULD  hook ") + c)
if changes and mode == "apply":
    if os.path.exists(settings):
        backup = settings + ".bak-" + time.strftime("%Y%m%d-%H%M%S")
        shutil.copy2(settings, backup)
        print("BACKUP " + backup)
    tmp = settings + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, settings)
print("CHANGES %d" % len(changes))
PYEOF
    out=$(python3 -I -c "$MERGE_PY" "$REPO/hooks/hooks.json" "$SETTINGS" "$HOOKDIR" "$MODE")
    status=$?
    if [ $status -ne 0 ]; then
      echo "WARN   hook registration failed (settings.json unchanged)"
      WARNINGS=$((WARNINGS + 1))
    else
      echo "$out" | grep -v '^CHANGES '
      n=$(echo "$out" | sed -n 's/^CHANGES //p')
      CHANGES=$((CHANGES + ${n:-0}))
      w=$(echo "$out" | grep -c '^WARN ')
      WARNINGS=$((WARNINGS + w))
    fi
  fi
fi

case "$MODE" in
  apply) verb="made" ;;
  *)     verb="needed" ;;
esac
echo "Done: $CHANGES change(s) $verb, $WARNINGS warning(s)."
[ "$MODE" = apply ] && [ "$CHANGES" -gt 0 ] && echo "Restart Claude Code to load new agents, commands and hooks."
[ "$MODE" = check ] && [ "$CHANGES" -gt 0 ] && exit 1
exit 0
