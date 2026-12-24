#!/bin/bash
# SEMENTARA: percobaan pilihan desain launcher macOS. Dihapus setelah hasilnya dipakai.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ "${CI:-}" = true ] || exit 2
SUP="$HOME/Library/Application Support"; C=/Applications/Claude.app; BIN=$C/Contents/MacOS/Claude; D="$SUP/Claude-2"
OUT="$PWD/out"; mkdir -p "$OUT"
h() { echo; echo "######## $*"; }
procs() { ps -axww -o pid=,command= | awk -v bin="$BIN " '{ p = $1; sub(/^ *[0-9]+ +/, "") } index($0 " ", bin) == 1 { print p "\t" $0 }'; }
kedua() { procs | grep -- "--user-data-dir=$D" | cut -f1 | head -1; }
utama() { procs | grep -v -- --user-data-dir | cut -f1 | head -1; }
kosongkan() { for p in $(procs | cut -f1); do kill "$p" 2>/dev/null; done; for _ in $(seq 20); do [ -z "$(procs)" ] && return; sleep 1; done; }
lihat() { local u k f; u=$(utama); k=$(kedua); f=$("$W" front); echo "  utama=${u:--} kedua=${k:--} jumlah=$(procs | grep -c .) depan=$f$([ "$f" = "$k" ] && echo ' (KEDUA)')$([ "$f" = "$u" ] && echo ' (UTAMA)') jendela2=$([ -n "$k" ] && "$W" count "$k") jendela1=$([ -n "$u" ] && "$W" count "$u")"; }
baru() { open -n -a "$C" --args "--user-data-dir=$D"; }
shot() { screencapture -x "$OUT/$1.png"; }

h siapkan; sw_vers | tr '\n' ' '; uname -m
W="$PWD/mac-window"; swiftc -O -o "$W" tests/mac-window.swift
J=$(curl -fsS https://formulae.brew.sh/api/cask/claude.json)
curl -fsSL -o claude.zip "$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["url"])')" && ditto -xk claude.zip /Applications

h "alat bawaan atau titipan Xcode"
for t in codesign iconutil sips osacompile osascript open ps awk mktemp defaults; do p=$(command -v $t); echo "  $t $p $(otool -L "$p" | grep -q xcselect && echo TITIPAN || echo asli)"; done
otool -L /usr/libexec/PlistBuddy | grep -q xcselect && echo "  PlistBuddy TITIPAN" || echo "  PlistBuddy asli"

h "urutan: hanya Claude 2, lalu Claude biasa"
baru; sleep 12; lihat; shot a1
open -a "$C"; sleep 8; echo "open -a:"; lihat
open -n -a "$C"; sleep 10; echo "open -n -a:"; lihat; shot a2
echo "setelah dua-duanya hidup, open -a:"; open -a "$C"; sleep 4; lihat
"$W" activate "$(kedua)"; sleep 2; echo "Claude 2 didepankan:"; lihat; open -a "$C"; sleep 4; echo "open -a lagi:"; lihat

h "tiga klik cepat saat belum jalan"
kosongkan; rm -rf "$HOME/Applications/Claude 2.app"; bash mac/claude2.sh install
open "$HOME/Applications/Claude 2.app"; open "$HOME/Applications/Claude 2.app"; open "$HOME/Applications/Claude 2.app"; sleep 1; open "$HOME/Applications/Claude 2.app"; sleep 10; lihat
open -a "$C"; sleep 3; open -n -a "$C"; sleep 10; lihat

mk() { # mk NAMA LSUIElement, isi AppleScript dari stdin
  osacompile -o "$PWD/$1.app"; [ "$2" = ya ] && /usr/libexec/PlistBuddy -c 'Add :LSUIElement bool true' "$PWD/$1.app/Contents/Info.plist"; codesign --force --sign - "$PWD/$1.app" 2>/dev/null; }
K=$(kedua); U=$(utama)
AKTIF="use framework \"AppKit\"
use scripting additions
set t to current application's NSRunningApplication's runningApplicationWithProcessIdentifier:$K"
mk aktif3 tidak <<<"$AKTIF
t's activateWithOptions:3"
mk aktif3ui ya <<<"$AKTIF
t's activateWithOptions:3"
mk yield tidak <<<"$AKTIF
set me2 to current application's NSRunningApplication's currentApplication()
try
current application's NSApplication's sharedApplication()'s yieldActivationToApplication:t
end try
t's activateFromApplication:me2 options:3"
mk reopen tidak <<<"$AKTIF
set d to current application's NSAppleEventDescriptor's descriptorWithProcessIdentifier:$K
set ev to current application's NSAppleEventDescriptor's appleEventWithEventClass:$((0x61657674)) eventID:$((0x72617070)) targetDescriptor:d returnID:-1 transactionID:0
set r to ev's sendEventWithOptions:1 timeout:10 |error|:(reference)
do shell script \"echo \" & quoted form of ((r as list) as text) & \" > /tmp/reopen.txt 2>&1\"
t's activateWithOptions:3"
for a in aktif3 aktif3ui yield reopen; do
  for keadaan in belakang sembunyi tutup; do
    "$W" activate "$K" >/dev/null; sleep 1
    [ $keadaan = sembunyi ] && "$W" hide "$K" >/dev/null
    [ $keadaan = tutup ] && "$W" close "$K"
    "$W" activate "$U" >/dev/null; sleep 2
    echo "== $a / $keadaan, sebelum:"; lihat
    open "$PWD/$a.app"; sleep 4; echo "   sesudah:"; lihat
    [ $keadaan = tutup ] && shot "$a-$keadaan"
  done
done
cat /tmp/reopen.txt 2>/dev/null

h "jendela ditutup, lalu ikon Dock diklik (open -a) dan launcher asli"
"$W" activate "$K" >/dev/null; sleep 1; "$W" close "$K"; "$W" activate "$U" >/dev/null; sleep 2; lihat
open "$HOME/Applications/Claude 2.app"; sleep 4; echo "launcher:"; lihat; shot z1

h "tautan claude://"
for t in UTAMADEPAN KEDUADEPAN; do
  [ $t = UTAMADEPAN ] && "$W" activate "$U" >/dev/null || "$W" activate "$K" >/dev/null; sleep 2
  open "claude://claude.ai/new?probe=$t"; sleep 7; echo "$t:"; lihat
  grep -rlE "probe(=|%3D)$t" "$SUP/Claude" "$D" 2>/dev/null | sed "s#$SUP/##" | cut -d/ -f1 | sort | uniq -c
done
h "keluar normal lalu buka lagi"
osascript -e 'tell application id "com.anthropic.claudefordesktop" to quit' 2>&1; sleep 6; echo "quit:"; lihat
