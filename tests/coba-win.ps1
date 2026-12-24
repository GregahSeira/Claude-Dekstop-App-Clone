# Percobaan sementara: identitas taskbar dan penerus tautan claude://. Hanya untuk CI.
$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'
if ($env:CI -ne 'true') { exit 2 }
Set-Location (Join-Path $PSScriptRoot '..'); New-Item -ItemType Directory -Force out | Out-Null
$Data = "$env:USERPROFILE\Claude2\claude2-data"; $H = "$env:USERPROFILE\Claude2"; $Alias = "$env:LOCALAPPDATA\Microsoft\WindowsApps\claude-desktop.exe"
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
    if (cmd != null) Set(ps, 2, cmd); if (icon != null) Set(ps, 3, icon); if (name != null) Set(ps, 4, name); if (id != null) Set(ps, 5, id); ps.Commit();
    var o = "id=" + Get(ps, 5) + " cmd=" + Get(ps, 2) + " nama=" + Get(ps, 4) + " ikon=" + Get(ps, 3); Marshal.ReleaseComObject(ps); return o; }
  public static string Lnk(string path, string id) { IPropertyStore ps; int r = SHGetPropertyStoreFromParsingName(path, IntPtr.Zero, 2, ref Iid, out ps); if (r != 0) return "HRESULT " + r.ToString("x"); Set(ps, 5, id); ps.Commit(); var o = Get(ps, 5); Marshal.ReleaseComObject(ps); return o; }
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string s);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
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
function T($t) { "`n######## $t" }
function Shot($n) { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $m.Save("$PWD\out\$n.png") }
function Procs { @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' }) }
function Utama { @(Procs | Where-Object { $_.CommandLine -notmatch '--user-data-dir' } | ForEach-Object { [int]$_.ProcessId }) }
function Kedua { @(Procs | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Data) } | ForEach-Object { [int]$_.ProcessId }) }
function Tunggu([scriptblock]$b, $n) { for ($i = 0; $i -lt $n; $i++) { if (& $b) { return $true }; Start-Sleep 1 }; $false }
$AE = [Windows.Automation.AutomationElement]
function Tombol {
    $t = $AE::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition $AE::ClassNameProperty, 'Shell_TrayWnd'))
    foreach ($e in $t.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { if ($e.Current.Name -match 'Claude') { "  taskbar: '$($e.Current.Name)' id='$($e.Current.AutomationId)' $($e.Current.ControlType.ProgrammaticName)" } }
}
function Jendela($p) { foreach ($h in [X]::Wins($p, $true)) { "  hwnd=$h tampak=$([X]::Vis($h)) kelas=$([X]::Class($h)) judul='$([X]::Text($h))'" } }
function Utamakan($p) { @([X]::Wins($p, $false) | Where-Object { [X]::Class($_) -like 'Chrome_WidgetWin*' }) }
function Siapa { $f = [X]::Front(); "  depan=$f ($((Get-Process -Id $f -ErrorAction SilentlyContinue).Name)) utama=$U kedua=$K" }
function Dialog { foreach ($n in 'OpenWith', 'SystemSettings', 'ApplicationFrameHost') { foreach ($p in Get-Process $n -ErrorAction SilentlyContinue) { "  proses $n $($p.Id)"; foreach ($h in [X]::Wins($p.Id, $false)) { $e = $AE::FromHandle($h); "   jendela '$([X]::Text($h))'"; foreach ($c in $e.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { if ($c.Current.Name) { "     $($c.Current.ControlType.ProgrammaticName -replace 'ControlType.') '$($c.Current.Name)' id='$($c.Current.AutomationId)'" } } } } } }
function Klik($nama) { foreach ($p in Get-Process OpenWith -ErrorAction SilentlyContinue) { foreach ($h in [X]::Wins($p.Id, $false)) { foreach ($c in $AE::FromHandle($h).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { if ($c.Current.Name -match $nama) { $r = $c.Current.BoundingRectangle; "  klik '$($c.Current.Name)'"; [X]::Click($r.X + $r.Width / 2, $r.Y + $r.Height / 2); Start-Sleep 1; return } } } }; "  tidak ketemu: $nama" }
function TutupDialog { Get-Process OpenWith, SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1 }
function Tautan($n) { Remove-Item $Log -ErrorAction SilentlyContinue; [X]::Click(5, 300); Start-Sleep 1; Start-Process "claude://claude.ai/new?uji=$n"; Start-Sleep 5; Siapa; "  penerus: $(Get-Content $Log -ErrorAction SilentlyContinue)"; "  OpenWith: $(@(Get-Process OpenWith -ErrorAction SilentlyContinue).Count)"; Shot "tautan-$n" }
function Asosiasi { "  progid=$([X]::Assoc('claude', 20)) | app=$([X]::Assoc('claude', 4)) | perintah=$([X]::Assoc('claude', 1)) | appid=$([X]::Assoc('claude', 21))"; Get-ChildItem 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\claude' -Recurse -ErrorAction SilentlyContinue | ForEach-Object { "  $($_.Name -replace '.*UrlAssociations'): $(($_.GetValueNames() | ForEach-Object { "$_=$($_ | ForEach-Object { $x = $_; $null })" }) -join ' ') $($_.GetValue('ProgId'))" } }

T 'siapkan'; (Get-CimInstance Win32_OperatingSystem).Caption; [Environment]::OSVersion.VersionString; $env:PROCESSOR_ARCHITECTURE
Get-Process WWAHost, UserOOBEBroker, msoobe -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 3; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep 8 }
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
curl.exe -fsSL -o claude.msix "https://claude.ai/api/desktop/win32/$arch/msix/latest/redirect"; Add-AppxPackage -Path claude.msix
powershell -NoProfile -ExecutionPolicy Bypass -File win\claude2.ps1
T 'asosiasi awal'; Asosiasi; reg query HKCU\Software\Classes\claude /s 2>&1; reg query HKCR\claude /s 2>&1 | Select-Object -First 12

T 'buka dua app'
Start-Process 'shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude'; Tunggu { (Utama).Count -eq 1 } 40; Start-Sleep 6; explorer.exe "$Desktop\Claude 2.lnk"; Tunggu { (Kedua).Count -eq 1 } 40; Start-Sleep 8
$U = (Utama)[0]; $K = (Kedua)[0]; Siapa; Jendela $K; Tombol; Shot 'a-awal'

T 'ID per jendela'
$exe = "$H\claude2-uji.exe"; $Log = "$H\uji.log"
foreach ($h in Utamakan $K) { "  $h : " + [X]::Win($h, 'Claude2.Akun', "`"$exe`" 2", 'Claude 2', "$H\claude2.ico,0") }
Start-Sleep 3; Tombol; Shot 'b-id-jendela'

T 'shortcut Start menu dengan ID yang sama'
$sm = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Claude 2.lnk"; Copy-Item "$Desktop\Claude 2.lnk" $sm; "  " + [X]::Lnk($sm, 'Claude2.Akun'); Start-Sleep 4; Tombol; Shot 'c-start-menu'
foreach ($h in Utamakan $K) { "  ulang: " + [X]::Win($h, 'Claude2.Akun', "`"$exe`" 2", 'Claude 2', "$H\claude2.ico,0") }; Start-Sleep 2; Shot 'c2-diulang'

T 'ikon jendela dan judul'
$ico = New-Object Drawing.Icon "$H\claude2.ico", 32, 32; $ikl = New-Object Drawing.Icon "$H\claude2.ico", 16, 16
foreach ($h in Utamakan $K) { [void][X]::SendMessage($h, 0x80, [IntPtr]1, $ico.Handle); [void][X]::SendMessage($h, 0x80, [IntPtr]0, $ikl.Handle); "  judul: $([X]::SetWindowText($h, 'Claude 2'))" }
Start-Sleep 3; Tombol; Shot 'd-ikon-judul'; Start-Sleep 10; Jendela $K | Where-Object { $_ -match 'tampak=True' }
# arahkan kursor ke tombol taskbar supaya kartu pratinjaunya muncul
$t = $AE::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition $AE::ClassNameProperty, 'Shell_TrayWnd')); foreach ($e in $t.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) { if ($e.Current.Name -match '^Claude 2') { $r = $e.Current.BoundingRectangle; [void][X]::SetCursorPos($r.X + $r.Width / 2, $r.Y + $r.Height / 2); break } }; Start-Sleep 3; Shot 'd2-pratinjau'; [X]::SetCursorPos(5, 300) | Out-Null

T 'jendela ditutup lalu dibuka lagi: apakah ID tetap ada?'
$h0 = (Utamakan $K)[0]; [X]::Close($h0); Start-Sleep 4; Tombol; explorer.exe "$Desktop\Claude 2.lnk"; Start-Sleep 5; $h1 = (Utamakan $K)[0]; "  hwnd sebelum=$h0 sesudah=$h1"; "  " + [X]::Win($h1, $null, $null, $null, $null); Tombol; Jendela $K | Where-Object { $_ -match 'tampak=True' }; Shot 'e-buka-lagi'

T 'tautan lewat perintah langsung'
[X]::Click(5, 300); & $Alias 'claude://claude.ai/new'; Start-Sleep 4; 'ke utama:'; Siapa
[X]::Click(5, 300); & $Alias "--user-data-dir=$Data" 'claude://claude.ai/new'; Start-Sleep 4; 'ke Claude 2:'; Siapa; Get-Content "$Data\logs\main.log" -Tail 400 -ErrorAction SilentlyContinue | Select-String 'claude://|deep ?link|second-instance|open-url|protocol' | Select-Object -Last 8 | ForEach-Object { "  log2: $($_.Line.Substring(0, [Math]::Min(220, $_.Line.Length)))" }
"  proses: utama=$((Utama).Count) kedua=$((Kedua).Count)"

T 'exe hasil compile di komputer ini'
$cp = New-Object CodeDom.Compiler.CompilerParameters; $cp.GenerateExecutable = $true; $cp.OutputAssembly = $exe; $cp.CompilerOptions = "/target:winexe /optimize+ /win32icon:`"$H\claude2.ico`""; [void]$cp.ReferencedAssemblies.Add('System.dll')
try { Add-Type -CompilerParameters $cp -TypeDefinition 'using System; using System.IO; static class P { static void Main(string[] a) { File.AppendAllText(AppDomain.CurrentDomain.BaseDirectory + "uji.log", "[" + string.Join("][", a) + "] "); } }' } catch { "  $_" }
Get-Item $exe | ForEach-Object { "  $($_.Name) $($_.Length) byte" }; & $exe halo dunia; Start-Sleep 2; "  log: $(Get-Content $Log)"

T 'V0 tautan sebelum ada pendaftaran'; Tautan 'v0'
T 'V1 pendaftaran klasik HKCU\Software\Classes\claude'
$c = 'HKCU:\Software\Classes\claude'; New-Item "$c\shell\open\command" -Force | Out-Null; Set-ItemProperty $c '(default)' 'URL:claude'; Set-ItemProperty $c 'URL Protocol' ''; Set-ItemProperty "$c\shell\open\command" '(default)' "`"$exe`" `"%1`""
Asosiasi; Tautan 'v1'; Dialog; TutupDialog
T 'V2 ditambah ProgId, Capabilities, RegisteredApplications'
$g = 'HKCU:\Software\Classes\Claude2.Tautan'; New-Item "$g\shell\open\command", "$g\DefaultIcon", "$g\Application" -Force | Out-Null; Set-ItemProperty $g '(default)' 'Tautan Claude'; Set-ItemProperty $g 'URL Protocol' ''; Set-ItemProperty "$g\shell\open\command" '(default)' "`"$exe`" `"%1`""; Set-ItemProperty "$g\DefaultIcon" '(default)' "$H\claude2.ico,0"; Set-ItemProperty "$g\Application" 'ApplicationName' 'Claude 1 atau 2 (otomatis)'; Set-ItemProperty "$g\Application" 'ApplicationIcon' "$H\claude2.ico,0"
$a = 'HKCU:\Software\Claude2\Capabilities'; New-Item "$a\URLAssociations" -Force | Out-Null; Set-ItemProperty $a 'ApplicationName' 'Claude 1 atau 2 (otomatis)'; Set-ItemProperty $a 'ApplicationDescription' 'Meneruskan tautan ke akun Claude yang terakhir dipakai'; Set-ItemProperty $a 'ApplicationIcon' "$H\claude2.ico,0"; Set-ItemProperty "$a\URLAssociations" 'claude' 'Claude2.Tautan'
if (-not (Test-Path HKCU:\Software\RegisteredApplications)) { New-Item HKCU:\Software\RegisteredApplications | Out-Null }; Set-ItemProperty HKCU:\Software\RegisteredApplications 'Claude 2' 'Software\Claude2\Capabilities'
Add-Type -Namespace N -Name S -MemberDefinition '[DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, int f, IntPtr a, IntPtr b);'; [N.S]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero); Start-Sleep 2
Asosiasi; Tautan 'v2'; Dialog; TutupDialog
T 'V3 tanpa kunci klasik'; Remove-Item $c -Recurse; [N.S]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero); Start-Sleep 1; Asosiasi; Tautan 'v3'; Dialog
T 'pilih penerus di dialog'
Klik 'Claude 1 atau 2'; Shot 'pilih-1'; Klik '^(Always|Selalu|OK)$'; Start-Sleep 4; Shot 'pilih-2'; Siapa; "  penerus: $(Get-Content $Log -ErrorAction SilentlyContinue)"; Asosiasi; reg query HKCU\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\claude /s 2>&1; TutupDialog
Tautan 'v4-setelah-dipilih'; TutupDialog
T 'halaman Settings'; Start-Process 'ms-settings:defaultapps?registeredAppUser=Claude%202'; Start-Sleep 7; Shot 'settings'; Dialog | Select-Object -First 60; TutupDialog
T 'SHOpenWithDialog'
$job = Start-Job { param($d) Add-Type -TypeDefinition $d; } -ArgumentList 'public class Kosong {}'; Remove-Job $job -Force
$ps = [PowerShell]::Create().AddScript('param($t) $t::OpenWith("claude", 0x40 -bor 0x8 -bor 0x4)').AddArgument([X]); $ar = $ps.BeginInvoke(); Start-Sleep 5; Shot 'openwith'; Dialog | Select-Object -First 40; TutupDialog; Start-Sleep 1; if ($ar.IsCompleted) { "  hasil: $($ps.EndInvoke($ar))" }
T 'pendaftaran dicabut'; Remove-Item HKCU:\Software\Classes\Claude2.Tautan, HKCU:\Software\Claude2 -Recurse; Remove-ItemProperty HKCU:\Software\RegisteredApplications 'Claude 2'; [N.S]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero); Asosiasi; Tautan 'v5-dicabut'; Dialog; TutupDialog

T 'ID lewat STARTF_TITLEISAPPID'
Remove-Item $sm; Stop-Process -Id $K -Force; Start-Sleep 3; "  " + [X]::StartWithId("`"$Alias`" `"--user-data-dir=$Data`"", 'Claude2.Uji'); Tunggu { (Kedua).Count -eq 1 } 30; Start-Sleep 8; $K = (Kedua)[0]; Jendela $K | Where-Object { $_ -match 'tampak=True' }; Tombol; Shot 'f-startf'
exit 0
