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
