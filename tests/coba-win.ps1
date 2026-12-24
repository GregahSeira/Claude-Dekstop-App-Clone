# Percobaan sementara: identitas taskbar dan penerus tautan claude://. Hanya untuk CI.
$ErrorActionPreference = 'Continue'; $Lama = $env:CLAUDE_VARIAN -eq 'exe'; $ProgressPreference = 'SilentlyContinue'
if ($env:CI -ne 'true') { exit 2 }
Set-Location (Join-Path $PSScriptRoot '..'); New-Item -ItemType Directory -Force out | Out-Null
$Data = "$env:USERPROFILE\Claude2\claude2-data"; $Rumah = "$env:USERPROFILE\Claude2"; $Alias = "$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe"
$Desktop = [Environment]::GetFolderPath('Desktop')
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
[StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PKey { public Guid f; public uint p; public PKey(uint n) { f = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); p = n; } }
[StructLayout(LayoutKind.Explicit, Size = 24)] public struct PVar { [FieldOffset(0)] public ushort vt; [FieldOffset(8)] public IntPtr s; }
[ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IPropertyStore { void GetCount(out uint c); void GetAt(uint i, out PKey k); void GetValue(ref PKey k, out PVar v); void SetValue(ref PKey k, ref PVar v); void Commit(); }
public static class X {
  [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IPropertyStore ps);
  [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SHGetPropertyStoreFromParsingName(string path, IntPtr bc, int flags, ref Guid iid, out IPropertyStore ps);
  static Guid Iid = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99");
  static void Set(IPropertyStore ps, uint pid, string text) { var k = new PKey(pid); var v = new PVar { vt = 31, s = Marshal.StringToCoTaskMemUni(text) }; ps.SetValue(ref k, ref v); Marshal.FreeCoTaskMem(v.s); }
  static string Get(IPropertyStore ps, uint pid) { var k = new PKey(pid); PVar v; ps.GetValue(ref k, out v); return v.vt == 31 ? Marshal.PtrToStringUni(v.s) : "(vt " + v.vt + ")"; }
  public static string Win(IntPtr h, string id, string cmd, string name, string icon) {
    IPropertyStore ps; int r = SHGetPropertyStoreForWindow(h, ref Iid, out ps); if (r != 0) return "HRESULT " + r.ToString("x");
    if (cmd != null) Set(ps, 2, cmd); if (icon != null) Set(ps, 3, icon); if (name != null) Set(ps, 4, name); if (id != null) { Set(ps, 5, id); ps.Commit(); }
    var o = "id=" + Get(ps, 5) + " cmd=" + Get(ps, 2) + " nama=" + Get(ps, 4) + " ikon=" + Get(ps, 3); Marshal.ReleaseComObject(ps); return o; }
  public static string Lnk(string path, string id) { IPropertyStore ps; int r = SHGetPropertyStoreFromParsingName(path, IntPtr.Zero, 2, ref Iid, out ps); if (r != 0) return "HRESULT " + r.ToString("x"); Set(ps, 5, id); ps.Commit(); var o = Get(ps, 5); Marshal.ReleaseComObject(ps); return o; }
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string s);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] static extern void mouse_event(int f, int x, int y, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, int m, IntPtr w, IntPtr l);
  delegate bool Cb(IntPtr h, IntPtr l); [DllImport("user32.dll")] static extern bool EnumWindows(Cb c, IntPtr l);
  public static string Text(IntPtr h) { var s = new StringBuilder(200); GetWindowText(h, s, 200); return s.ToString(); }
  public static string Class(IntPtr h) { var s = new StringBuilder(200); GetClassName(h, s, 200); return s.ToString(); }
  public static int Pid(IntPtr h) { int p; GetWindowThreadProcessId(h, out p); return p; }
  public static int Front() { return Pid(GetForegroundWindow()); }
  public static IntPtr[] Wins(int pid, bool all) { var o = new List<IntPtr>(); EnumWindows((h, l) => { if ((pid == 0 || Pid(h) == pid) && (all || IsWindowVisible(h))) o.Add(h); return true; }, IntPtr.Zero); return o.ToArray(); }
  public static bool Vis(IntPtr h) { return IsWindowVisible(h); }
  public static void Click(int x, int y) { SetCursorPos(x, y); System.Threading.Thread.Sleep(80); mouse_event(2, 0, 0, 0, IntPtr.Zero); mouse_event(4, 0, 0, 0, IntPtr.Zero); }
  public static void Close(IntPtr h) { PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SI { public int cb; public string r, desk, title; public int x, y, xs, ys, xc, yc, fill, flags; public short show, r2; public IntPtr r3, i, o, e; }
  [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p, t; public int pid, tid; }
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr a, IntPtr b, bool inh, int fl, IntPtr env, string dir, ref SI si, out PI pi);
  public static string StartWithId(string cmd, string id) { var si = new SI(); si.cb = Marshal.SizeOf(typeof(SI)); si.title = id; si.flags = 0x1000; PI pi; bool ok = CreateProcess(null, new StringBuilder(cmd), IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero, null, ref si, out pi); return ok + " err=" + Marshal.GetLastWin32Error() + " pid=" + pi.pid; }
  [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] static extern int AssocQueryString(int f, int s, string a, string e, StringBuilder o, ref int n);
  public static string Assoc(string a, int what) { int n = 1000; var o = new StringBuilder(n); int r = AssocQueryString(0x1000, what, a, null, o, ref n); return r == 0 ? o.ToString() : "HRESULT " + r.ToString("x"); }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct OAI { public string file, cls; public int flags; }
  [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SHOpenWithDialog(IntPtr h, ref OAI i);
  public static string OpenWith(string a, int flags) { var i = new OAI { file = a, flags = flags }; return SHOpenWithDialog(IntPtr.Zero, ref i).ToString("x"); }
}
'@
function T($t) { "`n######## $t  ($((Get-Date).ToString('HH:mm:ss')))" }
function Shot($n) { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $m.Save("$PWD\out\$n.png") }
function Procs { @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' }) }
function Utama { @(Procs | Where-Object { $_.CommandLine -notmatch '--user-data-dir' } | ForEach-Object { [int]$_.ProcessId }) }
function Kedua { @(Procs | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Data) } | ForEach-Object { [int]$_.ProcessId }) }
function Tunggu([scriptblock]$b, $n) { for ($i = 0; $i -lt $n * 2; $i++) { if (& $b) { return }; Start-Sleep -Milliseconds 500 }; "  !! habis waktu: $b" }
$AE = [Windows.Automation.AutomationElement]; $Semua = [Windows.Automation.Condition]::TrueCondition
function Isi($e) { @($e.FindAll('Descendants', $Semua)) }
function Tombol {
    $baki = $AE::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition ($AE::ClassNameProperty), 'Shell_TrayWnd'))
    if (-not $baki) { '  taskbar tidak ketemu'; return }
    foreach ($e in Isi $baki) { if ($e.Current.Name -match 'Claude') { "  taskbar: '$($e.Current.Name)' id='$($e.Current.AutomationId)' $($e.Current.ControlType.ProgrammaticName)" } }
}
function Siapa { $f = [X]::Front(); $a = if ((Utama) -contains $f) { 'AKUN 1' } elseif ((Kedua) -contains $f) { 'AKUN 2' } else { (Get-Process -Id $f -ErrorAction SilentlyContinue).Name }; "  depan=$a | proses akun1=$((Utama).Count) akun2=$((Kedua).Count) | catatan terakhir=$((Get-ItemProperty HKCU:\Software\Claude2 -ErrorAction SilentlyContinue).Akhir)" }
function Asosiasi { "  progid=$([X]::Assoc('claude', 20)) | app=$([X]::Assoc('claude', 4)) | perintah=$([X]::Assoc('claude', 1))"; @(reg query HKCU\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\claude /s 2>$null) -match 'UserChoice|ProgId' | ForEach-Object { "  $($_.Trim() -replace '.*UrlAssociations')" } }
function Pilih($nama, $tombol) {
    Tunggu { (Get-Process -Id ([X]::Front()) -ErrorAction SilentlyContinue).Name -eq 'OpenWith' } 15; Start-Sleep 1; $d = $AE::FromHandle([X]::GetForegroundWindow())
    "  jendela: $($d.Current.Name) / $($d.Current.ClassName)"; Isi $d | Where-Object { $_.Current.Name } | ForEach-Object { "    $($_.Current.ControlType.ProgrammaticName -replace 'ControlType.') '$($_.Current.Name)' aktif=$($_.Current.IsEnabled)" } | Select-Object -Unique -First 25
    foreach ($cari in $nama, $tombol) { $k = Isi $d | Where-Object { $_.Current.Name -match $cari -and -not $_.Current.BoundingRectangle.IsEmpty } | Select-Object -Last 1; if ($k) { $r = $k.Current.BoundingRectangle; "  klik '$($k.Current.Name)'"; [X]::Click($r.X + $r.Width / 2, $r.Y + $r.Height / 2); Start-Sleep 1; Shot "pilih-$script:Ke-$($cari -replace '[^A-Za-z0-9]')" } else { "  !! tidak ketemu $cari" } }
    $script:Ke++; Start-Sleep 2
}
$script:Ke = 1
function TutupDialog { Get-Process OpenWith, SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }
function Buka2 { explorer.exe "$Desktop\Claude 2.lnk" }
function Buka1 { explorer.exe "$Desktop\Claude 1.lnk" }
function Resmi { if ($Lama) { Start-Process "$env:LOCALAPPDATA\AnthropicClaude\claude.exe" } else { Start-Process 'shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude' } }
function Tautan($n) { [X]::Click(5, 300); Start-Sleep -Milliseconds 700; Start-Process "claude://claude.ai/new?uji=$n"; Start-Sleep 4; "  [$n]"; Siapa; if ((Get-Process -Id ([X]::Front()) -ErrorAction SilentlyContinue).Name -eq 'OpenWith') { Shot "openwith-$n" } }

T 'siapkan'; (Get-CimInstance Win32_OperatingSystem).Caption; [Environment]::OSVersion.VersionString; $env:PROCESSOR_ARCHITECTURE; "varian=$env:CLAUDE_VARIAN"
Get-Process WWAHost, UserOOBEBroker, msoobe, wsl -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 3; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep 8 }
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 1
if ($Lama) { winget install --id Anthropic.Claude --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 1; Start-Sleep 5; Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
else { $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }; curl.exe -fsSL -o claude.msix "https://claude.ai/api/desktop/win32/$arch/msix/latest/redirect"; Add-AppxPackage -Path claude.msix }
T 'asosiasi awal'; Asosiasi; reg query HKCU\Software\Classes\claude /s 2>&1 | Select-Object -First 9

T 'hanya Capabilities, tanpa perintah klasik'
$g = 'HKCU:\Software\Classes\Uji.Tautan'; New-Item "$g\shell\open\command" -Force | Out-Null; Set-ItemProperty $g 'URL Protocol' ''; Set-ItemProperty "$g\shell\open\command" '(default)' 'notepad.exe "%1"'
New-Item 'HKCU:\Software\Uji\Capabilities\URLAssociations' -Force | Out-Null; Set-ItemProperty 'HKCU:\Software\Uji\Capabilities' 'ApplicationName' 'Uji'; Set-ItemProperty 'HKCU:\Software\Uji\Capabilities\URLAssociations' 'claude' 'Uji.Tautan'
if (-not (Test-Path HKCU:\Software\RegisteredApplications)) { New-Item HKCU:\Software\RegisteredApplications | Out-Null }; Set-ItemProperty HKCU:\Software\RegisteredApplications 'Uji' 'Software\Uji\Capabilities'; Start-Sleep 2; Asosiasi
Remove-Item $g, HKCU:\Software\Uji -Recurse; Remove-ItemProperty HKCU:\Software\RegisteredApplications 'Uji'

T 'pasang versi lama, buka dua app'
curl.exe -fsSL -o lama.ps1 "https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/78e76a8/win/claude2.ps1"; powershell -NoProfile -ExecutionPolicy Bypass -File lama.ps1
Resmi; Tunggu { (Utama).Count -eq 1 } 40; Start-Sleep 5; Buka2; Tunggu { (Kedua).Count -eq 1 } 40; Start-Sleep 6; Siapa; Tombol; Shot 'a-versi-lama'

T 'pasang versi baru saat Claude 2 masih terbuka'
$pasang = Start-Process powershell '-NoProfile -ExecutionPolicy Bypass -File tests\calon.ps1' -PassThru -WindowStyle Hidden -RedirectStandardOutput out\pasang.txt -RedirectStandardError out\pasang-err.txt
Tunggu { Get-Process OpenWith, SystemSettings -ErrorAction SilentlyContinue } 40; Start-Sleep 3; Shot 'b-pilihan'; Asosiasi; Pilih '^Claude 1 atau 2' '^(Always|OK)$'
$pasang.WaitForExit(60000); Get-Content out\pasang.txt, out\pasang-err.txt; Asosiasi; Start-Sleep 3; Tombol; Siapa; Shot 'c-versi-baru'
Get-Process claude2 -ErrorAction SilentlyContinue | ForEach-Object { "  penjaga pid=$($_.Id) memori=$([int]($_.PrivateMemorySize64 / 1MB)) MB" }
foreach ($p in (Kedua)) { foreach ($h in [X]::Wins($p, $false)) { "  $h '$([X]::Text($h))' " + $(try { [X]::Win($h, $null, $null, $null, $null) } catch { 'tanpa ID' }) } }

T 'tautan'
Buka2; Start-Sleep 3; Tautan 'akun2-terakhir'
Buka1; Start-Sleep 3; Tautan 'akun1-terakhir'
Buka2; Start-Sleep 3; foreach ($h in [X]::Wins((Kedua)[0], $false)) { [void][X]::ShowWindow($h, 6) }; Start-Sleep 1; Tautan 'akun2-diminimalkan'
Buka2; Start-Sleep 2; & "$Rumah\claude2.exe" 'claude://claude.ai/new?a=" --user-data-dir=C:\jahat "b\'; Start-Sleep 4; '  [tautan jahat]'; Siapa; "  folder jahat: $(Test-Path C:\jahat)"
& "$Rumah\claude2.exe" 'claude://claude.ai/new' '--no-sandbox'; Start-Sleep 2; '  [dua argumen]'; Siapa
Get-Content "$Data\logs\main.log" -Tail 60 -ErrorAction SilentlyContinue | Select-String 'claude:|deep|second-instance' | Select-Object -Last 6 | ForEach-Object { "  log2: $($_.Line.Substring(0, [Math]::Min(200, $_.Line.Length)))" }

T 'tautan login (token palsu) ke Claude 2'
Buka2; Start-Sleep 3; [X]::Click(5, 300); Start-Sleep 1; Start-Process 'claude://claude.ai/magic-link#00000000000000000000000000000000:dWppQGV4YW1wbGUuY29t'; Start-Sleep 7; Siapa; Shot 'd-magic-akun2'
Isi $AE::FromHandle([X]::GetForegroundWindow()) | Where-Object { $_.Current.Name } | ForEach-Object { "    $($_.Current.ControlType.ProgrammaticName -replace 'ControlType.') '$($_.Current.Name)'" } | Select-Object -Unique -First 14
Buka1; Start-Sleep 4; Shot 'd-magic-akun1'; Isi $AE::FromHandle([X]::GetForegroundWindow()) | Where-Object { $_.Current.Name } | ForEach-Object { "    akun1: $($_.Current.ControlType.ProgrammaticName -replace 'ControlType.') '$($_.Current.Name)'" } | Select-Object -Unique -First 8

T 'Edge'
Set-Content uji.html '<title>uji</title><body onclick="location.href=''claude://claude.ai/new?uji=edge''" style="font-size:40px">klik di sini</body>'
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"; Buka2; Start-Sleep 2
Start-Process $edge "--no-first-run --no-default-browser-check --user-data-dir=`"$PWD\edge`" --window-position=0,0 --window-size=1000,700 `"file:///$($PWD.Path -replace '\\', '/')/uji.html`""; Start-Sleep 9; [X]::Click(300, 400); Start-Sleep 3; Shot 'd-edge'
$d = $AE::FromHandle([X]::GetForegroundWindow()); Isi $d | Where-Object { $_.Current.Name -match 'Claude|Open|open' } | ForEach-Object { "    $($_.Current.ControlType.ProgrammaticName -replace 'ControlType.') '$($_.Current.Name)'" } | Select-Object -Unique -First 12
$k = Isi $d | Where-Object { $_.Current.Name -eq 'Open' -and $_.Current.ControlType.ProgrammaticName -match 'Button' } | Select-Object -Last 1; if ($k) { $r = $k.Current.BoundingRectangle; [X]::Click($r.X + $r.Width / 2, $r.Y + $r.Height / 2); Start-Sleep 4; '  [lewat Edge]'; Siapa }; Shot 'e-edge-dibuka'; Get-Process msedge -ErrorAction SilentlyContinue | Stop-Process -Force

T 'hanya Claude 2 yang jalan'
Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3; Buka2; Tunggu { (Kedua).Count -eq 1 } 40; Start-Sleep 7; Tombol; Tautan 'hanya-akun2'; Shot 'f-hanya-akun2'
Resmi; Start-Sleep 8; '  [ikon Claude resmi]'; Siapa; Tombol; Shot 'g-ikon-resmi'

T 'hanya Claude 1 yang jalan, penjaga berhenti'
Stop-Process -Id (Kedua) -Force; Start-Sleep 3; Tautan 'hanya-akun1'; "  penjaga: $(@(Get-Process claude2 -ErrorAction SilentlyContinue).Count)"; Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2; Tautan 'tidak-ada-yang-jalan'; Start-Sleep 5; Siapa

T 'OpenWith.exe dipanggil langsung saat sudah ada pilihan'
Start-Process "$env:windir\System32\OpenWith.exe" '"claude://claude.ai/new?claude2"'; Start-Sleep 3; Shot 'h-openwith-langsung'; Pilih '^Claude$' '^(Always|OK)$'; Asosiasi; Tautan 'pilih-claude-resmi'; TutupDialog
T 'pasang ulang setelah memilih Claude resmi'
"  daftar=$((Start-Process "$Rumah\claude2.exe" daftar -PassThru -Wait).ExitCode)"; Asosiasi
Start-Process "$env:windir\System32\OpenWith.exe" '"claude://claude.ai/new?claude2"'; Start-Sleep 3; Shot 'i-openwith-lagi'; Pilih '^Claude 1 atau 2' '^(Always|OK)$'; Asosiasi; TutupDialog

T 'paket Claude dipasang ulang'
if (-not $Lama) { Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Get-AppxPackage Claude | Remove-AppxPackage; Start-Sleep 2; '  tanpa paket:'; Asosiasi; Add-AppxPackage -Path claude.msix; Start-Sleep 3; '  dipasang lagi:'; Asosiasi; reg query HKCU\Software\Classes\claude /s 2>&1 | Select-Object -First 9; "  daftar=$((Start-Process "$Rumah\claude2.exe" daftar -PassThru -Wait).ExitCode)"; Asosiasi }

T 'copot'
powershell -NoProfile -ExecutionPolicy Bypass -File tests\calon.ps1 -Action Uninstall; Asosiasi; Resmi; Start-Sleep 7; Tautan 'setelah-copot'; TutupDialog; reg query HKCU\Software\Classes\claude /s 2>&1 | Select-Object -First 9
Get-ChildItem $Rumah | ForEach-Object { "  sisa: $($_.Name)" }; Test-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Claude 2.lnk"
T 'pasang lagi'; $pasang = Start-Process powershell '-NoProfile -ExecutionPolicy Bypass -File tests\calon.ps1' -PassThru -WindowStyle Hidden -RedirectStandardOutput out\pasang2.txt; Start-Sleep 12; Asosiasi; Shot 'j-pasang-lagi'; TutupDialog; $pasang.WaitForExit(150000) | Out-Null; Get-Content out\pasang2.txt

T 'Defender'
$mp = Get-ChildItem "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -ErrorAction SilentlyContinue; if ($mp) { & $mp -Scan -ScanType 3 -File "$Rumah\claude2.exe" -DisableRemediation 2>&1 | Select-Object -Last 4; (Get-MpComputerStatus -ErrorAction SilentlyContinue | Select-Object AMServiceEnabled, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated | Out-String).Trim() } else { '  tidak ada Defender' }
exit 0
