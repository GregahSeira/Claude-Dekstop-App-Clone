#!/bin/bash
# SEMENTARA: apa yang terjadi saat Claude update sendiri ketika dua akun terbuka.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ "${CI:-}" = true ] || exit 2
SUP="$HOME/Library/Application Support"; BIN=/Applications/Claude.app/Contents/MacOS/Claude; LOG="$HOME/Library/Logs/Claude/main.log"
OUT="$PWD/out"; mkdir -p "$OUT"
procs() { ps -axww -o pid=,command= | awk -v bin="$BIN " '{ p = $1; sub(/^ *[0-9]+ +/, "") } index($0 " ", bin) == 1 { print p "\t" $0 }'; }
kedua() { procs | grep -- --user-data-dir | cut -f1 | head -1; }
utama() { procs | grep -v -- --user-data-dir | cut -f1 | head -1; }
versi() { defaults read /Applications/Claude.app/Contents/Info.plist CFBundleShortVersionString; }
lihat() { echo "$(date +%T) $1: versi di disk=$(versi) utama=$(utama) kedua=$(kedua) shipit=$(pgrep -fl ShipIt | grep -v pgrep | wc -l | tr -d ' ')"; }
quit() { osascript -l JavaScript -e "ObjC.import('AppKit'); \$.NSRunningApplication.runningApplicationWithProcessIdentifier($1).terminate" >/dev/null; }
sw_vers -productVersion
curl -fsSL -o claude.zip https://downloads.claude.ai/releases/darwin/universal/19.39161.7/Claude-8886f361d995f1da5d3c7526d77094a0002371a4.zip && ditto -xk claude.zip /Applications; codesign -v /Applications/Claude.app && echo "tanda tangan sah"
bash mac/claude2.sh install || exit 1; lihat awal
open "$HOME/Applications/Claude 1.app"; sleep 8; open "$HOME/Applications/Claude 2.app"; sleep 8; lihat "dua-duanya terbuka"
ID=$(cat "$SUP/Claude-2/ant-did")
for i in $(seq 1 18); do grep -qiE 'update.*downloaded|downloaded.*update' "$LOG" && break; sleep 10; done; lihat "unduhan update"
grep -iE 'updater|shipit|update' "$LOG" | cut -c1-220 | tail -25
quit "$(utama)"; for i in 1 2 3; do sleep 8; lihat "setelah utama ditutup"; done
screencapture -x "$OUT/u1.png"
open "$HOME/Applications/Claude 1.app"; sleep 10; lihat "Claude 1 dibuka lagi saat Claude 2 masih hidup"
quit "$(utama)"; quit "$(kedua)"; for i in 1 2 3 4; do sleep 8; lihat "setelah dua-duanya ditutup"; done
open "$HOME/Applications/Claude 2.app"; sleep 6; open "$HOME/Applications/Claude 1.app"; sleep 10; lihat "dibuka lagi lewat launcher"; procs
[ "$(cat "$SUP/Claude-2/ant-did")" = "$ID" ] && echo "data Claude 2 tetap sama"
codesign -v /Applications/Claude.app && echo "tanda tangan sah"
echo "--- log"; grep -iE 'updater|shipit' "$LOG" | cut -c1-240 | tail -40; cat "$HOME/Library/Caches/com.anthropic.claudefordesktop.ShipIt/ShipIt_stderr.log" 2>/dev/null | tail -30 | cut -c1-240
cp "$LOG" "$OUT/main.log"; screencapture -x "$OUT/u2.png"
