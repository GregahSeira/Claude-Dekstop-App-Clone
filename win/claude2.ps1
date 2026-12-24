# Claude 2 untuk Windows: shortcut untuk membuka app Claude resmi dengan dua akun.
# "Claude 1" = akun utama, "Claude 2" = akun kedua dengan folder data sendiri.
# App resmi tidak disalin atau diubah. Jalan di PowerShell 5.1 bawaan Windows.
# Isi file ini sengaja ASCII saja, supaya tidak rusak di PowerShell 5.1.
#
# Pakai: powershell -NoProfile -ExecutionPolicy Bypass -File claude2.ps1 -Action Install|Doctor|Uninstall
#   -ShareCode   pakai setelan Claude Code yang sama dengan akun utama
param(
    [ValidateSet('Install', 'Doctor', 'Uninstall')]
    [string]$Action = 'Install',
    [switch]$ShareCode
)
$ErrorActionPreference = 'Stop'

# Di luar AppData, karena Windows mengalihkan AppData milik app ini ke folder lain,
# dan folder itu ikut terhapus saat Claude di-uninstall.
$HomeDir = Join-Path $env:USERPROFILE 'Claude2'
$DataDir = Join-Path $HomeDir 'claude2-data'
$CodeDir = Join-Path $env:USERPROFILE '.claude-2'
$Desktop = [Environment]::GetFolderPath('Desktop')

function Find-Claude {
    # Perintah resmi paket Claude, lalu instalan .exe lama. Lokasi keduanya tetap walau app di-update.
    foreach ($exe in '%LOCALAPPDATA%\Microsoft\WindowsApps\claude-desktop.exe', '%LOCALAPPDATA%\AnthropicClaude\claude.exe') {
        $path = [Environment]::ExpandEnvironmentVariables($exe)
        if (Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue) { return $exe }
    }
}

function Write-Icon([string]$Number) {
    # Ikon angka, supaya dua shortcut ini tidak tertukar.
    Add-Type -AssemblyName System.Drawing
    $sizes = 256, 64, 48, 32, 16
    $images = foreach ($n in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap $n, $n
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = 'AntiAlias'
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $r = [int]($n * 0.4)
        $e = $n - $r - 1
        $path = New-Object System.Drawing.Drawing2D.GraphicsPath
        $path.AddArc(0, 0, $r, $r, 180, 90)
        $path.AddArc($e, 0, $r, $r, 270, 90)
        $path.AddArc($e, $e, $r, $r, 0, 90)
        $path.AddArc(0, $e, $r, $r, 90, 90)
        $path.CloseFigure()
        $g.FillPath((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(33, 89, 191))), $path)
        $font = New-Object System.Drawing.Font 'Segoe UI', ($n * 0.68), ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
        $fmt = New-Object System.Drawing.StringFormat
        $fmt.Alignment = 'Center'
        $fmt.LineAlignment = 'Center'
        $g.DrawString($Number, $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF 0, 0, $n, $n), $fmt)
        $g.Dispose()
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        , $ms.ToArray()
    }
    $out = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter $out
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $side = [byte]($sizes[$i] % 256)
        $w.Write($side); $w.Write($side); $w.Write([uint16]0)
        $w.Write([uint16]1); $w.Write([uint16]32)
        $w.Write([uint32]$images[$i].Length); $w.Write([uint32]$offset)
        $offset += $images[$i].Length
    }
    foreach ($img in $images) { $w.Write([byte[]]$img) }
    [System.IO.File]::WriteAllBytes("$HomeDir\claude$Number.ico", $out.ToArray())
}

function Install-Shortcut([string]$Number, [string]$Command) {
    $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut("$Desktop\Claude $Number.lnk")
    $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $lnk.Arguments = '/d /s /c "' + $Command + '"'
    $lnk.WorkingDirectory = '%USERPROFILE%'
    $lnk.WindowStyle = 7
    try { Write-Icon $Number; $lnk.IconLocation = "%USERPROFILE%\Claude2\claude$Number.ico,0" } catch { Write-Output "Catatan: ikon khusus gagal dibuat, pakai ikon bawaan. $_" }
    $lnk.Save()
    Write-Output "OK: $Desktop\Claude $Number.lnk"
}

switch ($Action) {
    'Install' {
        $claude = Find-Claude
        if (-not $claude) {
            if (Get-AppxPackage -Name Claude) {
                throw 'Perintah claude-desktop.exe dimatikan. Nyalakan Claude di Settings > Apps > Advanced app settings > App execution aliases, lalu ulangi.'
            }
            throw 'App Claude tidak ditemukan. Pasang dulu dari https://claude.com/download, lalu ulangi.'
        }
        New-Item -ItemType Directory -Force -Path $HomeDir | Out-Null
        # %...% dibiarkan apa adanya: cmd yang mengisinya saat shortcut diklik.
        $start = 'start "" "' + $claude + '"'
        $set = if ($ShareCode) { '' } else { 'set "CLAUDE_CONFIG_DIR=%USERPROFILE%\.claude-2"& ' }
        # Kalau Claude 2 dibuka duluan, ikon Claude di taskbar memunculkan Claude 2. Claude 1 selalu membuka akun utama.
        Install-Shortcut 1 $start
        Install-Shortcut 2 ($set + $start + ' "--user-data-dir=%USERPROFILE%\Claude2\claude2-data"')
    }
    'Doctor' {
        $pkg = Get-AppxPackage -Name Claude
        # Proses anak punya --type=, jadi tidak dihitung.
        $main = @(Get-CimInstance Win32_Process -Filter "Name = 'Claude.exe'" | Where-Object {
            $_.CommandLine -and $_.CommandLine.Contains($DataDir) -and -not $_.CommandLine.Contains('--type=')
        })
        $claude = Find-Claude
        Write-Output "Versi Windows: $([Environment]::OSVersion.Version)"
        Write-Output "Versi Claude: $(if ($pkg) { $pkg.Version } else { 'bukan paket MSIX' })"
        Write-Output "Lokasi Claude: $(if ($claude) { $claude } else { 'tidak ketemu' })"
        Write-Output "Launcher: $(@(Get-ChildItem "$Desktop\Claude [12].lnk").Count) dari 2"
        Write-Output "Folder data: $(if (Test-Path -LiteralPath $DataDir) { 'ada' } else { 'belum ada' })"
        Write-Output "Proses Claude 2: $($main.Count)"
    }
    'Uninstall' {
        Remove-Item "$Desktop\Claude [12].lnk", "$HomeDir\claude[12].ico"
        Write-Output 'OK: launcher dihapus. Data akun kedua masih ada di:'
        Write-Output "  $DataDir"
        Write-Output "  $CodeDir"
    }
}
