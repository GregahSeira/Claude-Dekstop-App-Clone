# Claude 2 untuk Windows: buka app Claude resmi dengan akun kedua.
# App resmi tidak disalin atau diubah. Jalan di PowerShell 5.1 bawaan Windows.
# Isi file ini sengaja ASCII saja, supaya tidak rusak di PowerShell 5.1.
#
# Pakai: powershell -NoProfile -ExecutionPolicy Bypass -File claude2.ps1 -Action Install|Doctor|Uninstall
#   -ShareCode   pakai setelan Claude Code yang sama dengan akun utama
param(
    [ValidateSet('Install', 'Launch', 'Doctor', 'Uninstall')]
    [string]$Action = 'Install',
    [switch]$ShareCode
)
$ErrorActionPreference = 'Stop'

# Semua di luar AppData: Windows mengalihkan AppData milik app ini ke folder lain,
# dan folder itu ikut terhapus saat Claude di-uninstall.
$HomeDir = Join-Path $env:USERPROFILE 'Claude2'
$DataDir = Join-Path $HomeDir 'data'
$CodeDir = Join-Path $env:USERPROFILE '.claude-2'
$Installed = Join-Path $HomeDir 'claude2.ps1'
$Icon = Join-Path $HomeDir 'claude2.ico'
$ErrorLog = Join-Path $HomeDir 'error.log'
$Shortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Claude 2.lnk'
# Perintah resmi dari paket Claude. Lokasinya tetap walau app di-update.
$ClaudeExe = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\claude-desktop.exe'

function Assert-Claude {
    if (Get-Item -LiteralPath $ClaudeExe -Force -ErrorAction SilentlyContinue) { return }
    if (Get-AppxPackage -Name Claude) {
        throw 'Perintah claude-desktop.exe dimatikan. Nyalakan Claude di Settings > Apps > Advanced app settings > App execution aliases.'
    }
    throw 'App Claude versi terbaru tidak ditemukan. Pasang dari https://claude.com/download'
}

function Get-MainProcess {
    # Proses anak punya --type=, jadi dikecualikan.
    Get-CimInstance Win32_Process -Filter "Name = 'Claude.exe'" | Where-Object {
        $_.CommandLine -and
        $_.CommandLine.Contains("--user-data-dir=`"$DataDir`"") -and
        -not $_.CommandLine.Contains('--type=')
    }
}

function Write-Icon {
    # Ikon angka 2, supaya shortcut tidak tertukar dengan Claude utama.
    Add-Type -AssemblyName System.Drawing
    $sizes = 256, 64, 48, 32, 16
    $images = foreach ($n in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap $n, $n
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = 'AntiAlias'
        $g.TextRenderingHint = 'AntiAliasGridFit'
        $r = [int]($n * 0.4)
        $path = New-Object System.Drawing.Drawing2D.GraphicsPath
        $e = $n - $r - 1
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
        $g.DrawString('2', $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF 0, 0, $n, $n), $fmt)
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
    [System.IO.File]::WriteAllBytes($Icon, $out.ToArray())
}

switch ($Action) {
    'Install' {
        Assert-Claude
        New-Item -ItemType Directory -Force -Path $HomeDir | Out-Null
        if ($PSCommandPath -ne $Installed) { Copy-Item -LiteralPath $PSCommandPath -Destination $Installed -Force }
        $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
        $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Installed`" -Action Launch"
        if ($ShareCode) { $lnk.Arguments += ' -ShareCode' }
        $lnk.WorkingDirectory = $env:USERPROFILE
        $lnk.WindowStyle = 7
        $lnk.Description = 'Claude dengan akun kedua'
        try { Write-Icon; $lnk.IconLocation = "$Icon,0" } catch { Write-Output "Catatan: ikon khusus gagal dibuat, pakai ikon bawaan. $_" }
        $lnk.Save()
        Write-Output "OK: shortcut ada di $Shortcut"
    }
    'Launch' {
        try {
            Assert-Claude
            # Jangan wariskan variabel dari sesi Claude lain kalau dibuka lewat terminal.
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(CLAUDE|ANTHROPIC|ELECTRON)' } |
                ForEach-Object { Remove-Item -LiteralPath "Env:$($_.Name)" }
            if (-not $ShareCode) { $env:CLAUDE_CONFIG_DIR = $CodeDir }
            Start-Process -FilePath $ClaudeExe -ArgumentList "--user-data-dir=`"$DataDir`""
        } catch {
            # Jendela PowerShell tersembunyi, jadi error ditampilkan lewat dialog.
            "$(Get-Date -Format s) $($_.Exception.Message)" | Add-Content -LiteralPath $ErrorLog
            [void](New-Object -ComObject WScript.Shell).Popup($_.Exception.Message, 0, 'Claude 2', 16)
            exit 1
        }
    }
    'Doctor' {
        $pkg = Get-AppxPackage -Name Claude
        Write-Output "Versi Windows: $([Environment]::OSVersion.Version)"
        Write-Output "Versi Claude: $(if ($pkg) { $pkg.Version } else { 'tidak ketemu' })"
        Write-Output "Perintah claude-desktop.exe: $(if (Get-Item -LiteralPath $ClaudeExe -Force -ErrorAction SilentlyContinue) { 'ada' } else { 'tidak ada' })"
        Write-Output "Launcher: $(if (Test-Path -LiteralPath $Shortcut) { 'ada' } else { 'tidak ada' })"
        Write-Output "Folder data: $(if (Test-Path -LiteralPath $DataDir) { 'ada' } else { 'belum ada' })"
        Write-Output "Proses Claude 2: $(@(Get-MainProcess).Count)"
        if (Test-Path -LiteralPath $ErrorLog) { Write-Output 'Error terakhir:'; Get-Content -LiteralPath $ErrorLog -Tail 5 }
    }
    'Uninstall' {
        foreach ($f in $Shortcut, $Icon, $ErrorLog, $Installed) {
            if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }
        }
        Write-Output 'OK: launcher dihapus. Data akun kedua masih ada di:'
        Write-Output "  $DataDir"
        Write-Output "  $CodeDir"
    }
}
