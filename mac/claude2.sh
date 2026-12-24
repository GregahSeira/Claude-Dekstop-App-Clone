#!/bin/bash
# Claude 2 untuk macOS: launcher untuk membuka app Claude resmi dengan dua akun.
# "Claude 1" = akun utama, "Claude 2" = akun kedua dengan folder data sendiri.
# App resmi tidak disalin atau diubah. Kompatibel dengan bash 3.2 bawaan macOS.
#
# Pakai: bash claude2.sh install|doctor|uninstall
#   CLAUDE2_SRC=/lokasi/Claude.app   kalau Claude tidak ada di /Applications
#   CLAUDE2_SHARE_CODE=1             pakai setelan Claude Code yang sama dengan akun utama
set -euo pipefail

SRC="${CLAUDE2_SRC:-/Applications/Claude.app}"; SRC="${SRC%/}"
DATA="$HOME/Library/Application Support/Claude-2"
CODE="$HOME/.claude-2"
DIR="$HOME/Applications"

die() { echo "GAGAL: $*" >&2; exit 1; }

check_owner() {
  [ ! -e "$1" ] || [ -f "$1/Contents/Resources/launch.sh" ] || die "$1 bukan buatan skrip ini, jadi tidak disentuh"
}

# Skrip yang jalan tiap launcher diklik. Perlu dicek dulu apakah akun itu sudah terbuka, karena:
# - macOS tidak mencegah dua proses memakai folder data yang sama;
# - ikon Claude biasa memunculkan akun mana saja yang lebih dulu dibuka.
# Kalau sudah terbuka, skrip mencetak PID-nya. ps tanpa -a, supaya Claude milik pengguna Mac lain tidak ikut terhitung.
write_launch_script() { # $1 = file, $2 = folder data (kosong = akun utama), $3 = folder Claude Code
  {
    echo '#!/bin/bash'
    printf 'SRC=%q\nDATA=%q\nCODE=%q\n' "$SRC" "$2" "$3"
    cat <<'EOF'
running() {
  /bin/ps -xww -o pid=,command= | /usr/bin/awk -v bin="$SRC/Contents/MacOS/Claude " -v data="$DATA" '
    { pid = $1; sub(/^ *[0-9]+ +/, ""); cmd = $0 " " }
    index(cmd, bin) != 1 { next }
    data == "" && !index(cmd, " --user-data-dir=") { print pid }
    data != "" && index(cmd, " --user-data-dir=" data " ") { print pid }'
}
if [ "${1:-}" = running ]; then running; exit 0; fi

pid=$(running | /usr/bin/head -n 1)
if [ -n "$pid" ]; then
  echo "$pid"
  # Akun itu bisa saja sedang proses keluar. Kalau prosesnya hilang sesaat lagi, ulangi klik ini.
  for _ in 1 2 3 4; do
    /bin/sleep 0.5
    [ -n "$(running)" ] || /usr/bin/open "${0%/Contents/*}"
  done >/dev/null 2>&1 &
  exit 0
fi

# Jangan wariskan variabel dari sesi Claude lain kalau launcher dibuka lewat terminal.
for v in $(compgen -e | /usr/bin/grep -E '^(CLAUDE|ANTHROPIC|ELECTRON)'); do unset "$v"; done
set -- -n -a "$SRC"
[ -z "$CODE" ] || set -- "$@" --env "CLAUDE_CONFIG_DIR=$CODE"
[ -z "$DATA" ] || set -- "$@" --args "--user-data-dir=$DATA"
exec /usr/bin/open "$@"
EOF
  } > "$1"
}

write_icon() { # $1 = app, $2 = angka di ikon
  local tmp n
  tmp=$(mktemp -d) || return 1
  mkdir "$tmp/i.iconset"
  osascript -l JavaScript - "$tmp/1024.png" "$2" >/dev/null <<'EOF' || return 1
ObjC.import('AppKit');
function run(argv) {
  const n = 1024;
  const rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, n, n, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0);
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep));
  $.NSColor.colorWithSRGBRedGreenBlueAlpha(0.13, 0.35, 0.75, 1).set;
  $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius($.NSMakeRect(100, 100, 824, 824), 185, 185).fill;
  const attrs = $({ NSFont: $.NSFont.boldSystemFontOfSize(620), NSColor: $.NSColor.whiteColor });
  const text = $(argv[1]), size = text.sizeWithAttributes(attrs);
  text.drawAtPointWithAttributes($.NSMakePoint((n - size.width) / 2, (n - size.height) / 2), attrs);
  const png = rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $());
  if (!png.writeToFileAtomically(argv[0], true)) throw new Error('PNG gagal ditulis');
}
EOF
  for n in 16 32 128 256 512; do
    sips -z "$n" "$n" "$tmp/1024.png" --out "$tmp/i.iconset/icon_${n}x${n}.png" >/dev/null || return 1
    sips -z $((n * 2)) $((n * 2)) "$tmp/1024.png" --out "$tmp/i.iconset/icon_${n}x${n}@2x.png" >/dev/null || return 1
  done
  iconutil -c icns -o "$1/Contents/Resources/applet.icns" "$tmp/i.iconset" || return 1
  # Assets.car bawaan applet mengalahkan applet.icns, jadi dibuang.
  rm -f "$1/Contents/Resources/Assets.car"
  /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' "$1/Contents/Info.plist" 2>/dev/null || true
  rm -rf "$tmp"
}

# Kalau akunnya sudah terbuka: minta jendelanya muncul lagi (penting kalau tadi ditutup), lalu ke depan.
# 1634039412 dan 1918988400 = kode event "aevt" dan "rapp" (reopen application).
applet_source() {
  cat <<'EOF'
use framework "AppKit"
use scripting additions

set launcher to (POSIX path of (path to me)) & "Contents/Resources/launch.sh"
set runningPid to do shell script "/bin/bash " & quoted form of launcher
if runningPid is not "" then
	try -- prosesnya bisa saja baru saja tertutup
		set pid to runningPid as integer
		set descriptor to current application's NSAppleEventDescriptor
		set target to descriptor's descriptorWithProcessIdentifier:pid
		set reopenEvent to descriptor's appleEventWithEventClass:1634039412 eventID:1918988400 targetDescriptor:target returnID:(-1) transactionID:0
		reopenEvent's sendEventWithOptions:1 |timeout|:5 |error|:(missing value)
		set claude to current application's NSRunningApplication's runningApplicationWithProcessIdentifier:pid
		claude's activateWithOptions:3
	end try
end if
EOF
}

install_one() { # $1 = angka, $2 = folder data, $3 = folder Claude Code
  local app="$DIR/Claude $1.app" err
  rm -rf "$app"
  err=$(applet_source | osacompile -o "$app" 2>&1) || die "osacompile: $err"
  write_launch_script "$app/Contents/Resources/launch.sh" "$2" "$3"
  write_icon "$app" "$1" || echo "Catatan: ikon khusus gagal dibuat, pakai ikon bawaan."
  # Launcher cuma jalan sekejap, jadi tidak perlu muncul di Dock.
  /usr/libexec/PlistBuddy -c 'Add :LSUIElement bool true' "$app/Contents/Info.plist"
  codesign --force --sign - "$app" 2>/dev/null || die "codesign gagal untuk $app"
  touch "$app"
  echo "OK: $app"
}

install_launchers() {
  local code="$CODE"
  [ "${CLAUDE2_SHARE_CODE:-0}" != 1 ] || code=""
  [ -x "$SRC/Contents/MacOS/Claude" ] || die "Claude tidak ditemukan di $SRC. Pasang dari https://claude.com/download, atau isi CLAUDE2_SRC."
  check_owner "$DIR/Claude 1.app"
  check_owner "$DIR/Claude 2.app"
  mkdir -p "$DIR"
  install_one 1 "" ""
  install_one 2 "$DATA" "$code"
  open "$DIR" || true   # tampilkan hasilnya di Finder, supaya gampang ditarik ke Dock
}

doctor() {
  local n s
  echo "Versi macOS: $(sw_vers -productVersion)"
  echo "Versi Claude: $(defaults read "$SRC/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo 'tidak ketemu')"
  echo "Folder data akun kedua: $([ -d "$DATA" ] && echo ada || echo 'belum ada')"
  for n in 1 2; do
    s="$DIR/Claude $n.app/Contents/Resources/launch.sh"
    if [ -f "$s" ]; then
      echo "Claude $n: launcher ada, proses: $(/bin/bash "$s" running | grep -c . || true)"
    else
      echo "Claude $n: launcher tidak ada"
    fi
  done
}

uninstall_launchers() {
  check_owner "$DIR/Claude 1.app"
  check_owner "$DIR/Claude 2.app"
  rm -rf "$DIR/Claude 1.app" "$DIR/Claude 2.app"
  echo "OK: launcher dihapus. Data akun kedua masih ada di:"
  echo "  $DATA"
  echo "  $CODE"
}

main() {
  case "${1:-}" in
    install) install_launchers ;;
    doctor) doctor ;;
    uninstall) uninstall_launchers ;;
    *) die "pakai: bash claude2.sh install|doctor|uninstall" ;;
  esac
}

main "$@"
