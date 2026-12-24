# Probe sementara: kumpulkan fakta perilaku Claude Desktop di Windows asli.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
function H($t) { "`n######## $t" }
$pf = 'Claude_pzs8sxrjxfjjc'
$pkgRoot = "$env:LOCALAPPDATA\Packages\$pf"
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class PebEnv {
  [StructLayout(LayoutKind.Sequential)] struct PBI { public IntPtr R1, Peb, R2a, R2b, Pid, R3; }
  [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr h, int c, ref PBI p, int l, out int r);
  [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr OpenProcess(int a, bool i, int pid);
  [DllImport("kernel32.dll", SetLastError = true)] static extern bool ReadProcessMemory(IntPtr h, IntPtr b, byte[] buf, IntPtr n, out IntPtr r);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetApplicationUserModelId(IntPtr h, ref int n, StringBuilder s);
  static IntPtr P(IntPtr h, long a) { var b = new byte[8]; IntPtr r; ReadProcessMemory(h, (IntPtr)a, b, (IntPtr)8, out r); return (IntPtr)BitConverter.ToInt64(b, 0); }
  public static string Get(int pid) {
    var h = OpenProcess(0x0410, false, pid); if (h == IntPtr.Zero) return "OPENFAIL " + Marshal.GetLastWin32Error();
    try { var p = new PBI(); int l; NtQueryInformationProcess(h, 0, ref p, Marshal.SizeOf(p), out l);
      long pp = P(h, p.Peb.ToInt64() + 0x20).ToInt64(); IntPtr env = P(h, pp + 0x80); long sz = P(h, pp + 0x3F0).ToInt64();
      if (sz <= 0 || sz > 1 << 20) sz = 32768; var buf = new byte[sz]; IntPtr r; ReadProcessMemory(h, env, buf, (IntPtr)sz, out r);
      return Encoding.Unicode.GetString(buf, 0, (int)r); } finally { CloseHandle(h); } }
  public static string Aumid(int pid) { var h = OpenProcess(0x1000, false, pid); if (h == IntPtr.Zero) return "OPENFAIL"; int n = 256; var s = new StringBuilder(n); int rc = GetApplicationUserModelId(h, ref n, s); CloseHandle(h); return rc == 0 ? s.ToString() : "rc=" + rc; }
}
'@
function Mains { @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' }) }
function ShowMains { foreach ($p in Mains) { "pid=$($p.ProcessId) ppid=$($p.ParentProcessId) ses=$($p.SessionId) aumid=$([PebEnv]::Aumid($p.ProcessId)) exe=$($p.ExecutablePath)"; "   cmd=$($p.CommandLine)"; "   env=" + (([PebEnv]::Get($p.ProcessId) -split "`0" | Where-Object { $_ -match '^(CLAUDE|OPENFAIL|APPDATA=|LOCALAPPDATA=)' }) -join ' ; ') } }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Shot($n) { try { New-Item -ItemType Directory -Force out | Out-Null; $b = [Windows.Forms.SystemInformation]::VirtualScreen; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($m); $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $m.Save("$PWD\out\$n.png"); "shot $n $($b.Width)x$($b.Height)" } catch { "shot gagal: $_" } }
function Dirs($pattern) { foreach ($r in @("$env:APPDATA", "$env:LOCALAPPDATA", "$pkgRoot\LocalCache\Roaming", "$pkgRoot\LocalCache\Local", "$env:LOCALAPPDATA\Claude-Data", "$env:USERPROFILE")) { if (Test-Path $r) { Get-ChildItem $r -Force -Directory -ErrorAction SilentlyContinue | Where-Object Name -match $pattern | ForEach-Object { "$($_.FullName)  [$((Get-ChildItem $_.FullName -Force -ErrorAction SilentlyContinue | Measure-Object).Count) item]" } } } }

H os; [Environment]::OSVersion.VersionString; (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').ProductName; $env:PROCESSOR_ARCHITECTURE; "PS $($PSVersionTable.PSVersion) sesi=$((Get-Process -Id $PID).SessionId)"; whoami
H 'pasang Claude'
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
curl.exe -fsSL -o claude.msix "https://claude.ai/api/desktop/win32/$arch/msix/latest/redirect"; "curl rc=$LASTEXITCODE"
if (-not (Test-Path claude.msix) -or (Get-Item claude.msix).Length -lt 1e6) { curl.exe -fsSL -o claude.msix "https://downloads.claude.ai/releases/win32/$arch/19.56994.1/Claude-2725f49e33ce3f892f8eaae5d66e86c1209260b5.msix"; "curl langsung rc=$LASTEXITCODE" }
try { Add-AppxPackage -Path claude.msix -ErrorAction Stop; 'Add-AppxPackage OK' } catch { "Add-AppxPackage GAGAL: $_" }
Get-AppxPackage -Name Claude | Format-List Name, Version, InstallLocation, PackageFamilyName, SignatureKind, Status
H alias; Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WindowsApps" -Filter 'claude*' -Force | Format-Table Name, Length, Attributes; (Get-Command claude-desktop.exe -ErrorAction SilentlyContinue).Source
$exe = Join-Path (Get-AppxPackage -Name Claude).InstallLocation 'app\Claude.exe'; "Test-Path exe: $(Test-Path $exe)"; (icacls $exe) -join "`n"

H 'buka Claude utama (lewat Start menu)'; Start-Process "shell:AppsFolder\$pf!Claude"; Start-Sleep 30; ShowMains; Shot '1-utama'; Dirs '(?i)^claude'

$tests = [ordered]@{
  'alias + APPDATA'     = @("$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe", "$env:APPDATA\Claude-2A")
  'alias + USERPROFILE' = @("$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe", "$env:USERPROFILE\Claude 2B")
  'alias + Claude-Data' = @("$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe", "$env:LOCALAPPDATA\Claude-Data\Claude-2C")
  'langsung + APPDATA'  = @($exe, "$env:APPDATA\Claude-2D")
}
foreach ($k in $tests.Keys) {
  H "instance: $k"
  $env:CLAUDE_CONFIG_DIR = "$env:USERPROFILE\.claude-probe"
  try { Start-Process -FilePath $tests[$k][0] -ArgumentList "--user-data-dir=`"$($tests[$k][1])`"" -ErrorAction Stop; 'start OK' } catch { "start GAGAL: $_" }
  $env:CLAUDE_CONFIG_DIR = $null
  Start-Sleep 18; $q = [regex]::Escape($tests[$k][1]); $hit = @(Mains | Where-Object { $_.CommandLine -match $q }); "proses cocok: $($hit.Count)"
  ShowMains; Dirs '(?i)^claude'
  $real = @($tests[$k][1], ($tests[$k][1] -replace [regex]::Escape($env:APPDATA), "$pkgRoot\LocalCache\Roaming"), ($tests[$k][1] -replace [regex]::Escape($env:LOCALAPPDATA), "$pkgRoot\LocalCache\Local")) | Select-Object -Unique
  foreach ($r in $real) { "ada=$(Test-Path $r) $r"; if (Test-Path $r) { (Get-ChildItem $r -Force | Select-Object -First 45 -ExpandProperty Name) -join ', ' } }
  if ($k -eq 'alias + APPDATA') { Shot '2-dua-app'; 'buka lagi 2x:'; 1..2 | ForEach-Object { Start-Process -FilePath $tests[$k][0] -ArgumentList "--user-data-dir=`"$($tests[$k][1])`""; Start-Sleep 5 }; "proses cocok setelah klik ulang: $(@(Mains | Where-Object { $_.CommandLine -match $q }).Count)" }
  if ($k -ne 'langsung + APPDATA') { foreach ($p in $hit) { taskkill /PID $p.ProcessId /T /F | Out-Null } ; Start-Sleep 3 }
}
H 'file log'; $logs = @(Get-ChildItem "$env:LOCALAPPDATA\Claude", "$env:LOCALAPPDATA\Claude-Data", "$pkgRoot\LocalCache", "$env:APPDATA", "$env:USERPROFILE\Claude 2B" -Recurse -Filter 'main*.log' -Force -ErrorAction SilentlyContinue | Select-Object -ExpandProperty FullName -Unique); $logs
H 'deep link, dua app hidup'; ShowMains; Start-Process 'claude://claude.ai/new?probe=BOTH'; Start-Sleep 8
foreach ($f in $logs) { "== $f"; Select-String -Path $f -Pattern 'probe=|claudeURLHandler|second-instance|open-url|Failed to load URL|userData|user-data' | Select-Object -Last 12 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(260, $_.Line.Length)) } }
Shot '3-deeplink'
H 'deep link lewat alias + flag'; Start-Process -FilePath "$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe" -ArgumentList "--user-data-dir=`"$env:APPDATA\Claude-2D`" `"claude://claude.ai/new?probe=FLAG`""; Start-Sleep 8; ShowMains
foreach ($f in $logs) { "== $f"; Select-String -Path $f -Pattern 'probe=|claudeURLHandler|second-instance|open-url|Failed to load URL' | Select-Object -Last 8 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(260, $_.Line.Length)) } }
H 'isi log'; foreach ($f in $logs) { "== $f"; (Get-Content $f -TotalCount 70 -ErrorAction SilentlyContinue | ForEach-Object { $_.Substring(0, [Math]::Min(240, $_.Length)) }) -join "`n" }
H 'skrip dari plan'
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Install
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Claude 2.lnk'; "lnk ada: $(Test-Path $lnk)"; Start-Process $lnk; Start-Sleep 20
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Doctor; ShowMains; Shot '4-skrip'
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1 -Action Uninstall; "lnk ada: $(Test-Path $lnk)"
exit 0
