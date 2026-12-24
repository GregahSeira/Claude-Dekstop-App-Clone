# SEMENTARA: nama folder user mana yang bikin data Claude 2 tidak tertulis.
if ($env:CI -ne 'true') { exit 2 }
New-Item -ItemType Directory -Force out | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Shot($n) { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $m.Save("$PWD\out\$n.png") }
if ($env:CLAUDE_VARIAN -eq 'exe') { winget install --id Anthropic.Claude --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 1 }
else { curl.exe -fsSL -o claude.msix 'https://claude.ai/api/desktop/win32/x64/msix/latest/redirect'; Add-AppxPackage -Path claude.msix }
Start-Sleep 5; Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1
$s = (New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Claude 2.lnk"); "$($s.TargetPath) $($s.Arguments)"
$asli = $env:USERPROFILE; $i = 0
foreach ($nama in 'C:\uji polos', "$asli\uji dalam rumah", "$env:TEMP\uji temp", "C:\Budi & Ani's", 'C:\Budi (kantor)', 'C:\Budi ^ok!', 'C:\Budi 100% x') {
    $i++; "`n######## $nama"
    New-Item -ItemType Directory -Force $nama | Out-Null
    $env:USERPROFILE = $nama; Start-Process $s.TargetPath -ArgumentList $s.Arguments; $env:USERPROFILE = $asli
    $f = "$nama\Claude2\claude2-data"; $t = 0; while ($t -lt 30 -and -not (Test-Path -LiteralPath "$f\Local State")) { Start-Sleep 1; $t++ }
    "Local State: $(Test-Path -LiteralPath "$f\Local State") setelah $t dtk"
    Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' } | ForEach-Object { "  $($_.ProcessId) $($_.CommandLine)" }
    "isi: $((Get-ChildItem -LiteralPath $f -Force -ErrorAction SilentlyContinue | Select-Object -First 12).Name -join ', ')"
    Get-Content -LiteralPath "$f\logs\main.log" -Tail 6 -ErrorAction SilentlyContinue | ForEach-Object { '  log ' + $_.Substring(0, [Math]::Min(200, $_.Length)) }
    Shot "nama-$i"
    Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
}
exit 0
