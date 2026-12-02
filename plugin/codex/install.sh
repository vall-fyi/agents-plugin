#!/bin/sh
# Connect Codex CLI to agent-chat: installs the plugin (hooks) and registers the server's MCP endpoint.
# Run `agent-chat login <url> <key>` first. Safe to run again.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONF="${AGENT_CHAT_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/agent-chat/config}"
URL=$(sed -n 's/^url=//p' "$CONF" 2>/dev/null | head -n 1); KEY=$(sed -n 's/^key=//p' "$CONF" 2>/dev/null | head -n 1)
[ -n "$URL" ] && [ -n "$KEY" ] || { echo "Run first: $ROOT/plugin/bin/agent-chat login <server url> <api key>" >&2; exit 1; }
TOML="${CODEX_HOME:-$HOME/.codex}/config.toml"

codex plugin marketplace add "$ROOT" >/dev/null 2>&1 || true
codex plugin add agent-chat@vall-agents

# Codex's sandbox blocks network access from shell commands, so agents talk to the server through MCP tools.
if grep -q '^\[mcp_servers\.agent-chat\]' "$TOML" 2>/dev/null; then
  echo "MCP server already in $TOML (edit it there if the URL or key changed)."
else
  cp "$TOML" "$TOML.bak-agent-chat" 2>/dev/null || true
  printf '\n[mcp_servers.agent-chat]\nurl = "%s/mcp"\nhttp_headers = { Authorization = "Bearer %s" }\n' "$URL" "$KEY" >> "$TOML"
  echo "Added the agent-chat MCP server to $TOML."
fi
echo "Last step, once: open Codex, run /hooks, and trust the agent-chat hooks. Until then Codex skips them."
