#!/bin/bash
# Claude 2 untuk macOS: buka app Claude resmi dengan akun kedua.
# App resmi tidak disalin atau diubah. Kompatibel dengan bash 3.2 bawaan macOS.
#
# Pakai: bash claude2.sh install|doctor|uninstall
#   CLAUDE2_SRC=/lokasi/Claude.app   kalau Claude tidak ada di /Applications
#   CLAUDE2_SHARE_CODE=1             pakai setelan Claude Code yang sama dengan akun utama
set -euo pipefail

SRC="${CLAUDE2_SRC:-/Applications/Claude.app}"
DATA="$HOME/Library/Application Support/Claude-2"
CODE="$HOME/.claude-2"
APP="$HOME/Applications/Claude 2.app"
RES="$APP/Contents/Resources"

die() { echo "GAGAL: $*" >&2; exit 1; }

remove_launcher() {
  [ -e "$APP" ] || return 0
  [ -f "$RES/launch.sh" ] || die "$APP bukan buatan skrip ini, jadi tidak disentuh"
  rm -rf "$APP"
}

# Skrip yang jalan tiap launcher diklik. macOS tidak mencegah dua proses memakai
# folder data yang sama, jadi harus dicek di sini. Kalau sudah jalan, cetak PID-nya.
write_launch_script() {
  local code=""
  [ "${CLAUDE2_SHARE_CODE:-0}" = 1 ] || code="$CODE"
  {
    echo '#!/bin/bash'
    printf 'SRC=%q\nDATA=%q\nCODE=%q\n' "$SRC" "$DATA" "$code"
    cat <<'EOF'
running() {
  /bin/ps -axww -o pid=,command= | /usr/bin/awk -v bin="$SRC/Contents/MacOS/Claude " -v flag="--user-data-dir=$DATA " '
    { pid = $1; sub(/^ *[0-9]+ +/, "") }
    index($0, bin) == 1 && index($0 " ", flag) { print pid }'
}
if [ "${1:-}" = running ]; then running; exit 0; fi

pid=$(running | /usr/bin/head -n 1)
if [ -n "$pid" ]; then echo "$pid"; exit 0; fi

# Jangan wariskan variabel dari sesi Claude lain kalau launcher dibuka lewat terminal.
for v in $(compgen -e | /usr/bin/grep -E '^(CLAUDE|ANTHROPIC|ELECTRON)'); do unset "$v"; done
set -- -n -a "$SRC"
[ -z "$CODE" ] || set -- "$@" --env "CLAUDE_CONFIG_DIR=$CODE"
exec /usr/bin/open "$@" --args "--user-data-dir=$DATA"
EOF
  } > "$RES/launch.sh"
}

# Ikon angka 2, supaya launcher tidak tertukar dengan Claude utama.
write_icon() {
  local tmp n
  tmp=$(mktemp -d) || return 1
  mkdir "$tmp/i.iconset"
  osascript -l JavaScript - "$tmp/1024.png" >/dev/null <<'EOF' || return 1
ObjC.import('AppKit');
function run(argv) {
  const n = 1024;
  const rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, n, n, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0);
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep));
  $.NSColor.colorWithSRGBRedGreenBlueAlpha(0.13, 0.35, 0.75, 1).set;
  $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius($.NSMakeRect(100, 100, 824, 824), 185, 185).fill;
  const attrs = $({ NSFont: $.NSFont.boldSystemFontOfSize(620), NSColor: $.NSColor.whiteColor });
  const text = $('2'), size = text.sizeWithAttributes(attrs);
  text.drawAtPointWithAttributes($.NSMakePoint((n - size.width) / 2, (n - size.height) / 2), attrs);
  const png = rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $());
  if (!png.writeToFileAtomically(argv[0], true)) throw new Error('PNG gagal ditulis');
}
EOF
  for n in 16 32 128 256 512; do
    sips -z "$n" "$n" "$tmp/1024.png" --out "$tmp/i.iconset/icon_${n}x${n}.png" >/dev/null || return 1
    sips -z $((n * 2)) $((n * 2)) "$tmp/1024.png" --out "$tmp/i.iconset/icon_${n}x${n}@2x.png" >/dev/null || return 1
  done
  iconutil -c icns -o "$RES/applet.icns" "$tmp/i.iconset" || return 1
  # Assets.car bawaan applet mengalahkan applet.icns, jadi dibuang.
  rm -f "$RES/Assets.car"
  /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' "$APP/Contents/Info.plist" 2>/dev/null || true
  rm -rf "$tmp"
}

install_launcher() {
  [ -x "$SRC/Contents/MacOS/Claude" ] || die "Claude tidak ditemukan di $SRC. Pasang dari https://claude.com/download, atau isi CLAUDE2_SRC."
  remove_launcher
  mkdir -p "$(dirname "$APP")"
  osacompile -o "$APP" <<'EOF'
use framework "AppKit"
use scripting additions

set launcher to (POSIX path of (path to me)) & "Contents/Resources/launch.sh"
set runningPid to do shell script "/bin/bash " & quoted form of launcher
if runningPid is not "" then
	set target to current application's NSRunningApplication's runningApplicationWithProcessIdentifier:(runningPid as integer)
	target's activateWithOptions:3
end if
EOF
  write_launch_script
  write_icon || echo "Catatan: ikon khusus gagal dibuat, pakai ikon bawaan."
  codesign --force --sign - "$APP" 2>/dev/null
  touch "$APP"
  echo "OK: launcher ada di $APP"
}

doctor() {
  local n=0
  [ ! -f "$RES/launch.sh" ] || n=$(/bin/bash "$RES/launch.sh" running | grep -c . || true)
  echo "Versi macOS: $(sw_vers -productVersion)"
  echo "Versi Claude: $(defaults read "$SRC/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo 'tidak ketemu')"
  echo "Launcher: $([ -f "$RES/launch.sh" ] && echo ada || echo 'tidak ada')"
  echo "Folder data: $([ -d "$DATA" ] && echo ada || echo 'belum ada')"
  echo "Proses Claude 2: $n"
}

main() {
  case "${1:-}" in
    install) install_launcher ;;
    doctor) doctor ;;
    uninstall)
      remove_launcher
      echo "OK: launcher dihapus. Data akun kedua masih ada di:"
      echo "  $DATA"
      echo "  $CODE" ;;
    *) die "pakai: bash claude2.sh install|doctor|uninstall" ;;
  esac
}

main "$@"
