# Plan: app desktop Claude kedua untuk akun lain

Tujuan = dua app Claude jalan bareng di satu komputer, masing-masing login ke akun berbeda.

Cara = pasang launcher "Claude 2" yang membuka app Claude resmi dengan folder data terpisah (`--user-data-dir`). App resmi tidak disalin, tidak diubah, tidak ditandatangani ulang.

Label: [TERUJI] = dites di app resmi versi Linux 19.56994.1. [RESMI] = tertulis di dokumentasi Anthropic. [KOMUNITAS] = laporan pihak ketiga, belum dites sendiri. [ASUMSI] = wajib dibuktikan saat eksekusi.

## 1. Aturan untuk model eksekutor

- Jalan di komputer Gregah langsung. Sesi cloud tidak bisa mengerjakan plan ini.
- Pakai Claude Code CLI di Terminal/PowerShell biasa, bukan tab Code di app Claude. Alasannya: Langkah 4 bisa menutup app, dan di Windows tulisan ke AppData dari dalam app bisa dialihkan ke folder lain.
- Kerjakan berurutan. Jangan lanjut kalau syarat lulus sebuah langkah gagal.
- Salin skrip persis. Jangan menulis ulang atau menambah fitur.
- Yang mengetik email, kode login, dan password hanya Gregah. Jangan minta kode itu lewat chat.
- Jangan sentuh folder data akun utama:
  - macOS: `~/Library/Application Support/Claude` dan `~/.claude`
  - Windows: `%APPDATA%\Claude` dan `%USERPROFILE%\.claude`
- Jangan menghapus folder data akun kedua tanpa izin Gregah.
- Kerja di branch `claude/jolly-meitner-a8geia`. Jangan buat pull request kecuali diminta.

## 2. Keputusan desain

| Pilihan | Status | Alasan |
|---|---|---|
| Launcher + `--user-data-dir` | Dipakai | Isolasi login [TERUJI]. Ikut update app resmi. |
| Salin `Claude.app`, ganti bundle ID | Ditolak | Perlu tanda tangan ulang dan diulang tiap update [KOMUNITAS]. |
| Bikin app Electron sendiri | Ditolak | Hanya jadi pembungkus web. Cowork dan tab Code hilang. |
| Tool pihak ketiga | Ditolak | Menaruh sesi login di kode orang lain. Skrip sendiri cukup pendek. |
| Folder Claude Code terpisah (`CLAUDE_CONFIG_DIR`) | Dipakai | Login, setelan, dan riwayat per akun terpisah [RESMI untuk CLI, ASUMSI untuk tab Code]. |

Konsekuensi folder Claude Code terpisah: skill, plugin, dan `CLAUDE.md` akun utama tidak muncul di akun kedua. Kalau Gregah mau berbagi, pasang dengan opsi share (Langkah 2).

## 3. Langkah eksekusi

### Langkah 0: cek apakah plan ini perlu

Tanya Gregah: "Akun kedua pakai email yang sama dengan akun pertama?"

- Email sama (akun pribadi + akun organisasi): **berhenti**. App sudah punya fitur ganti akun: klik inisial di kiri bawah, pilih akun [RESMI]. Lanjut hanya kalau Gregah tetap mau dua jendela sekaligus.
- Email beda: lanjut.

### Langkah 1: cek komputer

macOS:

```bash
sw_vers -productVersion
defaults read /Applications/Claude.app/Contents/Info.plist CFBundleShortVersionString
open -h 2>&1 | grep -- --env
```

Windows (PowerShell):

```powershell
Get-AppxPackage -Name Claude | Select-Object Version, InstallLocation
```

Lulus kalau versi Claude tampil. Di macOS, baris `--env` juga harus tampil.

- Claude tidak ada di `/Applications`: cari lokasinya, isi lewat `CLAUDE2_SRC` di Langkah 2.
- `--env` tidak ada: pakai opsi share di Langkah 2.
- `Get-AppxPackage` kosong: minta Gregah pasang ulang dari https://claude.com/download, lalu ulangi.

### Langkah 2: buat skrip dan pasang

macOS: simpan Lampiran A ke `mac/claude2.sh`, lalu:

```bash
bash mac/claude2.sh install
```

Opsi berbagi setelan Claude Code dengan akun utama:

```bash
CLAUDE2_SHARE_CODE=1 bash mac/claude2.sh install
```

Windows: simpan Lampiran B ke `win/claude2.ps1`, lalu:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Install
```

Opsi berbagi: tambahkan `-ShareCode`.

Lulus kalau keluar `OK` dan launcher ada:
- macOS: `~/Applications/Claude 2.app`
- Windows: shortcut `Claude 2` di Desktop

### Langkah 3: buka pertama kali

- Gregah klik dua kali launcher dari Finder/Desktop. Jangan dibuka dari terminal eksekutor, karena variabel sesi bisa ikut terbawa.
- Biarkan Claude utama tetap terbuka.

Lulus kalau jendela kedua menampilkan halaman login kosong dan Claude utama tetap login. Lalu jalankan `doctor`:

```bash
bash mac/claude2.sh doctor
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Doctor
```

Hasil yang benar: `Proses Claude 2: 1` dan `Folder data: ada`.

Kalau jendela kedua langsung masuk ke akun utama: **berhenti**, jangan login. Isolasi gagal, lihat Bagian 5.

### Langkah 4: login akun kedua

Pakai email, jangan tombol Google. Tautan balik `claude://` tanpa flag masuk ke app utama [TERUJI], jadi login lewat browser bisa nyasar.

1. Di jendela Claude 2, ketik email akun kedua, pilih lanjut dengan email.
2. Buka email di **HP**, klik tautannya. Halaman itu menampilkan kode verifikasi [RESMI: tautan yang dibuka di perangkat lain menghasilkan kode].
3. Ketik kode di jendela Claude 2.

Akun yang biasanya login pakai Google tetap bisa pakai cara ini dengan alamat email yang sama.

Kalau organisasi mewajibkan SSO:
- macOS: tutup Claude utama (Cmd+Q), sisakan Claude 2, login, lalu buka lagi Claude utama [KOMUNITAS].
- Windows: menutup app utama tidak cukup, karena Windows membukanya lagi [KOMUNITAS]. Berhenti dan laporkan ke Gregah.

### Langkah 5: uji terima

Gregah klik, eksekutor mencatat hasil.

| No | Uji | Lulus kalau |
|---|---|---|
| 1 | Lihat inisial kiri bawah di dua jendela | Akunnya beda |
| 2 | Tutup total dua app, buka lagi | Dua-duanya masih login ke akun masing-masing |
| 3 | Klik launcher 3 kali, jalankan `doctor` | `Proses Claude 2: 1` |
| 4 | Tab Code di Claude 2, ketik `/status` | Email akun kedua |
| 5 | Tab Code di Claude utama, ketik `/status` | Email akun utama |
| 6 | Kirim satu chat di Claude 2 | Chat tidak muncul di Claude utama |
| 7 | Cowork di Claude 2, Cowork utama ditutup | Terbuka. Gagal = catat, tidak membatalkan plan |

Uji 1 sampai 3 dan 6 wajib lulus. Uji 4 atau 5 gagal: jangan pakai tab Code di Claude 2, pakai CLI dengan `CLAUDE_CONFIG_DIR` terpisah, lalu laporkan.

### Langkah 6: simpan hasil

- Tulis `README.md` maksimal 30 baris: cara pasang, cara copot, hasil 7 uji, versi OS dan versi Claude.
- Commit skrip + README, push ke branch di atas.
- Jangan commit isi folder data, log, atau email Gregah.

## 4. Batasan yang harus Gregah tahu

- Cara ini tidak didukung resmi. Update Claude bisa mematahkannya. Setelah update besar, ulangi uji 1.
- Ikon di Dock/taskbar sama untuk dua jendela [KOMUNITAS]. Cek inisial akun sebelum kirim pesan.
- Tautan `claude://`, termasuk login konektor, bisa terbuka di app utama. Tutup app utama dulu saat menyambungkan konektor di macOS.
- Konektor lokal (MCP) dan setelan mulai dari nol di Claude 2.
- Cowork: Windows hanya bisa satu akun pada satu waktu [KOMUNITAS]. Tiap akun butuh sekitar 1-2 GB disk [KOMUNITAS].
- Dua folder ini memisahkan login, bukan pagar keamanan. Semua masih satu user komputer.
- Tutup dua app sebelum update Claude.

## 5. Kalau gagal

| Gejala | Tindakan |
|---|---|
| Jendela kedua masuk akun utama | Jalankan `doctor`. Proses 0 = flag tidak terbaca. Kirim hasilnya ke Gregah, jangan ubah app resmi. |
| Uji 3 lebih dari 1 proses | Tutup semua Claude 2, buka sekali. Kalau berulang, laporkan. |
| Minta login terus (macOS) | Pilih Always Allow saat muncul dialog Keychain "Claude Safe Storage". |
| `Access is denied` (Windows) | [KOMUNITAS] terjadi di sebagian PC. Jangan ubah izin `WindowsApps`. Laporkan. |
| `VHDX file not found` (Windows) | Folder data harus di `%APPDATA%`. Skrip sudah begitu, cek apakah `CLAUDE2_DATA` diubah. |
| Semua gagal | Cadangan tanpa pasang apa pun: profil Chrome kedua, buka claude.ai. Tanpa Cowork dan tab Code. |

## 6. Batal / copot

```bash
bash mac/claude2.sh uninstall
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Uninstall
```

Launcher hilang, data akun kedua tetap ada. Menghapus datanya adalah keputusan Gregah.

## Lampiran A: `mac/claude2.sh`

<!-- file: mac/claude2.sh -->
```bash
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
```

## Lampiran B: `win/claude2.ps1`

Simpan sebagai ASCII/UTF-8. Isi skrip sengaja tanpa karakter khusus supaya aman di PowerShell 5.1.

<!-- file: win/claude2.ps1 -->
```powershell
# Launcher app Claude kedua untuk Windows (paket MSIX). Kompatibel PowerShell 5.1.
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Install', 'Launch', 'Doctor', 'Uninstall')]
    [string]$Action,
    [switch]$ShareCode
)
$ErrorActionPreference = 'Stop'

$DataDir = if ($env:CLAUDE2_DATA) { $env:CLAUDE2_DATA } else { Join-Path $env:APPDATA 'Claude-2' }
$CodeDir = Join-Path $env:USERPROFILE '.claude-2'
# Di luar AppData, supaya tidak dialihkan oleh virtualisasi MSIX.
$HomeDir = Join-Path $env:USERPROFILE 'Claude2'
$Installed = Join-Path $HomeDir 'claude2.ps1'
$Shortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Claude 2.lnk'

if ($DataDir.TrimEnd('\') -eq (Join-Path $env:APPDATA 'Claude')) {
    throw 'Folder data sama dengan akun utama.'
}

function Get-ClaudeExe {
    # Dicari ulang tiap launch, karena nama folder berubah setiap update.
    $pkg = Get-AppxPackage -Name Claude | Sort-Object { [version]$_.Version } -Descending | Select-Object -First 1
    if (-not $pkg) { throw 'Paket Claude tidak ditemukan. Pasang dari https://claude.com/download' }
    $exe = Join-Path $pkg.InstallLocation 'app\Claude.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw "Claude.exe tidak ditemukan: $exe" }
    return $exe
}

function Get-MainProcess {
    # Proses anak Chromium punya --type=, jadi dikecualikan.
    @(Get-CimInstance Win32_Process -Filter "Name = 'Claude.exe'" | Where-Object {
        $_.CommandLine -and
        $_.CommandLine.Contains("--user-data-dir=`"$DataDir`"") -and
        -not $_.CommandLine.Contains('--type=')
    })
}

switch ($Action) {
    'Install' {
        [void](Get-ClaudeExe)
        New-Item -ItemType Directory -Force -Path $HomeDir | Out-Null
        if ($PSCommandPath -ne $Installed) { Copy-Item -LiteralPath $PSCommandPath -Destination $Installed -Force }
        $arg = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Installed`" -Action Launch"
        if ($ShareCode) { $arg += ' -ShareCode' }
        $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
        $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $lnk.Arguments = $arg
        $lnk.WorkingDirectory = $env:USERPROFILE
        $lnk.Save()
        Write-Output "OK: $Shortcut"
    }
    'Launch' {
        try {
            if (-not $ShareCode) { $env:CLAUDE_CONFIG_DIR = $CodeDir }
            Start-Process -FilePath (Get-ClaudeExe) -ArgumentList "--user-data-dir=`"$DataDir`""
        } catch {
            # Jendela tersembunyi, jadi error dicatat ke file.
            "$(Get-Date -Format s) $($_.Exception.Message)" | Add-Content -LiteralPath (Join-Path $HomeDir 'error.log')
            throw
        }
    }
    'Doctor' {
        Write-Output "Claude.exe: $(Get-ClaudeExe)"
        Write-Output "Launcher: $(if (Test-Path -LiteralPath $Shortcut) { 'ada' } else { 'tidak ada' })"
        Write-Output "Folder data: $(if (Test-Path -LiteralPath $DataDir) { 'ada' } else { 'belum ada' })"
        Write-Output "Proses Claude 2: $(@(Get-MainProcess).Count)"
        $log = Join-Path $HomeDir 'error.log'
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 5 }
    }
    'Uninstall' {
        foreach ($f in @($Shortcut, $Installed, (Join-Path $HomeDir 'error.log'))) {
            if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }
        }
        Write-Output "OK: launcher dihapus. Data tetap di $DataDir dan $CodeDir"
    }
}
```

## Lampiran C: hasil audit plan

Sudah dibuktikan di container Linux dengan app resmi 19.56994.1 (fingerprint kunci dan SHA256 paket cocok):

- Dua instance hidup bersamaan dengan folder data, cookie, dan log sendiri-sendiri.
- Folder data dengan spasi di namanya terbaca benar.
- Membuka ulang dengan folder yang sama tidak menambah proses. Jendela lama yang muncul.
- Tautan `claude://` tanpa flag masuk ke app utama. Dengan flag, masuk ke app kedua.
- Skrip macOS: lolos ShellCheck dan uji install, pasang ulang, doctor, copot, serta penolakan folder akun utama. Perintah khusus macOS disimulasikan.
- Skrip Windows: lolos parser PowerShell dan uji Install, Launch, Doctor, Uninstall. Perintah khusus Windows disimulasikan.

Bug yang ketemu saat audit dan sudah diperbaiki: pemasangan macOS selalu gagal karena kode keluar `open -h`, proses "Claude Helper" ikut terhitung, dan hitungan proses tunggal kosong di PowerShell 5.1.

Belum terbukti, jadi diperiksa saat eksekusi:

- Perilaku di macOS dan Windows asli (Langkah 3, uji 1 sampai 3).
- Login sungguhan, karena halaman login tidak termuat di container (Langkah 4, uji 2).
- Akun yang dipakai tab Code (uji 4 dan 5).
- Cowork di akun kedua (uji 7).

Sumber:

- Login dan ganti akun: https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account
- `CLAUDE_CONFIG_DIR`: https://code.claude.com/docs/en/env-vars
- Penyimpanan login Claude Code: https://code.claude.com/docs/en/authentication
- App Linux: https://code.claude.com/docs/en/desktop-linux
- Launcher macOS (komunitas): https://raw.org/software/administration/running-multiple-claude-desktop-accounts-on-macos/
- Windows (komunitas): https://claudeprofiles.com/blog/multiple-claude-desktop-accounts/
- Windows, Cowork, dan login (komunitas): https://github.com/JayceeB1/claude-windows-multiprofile dan https://github.com/MarcoDeliaBot/dual-claude
