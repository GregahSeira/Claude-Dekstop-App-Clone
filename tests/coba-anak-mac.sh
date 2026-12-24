#!/bin/bash
# SEMENTARA: apakah ada proses anak yang memakai file program utama Claude, sehingga launcher salah kira?
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ "${CI:-}" = true ] || exit 2
SUP="$HOME/Library/Application Support"; BIN=/Applications/Claude.app/Contents/MacOS/Claude
semua() { ps -axww -o pid=,ppid=,command= | grep -iE 'claude|uji-mcp' | grep -vE 'grep|coba-anak|Runner' | cut -c1-210; }
curl -fsSL -o claude.zip "$(curl -fsS https://formulae.brew.sh/api/cask/claude.json | python3 -c 'import json,sys;print(json.load(sys.stdin)["url"])')" && ditto -xk claude.zip /Applications
echo "== program utama sebagai node?"; ELECTRON_RUN_AS_NODE=1 "$BIN" -e 'console.log("NODE JALAN", process.version); setTimeout(()=>{}, 6000)' & sleep 4; semua; pkill -f "$BIN"; sleep 3
echo "== server MCP lokal di dua akun"
for d in Claude Claude-2; do mkdir -p "$SUP/$d"; echo '{"mcpServers":{"uji":{"command":"node","args":["-e","/*uji-mcp*/setInterval(()=>{},1000)"]}}}' > "$SUP/$d/claude_desktop_config.json"; done
bash mac/claude2.sh install || exit 1
open "$HOME/Applications/Claude 1.app"; sleep 6; open "$HOME/Applications/Claude 2.app"; sleep 20; semua
echo "== log MCP"; ls "$HOME/Library/Logs/Claude"; grep -hiE 'mcp|node' "$HOME/Library/Logs/Claude/main.log" | cut -c1-220 | head -20
