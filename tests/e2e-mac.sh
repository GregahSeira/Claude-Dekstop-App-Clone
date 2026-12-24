#!/bin/bash
# Uji di macOS asli dengan app Claude resmi, tanpa login.
# Hanya untuk mesin CI: memasang Claude ke /Applications dan menutup prosesnya.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
[ "${CI:-}" = true ] || { echo "Hanya untuk CI."; exit 2; }

SUP="$HOME/Library/Application Support"
BIN=/Applications/Claude.app/Contents/MacOS/Claude
APP="$HOME/Applications/Claude 2.app"
APP1="$HOME/Applications/Claude 1.app"
OUT="$PWD/out"; mkdir -p "$OUT"
ok=0; bad=0

h() { echo; echo "######## $*"; }
hasil() { echo; echo "HASIL: $ok lulus, $bad gagal"; [ "$bad" = 0 ]; }
berhenti_kalau_gagal() { [ "$bad" = 0 ] || { shot gagal; hasil; exit 1; }; }   # sisa uji tidak ada artinya
check() { local name=$1; shift; if "$@"; then echo "LULUS  $name"; ok=$((ok + 1)); else echo "GAGAL  $name"; bad=$((bad + 1)); fi; }
wait_for() { local n=$1; shift; while [ "$n" -gt 0 ]; do "$@" && return 0; sleep 1; n=$((n - 1)); done; return 1; }
shot() { screencapture -x "$OUT/$1.png"; }
procs() { ps -xww -o pid=,command= | awk -v bin="$BIN " '{ p = $1; sub(/^ *[0-9]+ +/, "") } index($0 " ", bin) == 1 { print p "\t" $0 }'; }
utama() { procs | grep -v -- --user-data-dir | cut -f1; }
kedua() { procs | grep -- "--user-data-dir=$SUP/Claude-2" | cut -f1; }
n_utama() { [ "$(utama | grep -c .)" = "$1" ]; }
n_kedua() { [ "$(kedua | grep -c .)" = "$1" ]; }
kedua_baru() { [ -n "$(kedua)" ] && [ "$(kedua)" != "$1" ]; }
launcher_selesai() { ! pgrep -f 'Claude [12]\.app/Contents/MacOS/'; }   # jendela pesan error bikin launcher tetap jalan
di_depan() { [ "$("$W" front)" = "$1" ]; }
tampil() { [ "$("$W" count "$1")" -ge 1 ]; }
sembunyi() { [ "$("$W" count "$1")" = 0 ]; }
env_ada() { grep -q "^$2" <<<"$(ps eww -o command= -p "$1" | tr " " "\n")"; }
env_tidak_ada() { env_ada "$1" HOME= && ! env_ada "$@"; }   # gagal kalau prosesnya tidak ada
ada() { [ -e "$1" ]; }
tidak_ada() { [ ! -e "$1" ]; }
tutup_semua() { local p; for p in $(procs | cut -f1); do kill "$p" 2>/dev/null; done; wait_for 20 kosong; }
kosong() { [ -z "$(procs)" ]; }
buka_biasa() { open -a /Applications/Claude.app; }   # sama dengan klik ikon Claude biasa
buka_utama() { open "$APP1"; }
buka_kedua() { open "$APP"; }

h "siapkan"; sw_vers -productVersion; uname -m
W="$PWD/mac-window"; swiftc -O -o "$W" tests/mac-window.swift
if [ ! -d /Applications/Claude.app ]; then
  J=$(curl -fsS https://formulae.brew.sh/api/cask/claude.json)
  curl -fsSL -o claude.zip "$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["url"])')"
  echo "$(printf %s "$J" | python3 -c 'import json,sys;print(json.load(sys.stdin)["sha256"])')  claude.zip" | shasum -a 256 -c || exit 1
  ditto -xk claude.zip /Applications
fi
# Mac biasa tidak punya Xcode, jadi singkirkan dulu. Launcher harus tetap bisa dipasang.
for x in /Applications/Xcode*.app /Library/Developer/CommandLineTools; do sudo mv "$x" "$x.off"; done
sudo xcode-select --reset
check "tidak ada alat developer, seperti di Mac biasa" bash -c '! xcode-select -p' 2>&1

h "pasang launcher"
curl -fsSL "https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$GITHUB_SHA/mac/claude2.sh" | bash -s install
check "install lewat curl, seperti di README" ada "$APP/Contents/Resources/launch.sh"
check "install ulang berhasil" bash mac/claude2.sh install
check "tanda tangan Claude 1 valid" codesign -v "$APP1"
check "tanda tangan Claude 2 valid" codesign -v "$APP"
berhenti_kalau_gagal
check "ikon bawaan sudah dibuang" tidak_ada "$APP/Contents/Resources/Assets.car"
"$W" icon "$APP" "$OUT/ikon2.png"; "$W" icon "$APP1" "$OUT/ikon1.png"

h "buka dua app"
buka_biasa; check "app utama jalan" wait_for 40 n_utama 1; sleep 8
export CLAUDE_BOCOR=1 ELECTRON_BOCOR=1
buka_kedua; check "Claude 2 jalan" wait_for 40 n_kedua 1; sleep 10
berhenti_kalau_gagal
U=$(utama); K=$(kedua); procs
check "app utama tetap jalan" n_utama 1
check "folder data terpisah" wait_for 30 ada "$SUP/Claude-2/Local State"
check "ID instalasi beda" bash -c '! cmp -s "$1/Claude/ant-did" "$1/Claude-2/ant-did"' _ "$SUP"
check "CLAUDE_CONFIG_DIR terpasang" env_ada "$K" "CLAUDE_CONFIG_DIR=$HOME/.claude-2"
check "app utama tidak kena CLAUDE_CONFIG_DIR" env_tidak_ada "$U" CLAUDE_CONFIG_DIR
check "variabel sesi lain tidak bocor" env_tidak_ada "$K" '\(CLAUDE\|ELECTRON\)_BOCOR'
check "Claude 2 punya jendela" wait_for 20 tampil "$K"
check "Claude 2 di depan" di_depan "$K"
shot 1-dua-app; bash mac/claude2.sh doctor
ID2=$(cat "$SUP/Claude-2/ant-did")

h "pindah akun lewat launcher"
SECONDS=0; buka_utama; check "Claude 1 memunculkan akun utama" wait_for 20 di_depan "$U"; echo "  klik pertama: $SECONDS dtk"
SECONDS=0; buka_kedua; check "Claude 2 memunculkan akun kedua" wait_for 20 di_depan "$K"; echo "  klik berikutnya: $SECONDS dtk"
buka_kedua; buka_kedua; sleep 1; buka_kedua; buka_utama; buka_utama; sleep 3
check "Claude 2 tetap satu proses" n_kedua 1; check "akun utama tetap satu proses" n_utama 1; procs

for n in 1 2; do
  if [ $n = 1 ]; then p=$U; l=$APP1; q=$K; else p=$K; l=$APP; q=$U; fi
  h "Claude $n: jendela disembunyikan, lalu ditutup"
  "$W" hide "$p"; "$W" activate "$q"; sleep 2; check "jendela tersembunyi" sembunyi "$p"
  open "$l"; check "muncul lagi setelah disembunyikan" wait_for 15 tampil "$p"
  "$W" close "$p"; "$W" activate "$q"; sleep 2; check "jendela tertutup" sembunyi "$p"
  open "$l"; check "muncul lagi setelah ditutup" wait_for 15 tampil "$p"; check "ada di depan" wait_for 15 di_depan "$p"; shot "2-setelah-tutup-$n"
done

h "tautan browser"
open "claude://claude.ai/new"; check "masuk ke akun yang dibuka duluan" wait_for 15 di_depan "$U"

h "tutup total, lalu Claude 2 dibuka duluan dengan klik cepat"
tutup_semua; check "semua tertutup" kosong
sudo -u nobody bash -c 'exec -a "$1" sleep 60' _ "$BIN" 2>/dev/null &
check "pengguna Mac lain membuka Claude" wait_for 10 bash -c 'ps -axww -o user=,command= | grep -q "^nobody *$1 60"' _ "$BIN"
check "Claude 1 tidak salah menghitungnya" bash -c '[ -z "$(bash "$1/Contents/Resources/launch.sh" running)" ]' _ "$APP1"
buka_kedua; buka_kedua; buka_kedua; check "Claude 2 jalan" wait_for 30 n_kedua 1; sleep 8
check "klik cepat tetap satu proses" n_kedua 1
buka_biasa; sleep 6; echo "catatan: ikon Claude biasa membuka akun utama? $(utama | grep -c .) (0 = malah memunculkan Claude 2)"
buka_utama; check "Claude 1 tetap bisa membuka akun utama" wait_for 30 n_utama 1; sleep 6; U=$(utama); K=$(kedua); procs
check "Claude 2 masih jalan" n_kedua 1
open "claude://claude.ai/new"; check "tautan browser ikut masuk ke Claude 2, karena dibuka duluan" wait_for 15 di_depan "$K"
check "data Claude 2 tetap sama" [ "$(cat "$SUP/Claude-2/ant-did")" = "${ID2:-kosong}" ]
buka_utama; check "pindah ke Claude 1" wait_for 15 di_depan "$U"
buka_kedua; check "pindah ke Claude 2" wait_for 15 di_depan "$K"; shot 3-restart

h "keluar dari Claude 2, lalu langsung diklik lagi"
for jeda in 0 0.3 0.6 1 1.5; do
  kill "$K"; sleep $jeda; buka_kedua; check "terbuka lagi, diklik $jeda dtk setelah keluar" wait_for 15 kedua_baru "$K"
  sleep 5; K=$(kedua); check "satu proses" n_kedua 1
done
check "akun utama tidak ikut tertutup" n_utama 1
check "tidak ada launcher yang tersangkut" launcher_selesai

h "halaman login"
buka_kedua; sleep 2; "$W" click "$K" 0.5 0.887; sleep 6; shot 4-login

h "berbagi setelan Claude Code"
tutup_semua; CLAUDE2_SHARE_CODE=1 bash mac/claude2.sh install; buka_kedua; wait_for 30 n_kedua 1; sleep 3
check "CLAUDE_CONFIG_DIR tidak dipasang" env_tidak_ada "$(kedua)" CLAUDE_CONFIG_DIR

h "copot"
check "uninstall berhasil" bash mac/claude2.sh uninstall
check "launcher hilang" bash -c '[ ! -e "$1" ] && [ ! -e "$2" ]' _ "$APP" "$APP1"
check "data akun kedua tidak dihapus" ada "$SUP/Claude-2/Local State"
mkdir -p "$APP1"; check "menolak menimpa app orang lain" bash -c '! bash mac/claude2.sh install 2>/dev/null'; check "app orang lain masih ada" ada "$APP1"; rmdir "$APP1"
tutup_semua

h "catatan log"; grep -hE 'OneProcess|second-instance|another instance|already running' "$HOME/Library/Logs/Claude/main.log" | cut -c1-200 | sort -k3 | uniq -c -f2 | head -20
cp "$HOME/Library/Logs/Claude/main.log" "$OUT/main.log"
hasil
