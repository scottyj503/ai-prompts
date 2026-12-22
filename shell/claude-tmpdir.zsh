# claude-tmpdir.zsh - keep Claude Code's temp files in the launch folder, not /private/tmp.
#
# Source it from ~/.zshrc:
#   source "$HOME/code/scottyj503/ai/shell/claude-tmpdir.zsh"
#
# Claude Code puts its session scratchpad, sockets and other temp files under CLAUDE_CODE_TMPDIR,
# which defaults to the system temp folder (/tmp, which on macOS is /private/tmp). This wrapper sets
# it to ./.claude-tmp of the folder claude starts in. Aliases such as `cl` expand to `claude ...`
# and so go through it too. An explicit CLAUDE_CODE_TMPDIR is kept.
#
# - Add `.claude-tmp/` to your global git ignore file (install.sh warns if it is missing).
# - Nothing cleans it up the way a reboot clears /private/tmp; delete old ones when you like.
# - Claude Code refuses a temp folder that is a symlink or owned by someone else, hence mkdir/chmod.
# - Only shells that source this file use it: IDE extensions and the desktop app still use /tmp.

claude() {
  if [[ -n "${CLAUDE_CODE_TMPDIR-}" ]]; then
    command claude "$@"
    return
  fi
  local d="$PWD/.claude-tmp"
  mkdir -p "$d" && chmod 700 "$d" || return
  CLAUDE_CODE_TMPDIR="$d" command claude "$@"
}
