#!/bin/bash
# Probe sementara: kumpulkan fakta perilaku Claude Desktop di macOS asli.
set -uo pipefail
h() { echo; echo "######## $*"; }
SUP="$HOME/Library/Application Support"
shot() { mkdir -p out; screencapture -x "out/$1.png" 2>&1 | head -2; }
mains() { ps -axww -o pid=,command= | grep '/Contents/MacOS/Claude' | grep -v -- '--type=' | grep -v grep; }

h os; sw_vers; uname -m; whoami
h "open -h"; open -h 2>&1 | head -60; echo "rc=${PIPESTATUS[0]}"
h tools; ls -la /usr/bin/osacompile /usr/bin/iconutil /usr/bin/sips /usr/bin/codesign /usr/bin/osascript

h "pasang Claude"
J=$(curl -fsS https://formulae.brew.sh/api/cask/claude.json)
U=$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["url"])')
H=$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["sha256"])')
echo "$U"; curl -fsSL -o claude.zip "$U"; echo "$H  claude.zip" | shasum -a 256 -c
ditto -xk claude.zip /Applications; defaults read /Applications/Claude.app/Contents/Info.plist CFBundleShortVersionString
codesign -dv --verbose=2 /Applications/Claude.app 2>&1 | grep -E 'Identifier|Authority|TeamId|flags'
spctl -a -vv /Applications/Claude.app 2>&1

h "buka Claude utama"; open -a /Applications/Claude.app; sleep 25; mains; shot 1-utama
ls -la "$SUP" | grep -i claude; ls -la "$HOME/Library/Logs" | grep -i claude

h "pasang launcher"; bash mac/claude2.sh install; echo "rc=$?"
A="$HOME/Applications/Claude 2.app"
find "$A" -maxdepth 4 | head -30; plutil -p "$A/Contents/Info.plist"; codesign -vv "$A" 2>&1; codesign -dv "$A" 2>&1 | grep -E 'Identifier|flags|Signature'
osadecompile "$A"

h "buka launcher"; open "$A"; sleep 25; mains; shot 2-dua-app
bash mac/claude2.sh doctor
ls -la "$SUP" | grep -i claude; ls "$SUP/Claude-2" | head -60
h "env proses kedua"
P=$(mains | grep -- '--user-data-dir=' | awk '{print $1}' | head -1); echo "pid=$P"
ps eww -o command= -p "$P" | tr ' ' '\n' | grep -E '^(CLAUDE|HOME=|PATH=|TERM|GITHUB_ACTIONS)' | head; echo "sudo:"; sudo ps eww -o command= -p "$P" | tr ' ' '\n' | grep -E '^(CLAUDE|HOME=|GITHUB_ACTIONS)' | head
h lsappinfo; lsappinfo list | grep -iE -A3 'claude' | head -40

h "klik launcher 3x"; for _ in 1 2 3; do open "$A"; sleep 5; done; mains; bash mac/claude2.sh doctor

logs() { find "$HOME/Library/Logs" "$SUP/Claude/logs" "$SUP/Claude-2/logs" -name 'main*.log' 2>/dev/null; }
h logs; logs; find "$HOME/Library/Logs" -maxdepth 2 | grep -i claude | head -40
mark() { logs | while read -r f; do echo "== $f"; grep -nE 'probe=|claudeURLHandler|second-instance|open-url|Failed to load URL|user-data|userData' "$f" | tail -12 | cut -c1-260; done; }
h "deep link, dua app hidup"; open 'claude://claude.ai/new?probe=BOTH'; sleep 6; mark; shot 3-deeplink
h "deep link lewat argv + flag"; open -n -a /Applications/Claude.app --args "--user-data-dir=$SUP/Claude-2" 'claude://claude.ai/new?probe=ARGV'; sleep 6; mark; mains
h "tutup app utama saja, deep link lagi"
M=$(mains | grep -v -- '--user-data-dir=' | awk '{print $1}'); echo "utama=$M"; kill $M; sleep 6; mains
open 'claude://claude.ai/new?probe=ONLY2'; sleep 8; mark; mains; shot 4-only2
h "login page"; logs | while read -r f; do echo "== $f"; grep -nE 'Loading|login|Navigat|load failure|did-finish' "$f" | tail -8 | cut -c1-220; done
h keychain; security find-generic-password -s 'Claude Safe Storage' 2>&1 | grep -E 'svce|acct|could not' 
h "main.log awal instance 2"; logs | while read -r f; do echo "== $f"; head -c 6000 "$f"; done
h uninstall; bash mac/claude2.sh uninstall; ls "$HOME/Applications"; ls -d "$SUP/Claude-2"
