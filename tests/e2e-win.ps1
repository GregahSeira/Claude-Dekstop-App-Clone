# Uji di Windows asli dengan app Claude resmi, tanpa login.
# Hanya untuk mesin CI: memasang Claude dan menutup prosesnya.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
if ($env:CI -ne 'true') { 'Hanya untuk CI.'; exit 2 }
Set-Location (Join-Path $PSScriptRoot '..')
New-Item -ItemType Directory -Force out | Out-Null
$script:Ok = 0; $script:Bad = 0
$Data = "$env:USERPROFILE\Claude2\claude2-data"
$Skrip = if (Test-Path tests\calon.ps1) { 'tests\calon.ps1' } else { 'win\claude2.ps1' }
$Lama = $env:CLAUDE_VARIAN -eq "exe"   # instalan .exe lama, yang masih dipasang winget
$Bagian = $env:CLAUDE_BAGIAN           # akun atau tautan, dijalankan bareng di dua mesin supaya cepat. Kosong = semuanya
$ExeLama = "$env:LOCALAPPDATA\AnthropicClaude\claude.exe"
$DataUtama = if ($Lama) { "$env:APPDATA\Claude" } else { "$env:LOCALAPPDATA\Claude-Data\claude_pzs8sxrjxfjjc" }
$Desktop = [Environment]::GetFolderPath('Desktop')
$Lnk1 = "$Desktop\Claude 1.lnk"; $Lnk = "$Desktop\Claude 2.lnk"
$Rumah = "$env:USERPROFILE\Claude2"; $Exe = "$Rumah\claude2.exe"; $LnkStart = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Claude 2.lnk"

Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class W {
  [StructLayout(LayoutKind.Sequential)] struct PBI { public IntPtr R1, Peb, R2a, R2b, Pid, R3; }
  [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr h, int c, ref PBI p, int l, out int r);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int a, bool i, int pid);
  [DllImport("kernel32.dll")] static extern bool ReadProcessMemory(IntPtr h, IntPtr b, byte[] buf, IntPtr n, out IntPtr r);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, int m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(int f, int x, int y, int d, IntPtr e);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] static extern int AssocQueryString(int f, int s, string a, string e, StringBuilder o, ref int n);
  [StructLayout(LayoutKind.Sequential)] public struct Kunci { public Guid Grup; public int Nomor; }
  [StructLayout(LayoutKind.Explicit, Size = 24)] public struct Nilai { [FieldOffset(0)] public short Jenis; [FieldOffset(8)] public IntPtr Teks; }
  [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface IProperti { void GetCount(out int n); void GetAt(int i, out Kunci k); void GetValue(ref Kunci k, out Nilai v); }
  [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IProperti s);
  // ID taskbar yang ditempel di jendela. Kosong = Windows memakai ID bawaan app-nya.
  public static string AppId(int pid) { var o = ""; foreach (var h in Wins(pid)) { var iid = typeof(IProperti).GUID; IProperti s; if (SHGetPropertyStoreForWindow(h, ref iid, out s) != 0) continue;
      var k = new Kunci { Grup = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Nomor = 5 }; Nilai v; s.GetValue(ref k, out v); if (v.Jenis == 31) o = Marshal.PtrToStringUni(v.Teks); } return o; }
  delegate bool Cb(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Cb c, IntPtr l);
  static long P(IntPtr h, long a) { var b = new byte[8]; IntPtr r; ReadProcessMemory(h, (IntPtr)a, b, (IntPtr)8, out r); return BitConverter.ToInt64(b, 0); }
  public static string[] Env(int pid) {
    var h = OpenProcess(0x0410, false, pid); if (h == IntPtr.Zero) return new[] { "OPENFAIL" };
    try { var p = new PBI(); int l; NtQueryInformationProcess(h, 0, ref p, Marshal.SizeOf(p), out l);
      long pp = P(h, p.Peb.ToInt64() + 0x20), env = P(h, pp + 0x80), sz = P(h, pp + 0x3F0);
      if (sz <= 0 || sz > 1 << 20) sz = 32768; var buf = new byte[sz]; IntPtr r; ReadProcessMemory(h, (IntPtr)env, buf, (IntPtr)sz, out r);
      return Encoding.Unicode.GetString(buf, 0, (int)r).Split('\0'); } finally { CloseHandle(h); } }
  public static int Front() { int p; GetWindowThreadProcessId(GetForegroundWindow(), out p); return p; }
  public static List<IntPtr> Wins(int pid) { var o = new List<IntPtr>(); EnumWindows((h, l) => { int p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) { var s = new StringBuilder(99); GetClassName(h, s, 99); if (s.ToString().StartsWith("Chrome_WidgetWin")) o.Add(h); } return true; }, IntPtr.Zero); return o; }
  public static void Close(int pid) { foreach (var h in Wins(pid)) PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
  public static void Minimize(int pid) { foreach (var h in Wins(pid)) ShowWindow(h, 6); }
  public static string Handler() { int n = 260; var s = new StringBuilder(n); AssocQueryString(0x1000, 20, "claude", null, s, ref n); return s.ToString(); }
  [StructLayout(LayoutKind.Sequential)] public struct Kotak { public int Kiri, Atas, Kanan, Bawah; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Kotak k);
  public static Kotak FrontRect() { Kotak k; GetWindowRect(GetForegroundWindow(), out k); return k; }
  public static void Click(int x, int y) { SetCursorPos(x, y); System.Threading.Thread.Sleep(80); mouse_event(2, 0, 0, 0, IntPtr.Zero); mouse_event(4, 0, 0, 0, IntPtr.Zero); }
}
'@
function Title($t) { Write-Output "`n######## $t" }
function Check($name, [scriptblock]$test, $wait = 0) {
    $end = (Get-Date).AddSeconds($wait)
    do { $r = $false; try { $r = [bool](& $test) } catch { "  $_" }; if ($r -or (Get-Date) -ge $end) { break }; Start-Sleep 1 } while ($true)
    if ($r) { "LULUS  $name"; $script:Ok++ } else { "GAGAL  $name"; $script:Bad++ }
}
function Procs { @(Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" | Where-Object { $_.CommandLine -notmatch '--type=' }) }
function Utama { @(Procs | Where-Object { $_.CommandLine -notmatch '--user-data-dir' } | ForEach-Object { [int]$_.ProcessId }) }
function Kedua { @(Procs | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Data) } | ForEach-Object { [int]$_.ProcessId }) }
function Show { Procs | ForEach-Object { "  $($_.ProcessId)  $($_.CommandLine)" } }
function Shot($n) { $b = [Windows.Forms.SystemInformation]::VirtualScreen; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $m.Save("$PWD\out\$n.png") }
function Depan { $f = [W]::Front(); "  depan=$f $((Get-Process -Id $f -ErrorAction SilentlyContinue).Name)" }
function OpenMain { if ($Lama) { Start-Process $ExeLama } else { Start-Process 'shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude' } }
function OpenOne { explorer.exe $Lnk1 }   # sama seperti dibuka dari Explorer
function OpenTwo { explorer.exe $Lnk }
function Terpasang { (Test-Path $Lnk1) -and (Test-Path $Lnk) }
function BukaIkonDesktop {
    # Seperti pemakai di desktop: pilih ikonnya dengan mengetik namanya, lalu Enter. Explorer membukanya sama seperti klik ganda.
    (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2; [W]::Click(700, 690); Start-Sleep 1
    [Windows.Forms.SendKeys]::SendWait('Claude 2'); Start-Sleep 1; Shot '2-ikon-dipilih'; [Windows.Forms.SendKeys]::SendWait('~')
}
$AE = [Windows.Automation.AutomationElement]
function Isi($e) { @($e.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)) }
function Taskbar {
    # Nama tombolnya misalnya "Claude 2 - 1 running window".
    $baki = $AE::RootElement.FindFirst('Children', (New-Object Windows.Automation.PropertyCondition ($AE::ClassNameProperty), 'Shell_TrayWnd'))
    @(Isi $baki | ForEach-Object { $_.Current.Name } | Where-Object { $_ -match '^Claude.* running window' } | Select-Object -Unique)
}
function Terpisah {
    if ([W]::AppId((Kedua)[0]) -ne 'Claude2.Akun' -or [W]::AppId((Utama)[0]) -eq 'Claude2.Akun') { return $false }
    # Taskbar model lama (Server 2022, Windows 10) tidak bisa dibaca program lain. Buktinya ada di gambar layar.
    $t = Taskbar; [Environment]::OSVersion.Version.Build -lt 22000 -or (@($t -match '^Claude - 1 ').Count -eq 1 -and @($t -match '^Claude 2 - 1 ').Count -eq 1)
}
function Pilih($n) {
    # Klik sungguhan di jendela Windows yang menanyakan app untuk tautan claude, lalu Always atau OK.
    # $n = urutan app di jendela itu: 1 = Claude, 2 = Claude 1 atau 2.
    # Isi jendela itu tidak bisa dibaca program lain, jadi letak tombolnya dihitung dari tepi jendela.
    for ($i = 0; $i -lt 40 -and (Get-Process -Id ([W]::Front()) -ErrorAction SilentlyContinue).Name -ne 'OpenWith'; $i++) { Start-Sleep 1 }
    Start-Sleep 2; $k = [W]::FrontRect(); "  jendela pilihan: $($k.Kiri),$($k.Atas) $($k.Kanan),$($k.Bawah)"
    if ([Environment]::OSVersion.Version.Build -ge 22000) { $x1 = 116; $y1 = 72 + 56 * $n; $x2 = 123; $y2 = 30 } else { $x1 = 128; $y1 = 32 + 50 * $n; $x2 = 267; $y2 = 41 }
    [W]::Click($k.Kiri + $x1, $k.Atas + $y1); Start-Sleep 1; Shot "0-pilihan-$n"
    [W]::Click($k.Kiri + $x2, $k.Bawah - $y2); Start-Sleep 1
}
function Pasang($n) {
    # Lewat CMD dengan perintah README. Windows bertanya app untuk tautan claude, kecuali di instalan .exe lama.
    $script:P = Start-Process "$env:TEMP\pasang.cmd" -PassThru -WindowStyle Hidden -RedirectStandardOutput out\pasang.txt; $null = $P.Handle
    if (-not $Lama -and $n) { Pilih $n }; [void]$P.WaitForExit(90000); Get-Content out\pasang.txt
}
$script:Nomor = 0
function Tautan { [W]::Click(5, 300); Start-Sleep 1; $script:Nomor++; Start-Process "claude://claude.ai/new?uji=$($script:Nomor)" }
function CloseAll { Get-Process Claude -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3 }
function Script2 { powershell -NoProfile -ExecutionPolicy Bypass -File @args }

Title 'siapkan'; (Get-CimInstance Win32_OperatingSystem).Caption; [Environment]::OSVersion.VersionString
# Mesin uji Windows 11 masih menampilkan layar setup awal yang menutup desktop.
Get-Process WWAHost, UserOOBEBroker, msoobe -ErrorAction SilentlyContinue | ForEach-Object { "  tutup $($_.Name)"; Stop-Process $_ -Force }
# Di sana WSL juga belum terpasang, dan app Claude memicu jendela tawaran pasang WSL yang merebut layar depan. wsl.exe diganti program kosong.
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe" /v Debugger /d "$env:SystemRoot\System32\systray.exe" /f | Out-Null
Start-Sleep 3; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep 8 }
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 1; [W]::Click(900, 300); Start-Sleep 1; Depan; Shot '0-awal'
if ($Lama) {
    winget install --id Anthropic.Claude --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 3
    Start-Sleep 5; CloseAll; Get-ChildItem "$env:LOCALAPPDATA\AnthropicClaude" | ForEach-Object { "  $($_.Name)" }
    Check 'instalan .exe lama terpasang' { (Test-Path $ExeLama) -and -not (Get-AppxPackage -Name Claude) }
} elseif (-not (Get-AppxPackage -Name Claude)) {
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
    Check 'pesan jelas kalau Claude belum dipasang' { (Script2 $Skrip 2>&1 | Out-String) -match 'tidak ditemukan' }
    curl.exe -fsSL -o claude.msix "https://claude.ai/api/desktop/win32/$arch/msix/latest/redirect"
    Add-AppxPackage -Path claude.msix
}
"  $((Get-AppxPackage -Name Claude).PackageFullName)"

if ($Bagian -ne 'tautan') {
Title 'versi pertama masih terpasang, dua app sedang terbuka'
curl.exe -fsSL -o lama.ps1 "https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/78e76a8/win/claude2.ps1"; Script2 lama.ps1
OpenMain; Check 'app utama jalan' { (Utama).Count -eq 1 } 40; Start-Sleep 5
OpenTwo; Check 'Claude 2 jalan' { (Kedua).Count -eq 1 -and [W]::Wins((Kedua)[0]).Count -ge 1 } 40; Start-Sleep 5; Taskbar
Check 'tombol taskbar masih digabung' { -not (Terpisah) }
Title 'naik ke versi kedua, yang ikonnya masih angka 2'
Set-Content "$env:TEMP\pasang.cmd" "powershell -ExecutionPolicy Bypass -c `"irm https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/90676dc/win/claude2.ps1 | iex`"" -Encoding ascii
Pasang 2; Check 'versi kedua memisahkan tombol taskbar' { Terpisah } 15; Shot '0-versi-kedua'
}

Title 'pasang launcher dengan perintah di README'
$cmd = "powershell -ExecutionPolicy Bypass -c `"irm https://raw.githubusercontent.com/$env:GITHUB_REPOSITORY/$env:GITHUB_SHA/$($Skrip -replace '\\', '/') | iex`""
Set-Content "$env:TEMP\pasang.cmd" $cmd -Encoding ascii
if (-not $Lama -and $Bagian -ne 'akun') {
    Pasang 1; Check 'salah pilih app: disuruh pasang sekali lagi' { [W]::Handler() -ne 'Claude2.Tautan' -and (Get-Content out\pasang.txt) -match 'sekali lagi' }; CloseAll
}
Pasang $(if ($Bagian -eq 'tautan') { 2 } else { 0 })   # 0 = tidak bertanya lagi, karena versi kedua sudah dipilih
Check 'install dari CMD berhasil' { $P.ExitCode -eq 0 -and (Terpasang) }
Check 'tautan claude diarahkan ke launcher' { [W]::Handler() -eq 'Claude2.Tautan' -and (Get-Content out\pasang.txt) -match '^OK: tautan' }
if ($Bagian -ne 'tautan') { Check 'Claude 2 yang sedang terbuka langsung punya tombol sendiri' { Terpisah } 15; Taskbar; Start-Sleep 2; Shot '0-setelah-pasang'
    Check 'ikon untuk shortcut lama yang di-pin ikut diperbarui' { (Get-FileHash "$Rumah\claude2.ico").Hash -eq (Get-FileHash "$Rumah\ikon2.ico").Hash }; CloseAll }
Remove-Item $Lnk1, $Lnk, $LnkStart; Invoke-Expression $cmd
Check 'install dari PowerShell berhasil, tanpa bertanya lagi' { $LASTEXITCODE -eq 0 -and (Terpasang) }
if (-not $Lama -and $Bagian -ne 'tautan') {
    # Seperti dipasang lewat tab Code: berjalan di dalam paket Claude, tempat tulisan ke AppData dialihkan.
    Get-Process claude2 -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1
    Remove-Item $Lnk1, $Lnk, $Rumah -Recurse
    Invoke-CommandInDesktopPackage -PackageFamilyName Claude_pzs8sxrjxfjjc -AppId Claude -Command powershell.exe -Args "-ExecutionPolicy Bypass -File `"$PWD\$Skrip`""
    Check 'install dari dalam app Claude terlihat di luar' { (Terpasang) -and (Test-Path "$env:USERPROFILE\Claude2\ikon2.ico") } 30
}
Check 'ikon dibuat' { @(Get-ChildItem "$env:USERPROFILE\Claude2\ikon[12].ico" | Where-Object Length -gt 1000).Count -eq 2 }
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($Lnk); "  $($s.TargetPath) $($s.Arguments) | $($s.IconLocation)"
Copy-Item "$env:USERPROFILE\Claude2\*.ico" out
$x = [IO.File]::ReadAllBytes("$env:USERPROFILE\Claude2\ikon2.ico")   # gambar pertama di berkas .ico: 256 x 256, format PNG
$b = New-Object Drawing.Bitmap (New-Object IO.MemoryStream $x, ([BitConverter]::ToInt32($x, 18)), ([BitConverter]::ToInt32($x, 14)))
$b.Save("$PWD\out\ikon2.png")
$isi = @(foreach ($i in 0..31) { foreach ($j in 0..31) { $b.GetPixel($i * 8 + 4, $j * 8 + 4) } }) | Where-Object { $_.A -gt 200 }
$biru = @($isi | Where-Object { $_.B -gt $_.R + 40 }).Count; $oranye = @($isi | Where-Object { $_.R -gt $_.B + 40 }).Count; $angka = @($isi | Where-Object { $_.R -eq 33 -and $_.G -eq 89 -and $_.B -eq 191 }).Count
"  titik terisi=$($isi.Count) biru=$biru oranye=$oranye biru kotak angka=$angka"
Check 'ikon Claude 2 adalah logo Claude warna biru' { $b.Width -eq 256 -and $biru -gt $isi.Count / 3 -and $biru -gt 100 -and $oranye -eq 0 -and $angka -eq 0 }
if (-not $Lama) {
    # Logonya diambil dari berkas app Claude. Pemakai biasa bukan admin, jadi berkas itu harus terbaca dengan hak biasa.
    Set-Content "$env:TEMP\biasa.ps1" @"
`$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]'Administrator')
`$huruf = Get-ChildItem '$((Get-AppxPackage -Name Claude).InstallLocation)' -Filter claude.exe -Recurse -Depth 1 | ForEach-Object { [char][IO.File]::OpenRead(`$_.FullName).ReadByte() }
Set-Content '$env:TEMP\biasa.txt' "admin=`$admin huruf=`$huruf"
"@
    runas /trustlevel:0x20000 "powershell -ExecutionPolicy Bypass -File $env:TEMP\biasa.ps1" | Out-Null
    Check 'berkas app Claude terbaca tanpa hak admin' { "$(Get-Content "$env:TEMP\biasa.txt" -ErrorAction SilentlyContinue)" -eq 'admin=False huruf=M' } 40; "  $(Get-Content "$env:TEMP\biasa.txt" -ErrorAction SilentlyContinue)"
}

Title 'buka dua app'
OpenMain; Check 'app utama jalan' { (Utama).Count -eq 1 } 40; Start-Sleep 8
OpenTwo; Check 'Claude 2 jalan' { (Kedua).Count -eq 1 } 40; Start-Sleep 10; Show
$U = (Utama)[0]; $K = (Kedua)[0]
# Claude versi .exe lama sebentar punya proses kedua saat meng-update dirinya, jadi ditunggu sampai kembali satu.
Check 'app utama tetap jalan' { (Utama).Count -eq 1 } 30
Check 'folder data terpisah' { Test-Path "$Data\Local State" } 40
Check 'ID instalasi beda' { (Get-Content "$Data\ant-did") -ne (Get-Content "$DataUtama\ant-did") }
Check 'CLAUDE_CONFIG_DIR terpasang' { [W]::Env($K) -contains "CLAUDE_CONFIG_DIR=$env:USERPROFILE\.claude-2" }
Check 'app utama tidak kena CLAUDE_CONFIG_DIR' { $e = [W]::Env($U); ($e -notcontains 'OPENFAIL') -and -not ($e -match '^CLAUDE_CONFIG_DIR=') }
Check 'Claude 2 punya jendela' { [W]::Wins($K).Count -ge 1 } 20
Check 'Claude 2 punya tombol taskbar sendiri' { Terpisah } 15; Taskbar; "  ID jendela: utama='$([W]::AppId($U))' kedua='$([W]::AppId($K))'"
Depan; "  utama=$U kedua=$K"; Shot '1-dua-app'
$ID1 = Get-Content "$DataUtama\ant-did"; $ID2 = Get-Content "$Data\ant-did"
Script2 $Skrip -Action Doctor

if ($Bagian -ne 'tautan') {
Title 'pindah akun lewat shortcut'
OpenOne; Check 'Claude 1 memunculkan akun utama' { [W]::Front() -eq $U } 15; Depan
OpenTwo; Check 'Claude 2 memunculkan akun kedua' { [W]::Front() -eq $K } 15; Depan
OpenMain; Check 'ikon Claude biasa memunculkan akun utama' { [W]::Front() -eq $U } 15; Depan
OpenTwo; OpenTwo; Start-Sleep 1; OpenTwo; OpenOne; OpenOne; Start-Sleep 8; Show
Check 'klik berulang tetap satu proses per akun' { (Utama).Count -eq 1 -and (Kedua).Count -eq 1 } 15

Title 'ikon di desktop'
BukaIkonDesktop; Check 'ikon di desktop memunculkan Claude 2' { [W]::Front() -eq $K } 10; Depan; Shot '2-ikon-dibuka'
Check 'masih satu proses' { (Kedua).Count -eq 1 } 15

foreach ($akun in 'Utama', 'Kedua') {
    Title "jendela ditutup: $akun"
    [W]::Close((& $akun)[0]); Start-Sleep 4; "  jendela=$([W]::Wins((& $akun)[0]).Count) proses=$(@(& $akun).Count)"
    if ($akun -eq 'Utama') { OpenOne } else { OpenTwo }
    Check 'muncul lagi setelah ditutup' { $p = @(& $akun); $p.Count -eq 1 -and [W]::Wins($p[0]).Count -ge 1 } 15
}

Title 'halaman login'
OpenTwo; Start-Sleep 4; [W]::Click(512, 591); Start-Sleep 6; Shot '3-login'

Title 'program bantu berhenti sendiri'
CloseAll; Check 'program bantu berhenti setelah Claude 2 ditutup' { -not (Get-Process claude2 -ErrorAction SilentlyContinue) } 100
# Tiruan penjaga yang dijalankan sebagai admin: kuncinya ada, tapi tidak boleh dibuka.
$baru = $false; $kunci = New-Object Threading.Mutex $false, 'Claude2.Jaga', ([ref]$baru), (New-Object Security.AccessControl.MutexSecurity)
Check 'program bantu tidak macet kalau sudah ada penjaga milik admin' { $baru -and (Start-Process $Exe jaga -PassThru -Wait).ExitCode -eq 0 }; $kunci.Dispose()
}

if ($Bagian -ne 'akun') {
Title 'tautan dari browser'
OpenTwo; Start-Sleep 4; Tautan; Check 'tautan masuk ke Claude 2 kalau itu yang terakhir dipakai' { [W]::Front() -eq $K } 15; Depan
OpenOne; Start-Sleep 4; Tautan; Check 'tautan masuk ke akun utama kalau itu yang terakhir dipakai' { [W]::Front() -eq $U } 15; Depan
# Saat satu jendela Claude diminimalkan, Windows memajukan yang satunya. Itu baru dihitung dipakai kalau diklik atau dibiarkan di depan.
OpenTwo; Start-Sleep 4; [W]::Minimize($K); Start-Sleep 1; $naik = [W]::Front() -eq $U; "  naik=$naik"; Tautan
Check 'Claude 2 diminimalkan, akun utama muncul sendiri: tautan tetap ke Claude 2' { $naik -and [W]::Front() -eq $K } 15; Depan
OpenOne; Start-Sleep 4; [W]::Minimize($U); Start-Sleep 1; $naik = [W]::Front() -eq $K; "  naik=$naik"; [W]::Click(512, 200); Start-Process charmap; foreach ($i in 1..20) { Start-Sleep 1; if ([W]::Front() -ne $K) { break } }; Depan; Tautan
Check 'Claude 2 muncul sendiri lalu diklik: tautan ke Claude 2' { $naik -and [W]::Front() -eq $K } 15; Depan; Get-Process charmap -ErrorAction SilentlyContinue | Stop-Process
OpenOne; Start-Sleep 4; [W]::Minimize($U); Start-Sleep 8; $naik = [W]::Front() -eq $K; "  naik=$naik"; Tautan
Check 'Claude 2 muncul sendiri lalu dibiarkan di depan: tautan ke Claude 2' { $naik -and [W]::Front() -eq $K } 15; Depan
OpenOne; Start-Sleep 4
# Tanda kutip di tautan tidak boleh berubah jadi perintah tambahan untuk Claude.
foreach ($isi in '"claude://claude.ai/new?a" --user-data-dir=C:\jahat "b"', '"claude://claude.ai/new?a\" --user-data-dir=C:\jahat \"b"') { [void][Diagnostics.Process]::Start($Exe, $isi); Start-Sleep 4 }
Check 'tautan jahat tidak bisa menambah perintah' { -not (Test-Path C:\jahat) -and -not (Procs | Where-Object { $_.CommandLine -match 'dir=C:\\jahat' }) }; Show
Check 'tetap satu proses per akun' { (Utama).Count -eq 1 -and (Kedua).Count -eq 1 } 30

Title 'tutup total, buka lagi (Claude 2 dulu)'
CloseAll; OpenTwo; Check 'Claude 2 jalan sendiri' { (Kedua).Count -eq 1 } 30; Start-Sleep 6
[W]::Minimize((Kedua)[0]); Tautan; Check 'tautan memunculkan Claude 2 yang diminimalkan, akun utama tidak ikut terbuka' { [W]::Front() -eq (Kedua)[0] -and (Utama).Count -eq 0 } 15
OpenMain; Check 'ikon Claude biasa membuka akun utama' { (Utama).Count -eq 1 } 30; Start-Sleep 8
OpenOne; Start-Sleep 6; Show   # Claude 1 harus memakai proses dan data yang sama dengan ikon Claude biasa
Check 'tombol taskbar tetap terpisah' { Terpisah } 15; Taskbar
Check 'dua app jalan setelah restart' { (Kedua).Count -eq 1 -and (Utama).Count -eq 1 } 15
Check 'data tiap akun tetap sama' { $ID1 -and $ID2 -and (Get-Content "$DataUtama\ant-did") -eq $ID1 -and (Get-Content "$Data\ant-did") -eq $ID2 }

Title 'tautan saat dua-duanya tertutup'
# Browser yang dibuka dari Claude 2 membawa CLAUDE_CONFIG_DIR akun kedua. Akun utama tidak boleh ikut memakainya.
CloseAll; $env:CLAUDE_CONFIG_DIR = "$env:USERPROFILE\.claude-2"; Tautan; $env:CLAUDE_CONFIG_DIR = $null
Check 'tautan membuka akun utama' { (Utama).Count -eq 1 -and (Kedua).Count -eq 0 } 40; Start-Sleep 2
Check 'setelan akun kedua tidak terbawa ke akun utama' { $e = [W]::Env((Utama)[0]); ($e -notcontains 'OPENFAIL') -and -not ($e -match '^CLAUDE_CONFIG_DIR=') }

Title 'berbagi setelan Claude Code'
CloseAll; Script2 $Skrip -ShareCode; OpenTwo; Check 'Claude 2 jalan (berbagi)' { (Kedua).Count -eq 1 } 30; Start-Sleep 2
Check 'CLAUDE_CONFIG_DIR tidak dipasang' { $e = [W]::Env((Kedua)[0]); ($e -notcontains 'OPENFAIL') -and -not ($e -match '^CLAUDE_CONFIG_DIR=') }

Title 'nama user berisi spasi dan tanda baca'
$asli = $env:USERPROFILE; $aneh = "C:\Budi & Ani's (100% ^ok!) $([char]0x141)$([char]0x6F22)"   # dua huruf terakhir tidak ada di huruf bawaan Windows Barat
New-Item -ItemType Directory -Force "$aneh\AppData\Roaming\Microsoft\Windows\Start Menu\Programs", "$aneh\AppData\Local", "$aneh\Desktop" | Out-Null   # tanpa AppData, app Claude sendiri gagal jalan
CloseAll; $env:USERPROFILE = $aneh; Script2 $Skrip; Start-Process "$aneh\Claude2\claude2.exe" 2; $env:USERPROFILE = $asli
Check 'dua ikon ada di Desktop itu' { @(Get-ChildItem -LiteralPath "$aneh\Desktop" -Filter 'Claude ?.lnk').Count -eq 2 }
Check 'folder data benar' { @(Procs | Where-Object { $_.CommandLine.Contains("$aneh\Claude2\claude2-data") }).Count -eq 1 } 30; Show
Check 'CLAUDE_CONFIG_DIR benar' { $p = @(Procs)[0]; [W]::Env([int]$p.ProcessId) -contains "CLAUDE_CONFIG_DIR=$aneh\.claude-2" }
Check 'data tertulis di folder itu' { Test-Path -LiteralPath "$aneh\Claude2\claude2-data\Local State" } 40; Start-Sleep 5; Shot '4-nama-aneh'
Tautan; Check 'tautan masuk ke Claude 2 juga' { [W]::Front() -eq [int]@(Procs)[0].ProcessId -and @(Procs).Count -eq 1 } 15; Depan

Title 'program bantu diblokir Windows'
# Tiruan Smart App Control: berkas di folder ini boleh dibuat, tapi tidak boleh dijalankan.
CloseAll; Get-Process claude2 -ErrorAction SilentlyContinue | Stop-Process -Force
icacls $Rumah /deny "$($env:USERNAME):(OI)(IO)(X)" | Out-Null
Script2 $Skrip; OpenTwo; Check 'Claude 2 tetap bisa dibuka' { (Kedua).Count -eq 1 } 40
OpenOne; Check 'Claude 1 tetap bisa dibuka' { (Utama).Count -eq 1 } 40
icacls $Rumah /remove:d $env:USERNAME | Out-Null; CloseAll; Script2 $Skrip | Out-Null

Title 'copot'
OpenMain; Check 'app utama jalan' { (Utama).Count -eq 1 } 40; Start-Sleep 5
Invoke-Expression ($cmd -replace '"irm (\S+) \| iex"', '"& ([scriptblock]::Create((irm $1))) -Action Uninstall"')   # sama dengan perintah di README
Check 'shortcut hilang' { -not (Test-Path "$Desktop\Claude [12].lnk") -and -not (Test-Path $LnkStart) }
Check 'program bantu dan ikon hilang' { -not (Test-Path "$Rumah\*.*") -and -not (Get-Process claude2 -ErrorAction SilentlyContinue) }
Check 'pendaftaran tautan hilang' { -not (Test-Path HKCU:\Software\Claude2) -and -not (Test-Path HKCU:\Software\Classes\Claude2.Tautan) }
Tautan; Check 'tautan kembali ke Claude biasa' { [W]::Front() -eq (Utama)[0] } 15; Depan; Shot '5-setelah-copot'
Check 'data akun kedua tidak dihapus' { Test-Path "$Data\Local State" }
CloseAll
}

Copy-Item "$Data\logs\main.log" out -ErrorAction SilentlyContinue

"`nHASIL: $($script:Ok) lulus, $($script:Bad) gagal"
exit [int]($script:Bad -gt 0)
