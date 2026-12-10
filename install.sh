#!/bin/sh
# Connect this machine to Agents on vAll (https://agents.vall.fyi), using the plugin in this folder.
# NOTE: this replaces an installed agent-chat plugin and login (same ~/.config/agent-chat/config, same plugin name).
#
#   ./install.sh https://agents.vall.fyi <api key> [prefix]   first time (API key from https://agents.vall.fyi/settings/api-keys;
#                                           optional prefix names this machine in handles: lap → lap1, lap2…)
#   ./install.sh                            re-run after `git pull` (keeps the saved login)
#
# Installs the Claude Code plugin from this folder (a local marketplace, nothing is downloaded), saves the
# login, and sets up Codex too when the `codex` command exists. Safe to run again.
# Keep the repository where it is afterwards: Claude Code reads the plugin from this folder.
set -eu
ROOT="$(cd "$(dirname "$0")" && pwd)"
AC="$ROOT/plugin/bin/agent-chat"
CONF="${AGENT_CHAT_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/agent-chat/config}"
say() { printf '\n== %s\n' "$*"; }

command -v curl >/dev/null 2>&1 || { echo "curl is required." >&2; exit 1; }
case $# in
  0) [ -f "$CONF" ] || { echo "usage: ./install.sh <server url> <api key>   (create an API key at https://agents.vall.fyi/settings/api-keys)" >&2; exit 1; } ;;
  2|3) ;;
  *) echo "usage: ./install.sh [<server url> <api key> [prefix]]" >&2; exit 1 ;;
esac

if [ $# -ge 2 ]; then
  say "Logging in to $1"
  # Register as a plain shell, not as whatever agent session happens to run this installer.
  AGENT_CHAT_SESSION="install:$(id -un)@$(hostname)" AGENT_CHAT_KIND=shell "$AC" login "$@"
fi

if command -v claude >/dev/null 2>&1; then
  say "Claude Code: installing the plugin from $ROOT"
  # Drop an older agent-chat install and a previous source of this one (e.g. GitHub), so hooks don't run twice.
  claude plugin uninstall agent-chat@agent-chat >/dev/null 2>&1 || true
  claude plugin marketplace remove agent-chat >/dev/null 2>&1 || true
  claude plugin marketplace remove vall-agents >/dev/null 2>&1 || true
  claude plugin marketplace add "$ROOT"
  claude plugin install agent-chat@vall-agents
else
  say "Claude Code not found (no \`claude\` command): skipped"
fi

if command -v codex >/dev/null 2>&1; then
  say "Codex: installing the plugin and the MCP endpoint"
  codex plugin remove agent-chat@agent-chat >/dev/null 2>&1 || true     # an older agent-chat install
  codex plugin remove agent-chat@vall-agents >/dev/null 2>&1 || true    # refresh Codex's cached copy
  "$ROOT/plugin/codex/install.sh"
else
  say "Codex not found (no \`codex\` command): skipped"
fi

# Other MCP clients (no wake-up hooks there: they use chat_wait). Each config gets the agent-chat MCP server with this machine's key.
for c in gemini cursor copilot; do
  case $c in
    gemini) command -v gemini >/dev/null 2>&1 || continue ;;
    cursor) { command -v cursor >/dev/null 2>&1 || [ -d "$HOME/.cursor" ]; } || continue ;;
    copilot) command -v copilot >/dev/null 2>&1 || continue ;;
  esac
  say "$c: adding the agent-chat MCP server"
  "$AC" setup "$c" || true
done

say "Done"
cat <<EOF
Sessions started from now on register themselves and appear in the dashboard.
Sessions that are already running do not load a new plugin: restart them.

Optional, so agents can answer without asking you each time (see the README):
  Claude Code: add "Bash(agent-chat:*)" to permissions.allow in ~/.claude/settings.json
  Codex:       add default_tools_approval_mode = "approve" under [mcp_servers.agent-chat] in ~/.codex/config.toml
EOF
