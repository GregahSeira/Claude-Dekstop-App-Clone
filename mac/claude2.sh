#!/bin/bash
# Launcher app Claude kedua. Kompatibel dengan bash 3.2 bawaan macOS.
set -euo pipefail

SRC="${CLAUDE2_SRC:-/Applications/Claude.app}"
DATA="${CLAUDE2_DATA:-$HOME/Library/Application Support/Claude-2}"
CODE="${CLAUDE2_CODE:-$HOME/.claude-2}"
APP="${CLAUDE2_APP:-$HOME/Applications/Claude 2.app}"
SHARE="${CLAUDE2_SHARE_CODE:-0}"
MARK="$APP/Contents/Resources/claude2-launcher"

die() { echo "GAGAL: $*" >&2; exit 1; }

check_paths() {
  local p
  for p in "$SRC" "$DATA" "$CODE" "$APP"; do
    case "$p" in
      *[\'\"\\]*) die "path berisi kutip atau backslash: $p" ;;
      /*) ;;
      *) die "path harus absolut: $p" ;;
    esac
  done
  [ "$DATA" != "$HOME/Library/Application Support/Claude" ] || die "folder data sama dengan akun utama"
  [ "$CODE" != "$HOME/.claude" ] || die "pakai CLAUDE2_SHARE_CODE=1 untuk berbagi ~/.claude"
}

remove_launcher() {
  [ -e "$APP" ] || return 0
  [ -f "$MARK" ] || die "$APP bukan buatan skrip ini, tidak dihapus"
  rm -rf "$APP"
}

install_launcher() {
  local env_part="" cmd
  [ -d "$SRC" ] || die "Claude tidak ditemukan di $SRC"
  if [ "$SHARE" != "1" ]; then
    # "open -h" keluar dengan kode error, jadi outputnya ditampung dulu.
    case "$(open -h 2>&1 || true)" in
      *--env*) ;;
      *) die "open tidak mendukung --env, pakai CLAUDE2_SHARE_CODE=1" ;;
    esac
    env_part=" --env 'CLAUDE_CONFIG_DIR=$CODE'"
  fi
  remove_launcher
  mkdir -p "$(dirname "$APP")"
  cmd="/usr/bin/open -n -a '$SRC'$env_part --args '--user-data-dir=$DATA'"
  osacompile -o "$APP" -e "do shell script \"$cmd\""
  touch "$MARK"
  codesign --force --sign - "$APP"
  echo "OK: $APP"
}

# Hanya proses utama. Proses anak ("Claude Helper") punya --type=, jadi dikecualikan.
count_main() {
  ps -axww -o command= | awk -v flag="--user-data-dir=$DATA" '
    index($0, "/Contents/MacOS/Claude ") && index($0 " ", flag " ") && !index($0, "--type=") { n++ }
    END { print n + 0 }'
}

doctor() {
  echo "Versi Claude: $(defaults read "$SRC/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo tidak-ketemu)"
  echo "Launcher: $([ -f "$MARK" ] && echo ada || echo tidak ada)"
  echo "Folder data: $([ -d "$DATA" ] && echo ada || echo belum ada)"
  echo "Folder Claude Code: $([ -d "$CODE" ] && echo ada || echo belum ada)"
  echo "Proses Claude 2: $(count_main)"
}

check_paths
case "${1:-}" in
  install) install_launcher ;;
  doctor) doctor ;;
  uninstall) remove_launcher; echo "OK: launcher dihapus. Data tetap di $DATA dan $CODE" ;;
  *) die "pakai: $0 install|doctor|uninstall" ;;
esac
