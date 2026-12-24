#!/bin/bash
# Uji di macOS asli dengan app Claude resmi, tanpa login.
# Hanya untuk mesin CI: memasang Claude ke /Applications dan menutup prosesnya.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ "${CI:-}" = true ] || { echo "Hanya untuk CI."; exit 2; }

SUP="$HOME/Library/Application Support"
BIN=/Applications/Claude.app/Contents/MacOS/Claude
APP="$HOME/Applications/Claude 2.app"
OUT="$PWD/out"; mkdir -p "$OUT"
ok=0; bad=0

h() { echo; echo "######## $*"; }
check() { local name=$1; shift; if "$@"; then echo "LULUS  $name"; ok=$((ok + 1)); else echo "GAGAL  $name"; bad=$((bad + 1)); fi; }
wait_for() { local n=$1; shift; while [ "$n" -gt 0 ]; do "$@" && return 0; sleep 1; n=$((n - 1)); done; return 1; }
shot() { screencapture -x "$OUT/$1.png"; }
procs() { ps -axww -o pid=,command= | awk -v bin="$BIN " '{ p = $1; sub(/^ *[0-9]+ +/, "") } index($0 " ", bin) == 1 { print p "\t" $0 }'; }
utama() { procs | grep -v -- --user-data-dir | cut -f1; }
kedua() { procs | grep -- "--user-data-dir=$SUP/Claude-2" | cut -f1; }
n_utama() { [ "$(utama | grep -c .)" = "$1" ]; }
n_kedua() { [ "$(kedua | grep -c .)" = "$1" ]; }
di_depan() { [ "$("$W" front)" = "$1" ]; }
tampil() { [ "$("$W" count "$1")" -ge 1 ]; }
sembunyi() { [ "$("$W" count "$1")" = 0 ]; }
env_ada() { grep -q "^$2" <<<"$(ps eww -o command= -p "$1" | tr " " "\n")"; }
env_tidak_ada() { ! env_ada "$@"; }
ada() { [ -e "$1" ]; }
tidak_ada() { [ ! -e "$1" ]; }
tutup_semua() { local p; for p in $(procs | cut -f1); do kill "$p" 2>/dev/null; done; wait_for 20 kosong; }
kosong() { [ -z "$(procs)" ]; }
buka_utama() { open -a /Applications/Claude.app; }
buka_kedua() { open "$APP"; }

h "siapkan"; sw_vers -productVersion; uname -m
W="$PWD/mac-window"; swiftc -O -o "$W" tests/mac-window.swift
if [ ! -d /Applications/Claude.app ]; then
  J=$(curl -fsS https://formulae.brew.sh/api/cask/claude.json)
  curl -fsSL -o claude.zip "$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["url"])')"
  echo "$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["sha256"])')  claude.zip" | shasum -a 256 -c || exit 1
  ditto -xk claude.zip /Applications
fi

h "pasang launcher"
check "install berhasil" bash mac/claude2.sh install
check "install ulang berhasil" bash mac/claude2.sh install
check "tanda tangan valid" codesign -v "$APP"
check "ikon bawaan sudah dibuang" tidak_ada "$APP/Contents/Resources/Assets.car"
"$W" icon "$APP" "$OUT/ikon.png"; cat "$APP/Contents/Resources/launch.sh"

h "buka dua app"
buka_utama; check "app utama jalan" wait_for 40 n_utama 1; sleep 8
export CLAUDE_BOCOR=1 ELECTRON_BOCOR=1
buka_kedua; check "Claude 2 jalan" wait_for 40 n_kedua 1; sleep 10
U=$(utama); K=$(kedua); procs
check "app utama tetap jalan" n_utama 1
check "folder data terpisah" ada "$SUP/Claude-2/Local State"
check "ID instalasi beda" bash -c '! cmp -s "$1/Claude/ant-did" "$1/Claude-2/ant-did"' _ "$SUP"
check "CLAUDE_CONFIG_DIR terpasang" env_ada "$K" "CLAUDE_CONFIG_DIR=$HOME/.claude-2"
check "variabel sesi lain tidak bocor" env_tidak_ada "$K" '\(CLAUDE\|ELECTRON\)_BOCOR'
check "Claude 2 punya jendela" wait_for 20 tampil "$K"
check "Claude 2 di depan" di_depan "$K"
shot 1-dua-app; bash mac/claude2.sh doctor
ID2=$(cat "$SUP/Claude-2/ant-did")

h "klik launcher berulang"
"$W" activate "$U"; sleep 2; echo "depan=$("$W" front) utama=$U kedua=$K"
buka_kedua; sleep 5; echo "depan=$("$W" front)"
check "klik ulang memunculkan Claude 2" di_depan "$K"
buka_kedua; buka_kedua; sleep 1; buka_kedua; sleep 5
check "tetap satu proses" n_kedua 1; procs

h "jendela disembunyikan"
"$W" hide "$K"; sleep 2; echo "jendela=$("$W" count "$K")"
buka_kedua; check "muncul lagi setelah disembunyikan" wait_for 8 tampil "$K"
h "jendela ditutup"
"$W" close "$K"; sleep 3; echo "jendela=$("$W" count "$K")"
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $K) to click (first button of window 1 whose subrole is \"AXCloseButton\")" 2>&1; sleep 3; echo "jendela=$("$W" count "$K")"
check "jendela berhasil ditutup uji" sembunyi "$K"
buka_kedua; check "muncul lagi setelah ditutup" wait_for 8 tampil "$K"; echo "depan=$("$W" front) jendela=$("$W" count "$K")"; shot 2-setelah-tutup

h "tautan claude://"
for t in A B; do
  open "claude://claude.ai/new?probe=TAUTAN$t"; sleep 8
  echo "TAUTAN$t masuk ke:"; grep -rlE "probe(=|%3D)TAUTAN$t" "$SUP/Claude" "$SUP/Claude-2" 2>/dev/null | sed "s#$SUP/##" | cut -d/ -f1 | sort | uniq -c
  echo "depan=$("$W" front)"; [ "$t" = A ] && { "$W" activate "$U"; sleep 2; }
done

h "tutup total, buka lagi (Claude 2 dulu)"
tutup_semua; check "semua tertutup" kosong
buka_kedua; check "Claude 2 jalan sendiri" wait_for 30 n_kedua 1; sleep 8
buka_utama; sleep 12; procs
check "Claude 2 masih jalan" n_kedua 1
check "app utama jalan juga" n_utama 1
check "data Claude 2 tetap sama" [ "$(cat "$SUP/Claude-2/ant-did")" = "$ID2" ]
h "tutup total, buka lagi (utama dulu)"
tutup_semua; buka_utama; wait_for 30 n_utama 1; sleep 8; buka_kedua; sleep 12; procs
check "dua app jalan setelah restart" bash -c '[ "$1" = 1 ] && [ "$2" = 1 ]' _ "$(utama | grep -c .)" "$(kedua | grep -c .)"
shot 3-restart

h "halaman login"
"$W" click 512 563; sleep 6; shot 4-login

h "berbagi setelan Claude Code"
tutup_semua; CLAUDE2_SHARE_CODE=1 bash mac/claude2.sh install; buka_kedua; wait_for 30 n_kedua 1; sleep 3
check "CLAUDE_CONFIG_DIR tidak dipasang" env_tidak_ada "$(kedua)" CLAUDE_CONFIG_DIR

h "copot"
check "uninstall berhasil" bash mac/claude2.sh uninstall
check "launcher hilang" tidak_ada "$APP"
check "data akun kedua tidak dihapus" ada "$SUP/Claude-2/Local State"
mkdir -p "$APP"; check "tidak menghapus app orang lain" bash -c '! bash mac/claude2.sh uninstall 2>/dev/null'; check "app orang lain masih ada" ada "$APP"; rmdir "$APP"
tutup_semua

h "catatan log"; grep -hE 'OneProcess|second-instance|another instance|already running' "$HOME/Library/Logs/Claude/main.log" | cut -c1-200 | sort -k3 | uniq -c -f2 | head -20
cp "$HOME/Library/Logs/Claude/main.log" "$OUT/main.log"
echo; echo "HASIL: $ok lulus, $bad gagal"
[ "$bad" = 0 ]
