# Claude 2 untuk Windows: buka app Claude resmi dengan dua akun.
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
$Exe = Join-Path $HomeDir 'claude2.exe'
$Desktop = [Environment]::GetFolderPath('Desktop')

# Program kecil yang dirakit di komputer ini saat pemasangan (tanpa unduhan). Tugasnya:
# membuka Claude 1 atau 2, memberi Claude 2 tombol taskbar sendiri, dan meneruskan
# tautan claude:// (misalnya dari login di browser) ke akun yang terakhir dipakai.
$Source = @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Claude 1 atau 2")]

[StructLayout(LayoutKind.Sequential)]
struct Kunci { public Guid Grup; public int Nomor; }

[StructLayout(LayoutKind.Explicit, Size = 24)]
struct Nilai { [FieldOffset(0)] public short Jenis; [FieldOffset(8)] public IntPtr Teks; }

struct Titik { public int X, Y; }
struct Kotak { public int Kiri, Atas, Kanan, Bawah; }

[ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPropertyStore
{
    void GetCount(out int jumlah);
    void GetAt(int urutan, out Kunci kunci);
    void GetValue(ref Kunci kunci, out Nilai nilai);
    void SetValue(ref Kunci kunci, ref Nilai nilai);
    void Commit();
}

static class Claude2
{
    const bool Bersama = false;
    const string IdTaskbar = "Claude2.Akun", ProgId = "Claude2.Tautan", NamaPenerus = "Claude 1 atau 2";
    const string TautanUji = "claude://claude.ai/new?claude2";
    static readonly string Exe = Assembly.GetExecutingAssembly().Location, Folder = Path.GetDirectoryName(Exe);
    static readonly string Data = Folder + @"\claude2-data", Ikon = Folder + @"\ikon2.ico,0";

    [STAThread]
    static int Main(string[] arg)
    {
        string a = arg.Length == 1 ? arg[0] : "";
        switch (a)
        {
            case "1": return Buka(1, null);
            case "2":
                if (Buka(2, null) != 0) return 1;
                try { Daftar(false); } catch (Exception) { }
                return Jaga();
            case "jaga": return Jaga();
            case "daftar": try { return Daftar(true) ? Terpilih() : 4; } catch (Exception) { return -1; }
            case "pilih": return Pilih();
            case "cek": return Terpilih();
        }
        return a.StartsWith("claude:", StringComparison.OrdinalIgnoreCase) ? Teruskan(a) : 1;
    }

    static int Buka(int akun, string tautan)
    {
        string isi = akun == 2 ? "\"--user-data-dir=" + Data + "\"" : "";
        if (tautan != null) isi += " \"" + tautan + "\"";   // harus paling belakang
        string setelan = Environment.ExpandEnvironmentVariables(@"%USERPROFILE%\.claude-2");
        if (akun == 2 && !Bersama) Environment.SetEnvironmentVariable("CLAUDE_CONFIG_DIR", setelan);
        // Browser yang dibuka dari Claude 2 mewarisi setelan itu, dan tautan dari sana bisa menurunkannya ke akun utama.
        else if (Environment.GetEnvironmentVariable("CLAUDE_CONFIG_DIR") == setelan) Environment.SetEnvironmentVariable("CLAUDE_CONFIG_DIR", null);
        // Claude versi lama tidak memunculkan lagi jendelanya kalau sedang diminimalkan.
        foreach (var j in Jendela()) if (j.Value == akun && IsIconic(j.Key)) { ShowWindow(j.Key, 9); SetForegroundWindow(j.Key); break; }
        // Perintah resmi paket Claude, lalu instalan .exe lama.
        foreach (string exe in new[] { @"%LOCALAPPDATA%\Microsoft\WindowsApps\claude-desktop.exe", @"%LOCALAPPDATA%\AnthropicClaude\claude.exe" })
        {
            try { Process.Start(new ProcessStartInfo(Environment.ExpandEnvironmentVariables(exe), isi) { UseShellExecute = false }); return 0; }
            catch (Win32Exception) { }
        }
        MessageBox.Show("App Claude belum bisa dibuka. Kalau baru di-update, tunggu sebentar lalu coba lagi. Kalau belum ada, pasang dari https://claude.com/download", "Claude " + akun);
        return 1;
    }

    // ---- Jendela ----

    const string Catatan = @"HKEY_CURRENT_USER\Software\Claude2";
    static readonly HashSet<IntPtr> sudah = new HashSet<IntPtr>();
    static IntPtr depan;                 // jendela yang sedang di depan, milik app apa pun
    static int akunDepan, lama, akhir;   // akunnya, sudah berapa detik di depan, dan akun yang terakhir dicatat

    // Berjalan selama Claude 2 terbuka, dan berhenti sendiri semenit setelah Claude 2 ditutup.
    static int Jaga()
    {
        Mutex kunci;
        try { kunci = new Mutex(false, "Claude2.Jaga"); }
        catch (UnauthorizedAccessException) { return 0; }   // sudah ada penjaga yang dijalankan sebagai admin
        // Cukup satu penjaga. Kalau sudah ada, tunggu sampai jendela Claude 2 muncul, karena sebelum itu
        // penjaga yang lama masih bisa berhenti.
        try { for (int i = 0; !kunci.WaitOne(1000); i++) if (i > 70 || Jendela().ContainsValue(2)) return 0; }
        catch (AbandonedMutexException) { }
        Kait kait = delegate(IntPtr k, int kejadian, IntPtr h, int o, int c, int t, int w) { Maju(h); };
        SetWinEventHook(3, 3, IntPtr.Zero, kait, 0, 0, 0);   // tiap jendela lain maju ke depan
        Maju(GetForegroundWindow());
        int kosong = 0;
        var detik = new System.Windows.Forms.Timer { Interval = 1000 };
        detik.Tick += delegate
        {
            kosong++;
            foreach (var j in Jendela()) if (j.Value == 2) { kosong = 0; Tandai(j.Key); }
            if (kosong > 60) Application.Exit();
            IntPtr f = GetForegroundWindow();
            if (f != IntPtr.Zero) Maju(f);
            if (++lama == 6) Catat();
        };
        detik.Start();
        Application.Run();
        GC.KeepAlive(kait);
        GC.KeepAlive(kunci);
        return 0;
    }

    // Kalau jendela Claude diminimalkan atau ditutup, Windows sendiri yang memajukan jendela di belakangnya.
    // Itu belum tentu pilihan pemakai, jadi baru dicatat kalau jendela itu diklik atau 5 detik di depan.
    static void Maju(IntPtr h)
    {
        if (h == depan) return;
        bool hilang = IsIconic(depan) || !IsWindowVisible(depan), sendiri = akunDepan != 0 && hilang;
        if (!hilang && KursorDi(depan)) Catat();
        depan = h; akunDepan = Akun(h); lama = 0;
        if (akunDepan == 2) Tandai(h);
        if (!sendiri) Catat();
    }

    static bool KursorDi(IntPtr h)
    {
        Titik t; Kotak k;
        return GetCursorPos(out t) && GetWindowRect(h, out k) && t.X >= k.Kiri && t.X < k.Kanan && t.Y >= k.Atas && t.Y < k.Bawah;
    }

    static void Catat()
    {
        if (akunDepan == 0 || akunDepan == akhir) return;
        akhir = akunDepan;
        Registry.SetValue(Catatan, "Akhir", akhir);
    }

    static void Tandai(IntPtr h)
    {
        if (!IsWindowVisible(h)) return;
        IPropertyStore s;
        if (!sudah.Contains(h) && SHGetPropertyStoreForWindow(h, ref IidProperti, out s) == 0)
        {
            try
            {
                Isi(s, 5, null);        // dilepas dulu, supaya ikon baru terpakai walaupun ID-nya sudah sama
                Isi(s, 2, "\"" + Exe + "\" 2");
                Isi(s, 4, "Claude 2");
                Isi(s, 3, Ikon);
                Isi(s, 5, IdTaskbar);   // terakhir, karena taskbar diperbarui saat ID diisi
                sudah.Add(h);
            }
            catch (Exception) { return; }   // jendelanya keburu ditutup, atau dibuka sebagai admin
            finally { Marshal.ReleaseComObject(s); }
        }
        var judul = new StringBuilder(16);
        GetWindowText(h, judul, judul.Capacity);
        if (judul.ToString() == "Claude") SetWindowText(h, "Claude 2");
    }

    static void Isi(IPropertyStore s, int nomor, string teks)
    {
        var k = new Kunci { Grup = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Nomor = nomor };
        var n = new Nilai { Jenis = (short)(teks == null ? 0 : 31), Teks = Marshal.StringToCoTaskMemUni(teks) };
        try { s.SetValue(ref k, ref n); } finally { Marshal.FreeCoTaskMem(n.Teks); }
    }

    static Dictionary<IntPtr, int> Jendela()
    {
        var hasil = new Dictionary<IntPtr, int>();
        EnumWindows(delegate(IntPtr h, IntPtr l) { int a = Akun(h); if (a != 0) hasil[h] = a; return true; }, IntPtr.Zero);
        return hasil;
    }

    // 0 = bukan jendela app Claude, 1 = akun utama, 2 = akun kedua.
    static int Akun(IntPtr h)
    {
        var kelas = new StringBuilder(64);
        GetClassName(h, kelas, kelas.Capacity);
        if (kelas.ToString() != "Chrome_WidgetWin_1") return 0;
        int pid, n = 1024;
        GetWindowThreadProcessId(h, out pid);
        IntPtr p = OpenProcess(0x1000, false, pid);
        if (p == IntPtr.Zero) return 0;
        IntPtr b = IntPtr.Zero;
        try
        {
            var jalur = new StringBuilder(n);
            if (!QueryFullProcessImageName(p, 0, jalur, ref n) || !jalur.ToString().EndsWith(@"\claude.exe", StringComparison.OrdinalIgnoreCase)) return 0;
            b = Marshal.AllocHGlobal(65600);
            if (NtQueryInformationProcess(p, 60, b, 65600, out n) != 0) return 1;   // 60 = baris perintah
            string perintah = Marshal.PtrToStringUni(Marshal.ReadIntPtr(b, IntPtr.Size), (ushort)Marshal.ReadInt16(b) / 2);
            return perintah.IndexOf(Data, StringComparison.OrdinalIgnoreCase) >= 0 ? 2 : 1;
        }
        finally { Marshal.FreeHGlobal(b); CloseHandle(p); }
    }

    // ---- Tautan claude:// ----

    static int Teruskan(string tautan)
    {
        if (tautan.StartsWith(TautanUji)) return 0;
        // Halaman web mana pun bisa mengirim tautan ini. Tanda kutip, spasi, dan sejenisnya
        // diubah jadi %XX, supaya tidak bisa menambah perintah lain untuk Claude.
        tautan = Regex.Replace(tautan, @"[^A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+", delegate(Match m)
        {
            var s = new StringBuilder();
            foreach (byte x in Encoding.UTF8.GetBytes(m.Value)) s.Append('%').Append(x.ToString("X2"));
            return s.ToString();
        });
        // Kalau dua-duanya terbuka, ke yang terakhir dipakai. Kalau dua-duanya tertutup, ke akun utama.
        var jalan = Jendela();
        bool satu = jalan.ContainsValue(1), dua = jalan.ContainsValue(2);
        if (satu && dua) dua = 2.Equals(Registry.GetValue(Catatan, "Akhir", 2));
        return Buka(dua ? 2 : 1, tautan);
    }

    static bool Daftar(bool baru)
    {
        int n = 0;
        if (GetCurrentPackageFullName(ref n, null) != 15700) return false;   // di dalam app Claude, registry-nya terpisah
        string perintah = "\"" + Exe + "\" \"%1\"", kelas = @"Software\Classes\" + ProgId, info = @"Software\Claude2\Capabilities";
        baru |= Tulis(kelas, "", "URL:claude");
        baru |= Tulis(kelas, "URL Protocol", "");
        baru |= Tulis(kelas + @"\shell\open\command", "", perintah);
        baru |= Tulis(kelas + @"\Application", "ApplicationName", NamaPenerus);
        baru |= Tulis(kelas + @"\Application", "ApplicationIcon", Ikon);
        baru |= Tulis(info, "ApplicationName", NamaPenerus);
        baru |= Tulis(info, "ApplicationDescription", "Meneruskan tautan ke akun Claude yang terakhir dipakai");
        baru |= Tulis(info, "ApplicationIcon", Ikon);
        baru |= Tulis(info + @"\URLAssociations", "claude", ProgId);
        baru |= Tulis(@"Software\RegisteredApplications", "Claude 2", info);
        using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Classes\claude\shell\open\command"))
            if (k == null) baru |= Tulis(@"Software\Classes\claude\shell\open\command", "", perintah);
        if (!baru) return true;
        SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
        // Ikon di Desktop diberi ID yang sama dengan jendelanya, lalu disalin ke Start. Kalau gagal, Claude 2 tetap jalan.
        try
        {
            string ikon = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory) + @"\Claude 2.lnk";
            IPropertyStore s;
            if (!File.Exists(ikon) || SHGetPropertyStoreFromParsingName(ikon, IntPtr.Zero, 2, ref IidProperti, out s) != 0) return true;
            Isi(s, 5, IdTaskbar);
            s.Commit();
            Marshal.ReleaseComObject(s);
            File.Copy(ikon, Environment.GetFolderPath(Environment.SpecialFolder.Programs) + @"\Claude 2.lnk", true);
        }
        catch (Exception) { }
        return true;
    }

    static bool Tulis(string kunci, string nama, string nilai)
    {
        using (var k = Registry.CurrentUser.CreateSubKey(kunci))
        {
            if ((k.GetValue(nama) as string) == nilai) return false;
            k.SetValue(nama, nilai);
            return true;
        }
    }

    static string Pembuka()
    {
        int n = 260;
        var s = new StringBuilder(n);
        AssocQueryString(0x1000, 20, "claude", null, s, ref n);
        return s.ToString();
    }

    // 0 = program ini, 2 = app lain, 3 = belum ada yang dipilih, jadi Windows akan bertanya.
    static int Terpilih() { string p = Pembuka(); return p == ProgId ? 0 : p == "Undecided" ? 3 : 2; }

    // Windows tidak mengizinkan program menunjuk dirinya sendiri, jadi pemakai yang memilih.
    static int Pilih()
    {
        if (Terpilih() != 3)
        {
            // Dulu pernah memilih app lain untuk tautan ini. Pilihan itu dihapus, supaya Windows bertanya lagi.
            try
            {
                using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\Shell\Associations\UrlAssociations\claude", true))
                    if (k != null) k.DeleteSubKey("UserChoice", false);
            }
            catch (Exception) { }
            SHChangeNotify(0x08000000, 0x1000, IntPtr.Zero, IntPtr.Zero);
        }
        bool ditanya = Terpilih() == 3;
        Process.Start(ditanya ? TautanUji : "ms-settings:defaultapps?registeredAppUser=Claude%202");
        for (int i = 0; i < 240 && Terpilih() != 0; i++)
        {
            Thread.Sleep(500);
            // Sudah memilih app lain, atau jendelanya ditutup tanpa memilih.
            if (ditanya && (Terpilih() != 3 || i > 10 && Process.GetProcessesByName("OpenWith").Length == 0)) break;
        }
        return Terpilih();
    }

    // ---- Fungsi Windows ----

    static Guid IidProperti = typeof(IPropertyStore).GUID;
    delegate void Kait(IntPtr kait, int kejadian, IntPtr h, int objek, int anak, int utas, int waktu);
    delegate bool Tiap(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(int awal, int akhir, IntPtr modul, Kait kait, int pid, int utas, int opsi);
    [DllImport("user32.dll")] static extern bool EnumWindows(Tiap tiap, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cara);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out Titik t);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Kotak k);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SetWindowText(IntPtr h, string s);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int akses, bool turun, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr p, int opsi, StringBuilder s, ref int n);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetCurrentPackageFullName(ref int n, StringBuilder s);
    [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr p, int jenis, IntPtr b, int besar, out int n);
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IPropertyStore s);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern int SHGetPropertyStoreFromParsingName(string jalur, IntPtr bc, int opsi, ref Guid iid, out IPropertyStore s);
    [DllImport("shell32.dll")] static extern void SHChangeNotify(int kejadian, int opsi, IntPtr a, IntPtr b);
    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] static extern int AssocQueryString(int opsi, int apa, string a, string b, StringBuilder s, ref int n);
}
'@

function Find-Claude {
    # Perintah resmi paket Claude, lalu instalan .exe lama. Lokasi keduanya tetap walau app di-update.
    foreach ($exe in '%LOCALAPPDATA%\Microsoft\WindowsApps\claude-desktop.exe', '%LOCALAPPDATA%\AnthropicClaude\claude.exe') {
        $path = [Environment]::ExpandEnvironmentVariables($exe)
        if (Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue) { return $exe }
    }
}

function Get-ClaudeLogo {
    # Logo diambil dari app Claude di komputer ini, jadi tidak perlu disimpan di repo.
    Add-Type -AssemblyName System.Drawing, WindowsBase, PresentationCore
    Add-Type -Namespace Claude2 -Name Ikon -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int PrivateExtractIcons(string berkas, int nomor, int lebar, int tinggi, IntPtr[] ikon, int[] id, int jumlah, int opsi);'
    $dir = (Get-AppxPackage -Name Claude | Select-Object -First 1).InstallLocation
    if (-not $dir) { $dir = "$env:LOCALAPPDATA\AnthropicClaude" }
    $app = Get-ChildItem -LiteralPath $dir -Filter claude.exe -Recurse -Depth 1 | Sort-Object Length | Select-Object -Last 1
    $h = New-Object IntPtr[] 1
    if ([Claude2.Ikon]::PrivateExtractIcons($app.FullName, 0, 256, 256, $h, (New-Object int[] 1), 1, 0) -ne 1) { throw 'Ikon app Claude tidak ditemukan.' }
    # Lewat WPF, karena System.Drawing membuang bagian transparan ikon.
    $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($h[0], [System.Windows.Int32Rect]::Empty, [System.Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
    $png = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $png.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($src))
    $ms = New-Object System.IO.MemoryStream
    $png.Save($ms)
    [System.Drawing.Image]::FromStream($ms)
}

function Write-Icon([string]$Number, [System.Drawing.Image]$Logo) {
    # Dengan $Logo: logo itu versi biru. Tanpa $Logo: angka di kotak biru.
    $sizes = 256, 64, 48, 32, 24, 16
    $m = New-Object System.Drawing.Imaging.ColorMatrix   # merah dan biru ditukar, jadi oranye Claude menjadi biru
    $m.Matrix00 = 0; $m.Matrix02 = 1; $m.Matrix20 = 1; $m.Matrix22 = 0
    $blue = New-Object System.Drawing.Imaging.ImageAttributes
    $blue.SetColorMatrix($m)
    $blue.SetWrapMode('TileFlipXY')
    $images = foreach ($n in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap $n, $n
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        if ($Logo) {
            $g.InterpolationMode = 'HighQualityBicubic'
            $g.PixelOffsetMode = 'HighQuality'
            $g.DrawImage($Logo, (New-Object System.Drawing.Rectangle 0, 0, $n, $n), 0, 0, $Logo.Width, $Logo.Height, 'Pixel', $blue)
        } else {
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
        }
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
    [System.IO.File]::WriteAllBytes("$HomeDir\ikon$Number.ico", $out.ToArray())
    # Nama lama tetap diisi kalau ada, karena shortcut yang sudah di-pin di taskbar masih memakainya.
    if (Test-Path "$HomeDir\claude$Number.ico") { Copy-Item "$HomeDir\ikon$Number.ico" "$HomeDir\claude$Number.ico" }
}

function Build-Helper {
    $p = New-Object System.CodeDom.Compiler.CompilerParameters
    $p.GenerateExecutable = $true
    $p.OutputAssembly = $Exe
    $p.CompilerOptions = '/target:winexe /optimize+'
    if (Test-Path "$HomeDir\ikon2.ico") { $p.CompilerOptions += " /win32icon:`"$HomeDir\ikon2.ico`"" }
    [void]$p.ReferencedAssemblies.AddRange(@('System.dll', 'System.Core.dll', 'System.Windows.Forms.dll'))
    $code = if ($ShareCode) { $Source.Replace('Bersama = false', 'Bersama = true') } else { $Source }
    $r = (New-Object Microsoft.CSharp.CSharpCodeProvider).CompileAssemblyFromSource($p, $code)
    if ($r.Errors.HasErrors) { throw ($r.Errors | Where-Object { -not $_.IsWarning } | Select-Object -First 1) }
}

function Invoke-Helper([string]$Mode, [int]$Seconds) {
    $p = [System.Diagnostics.Process]::Start($Exe, $Mode)
    if ($p.WaitForExit($Seconds * 1000)) { $p.ExitCode } else { -1 }
}

function Stop-Helper {
    foreach ($p in @(Get-Process claude2 -ErrorAction SilentlyContinue)) {
        # Path kosong kalau program bantunya dijalankan sebagai admin, atau skrip ini jalan di PowerShell (x86).
        try { if (-not $p.Path -or $p.Path -eq $Exe) { $p.Kill(); [void]$p.WaitForExit(5000) } } catch { }
    }
    # Yang tidak bisa dihentikan tetap bisa diganti namanya, jadi versi barunya bisa ditulis.
    Remove-Item "$Exe.old" -ErrorAction SilentlyContinue
    if (Test-Path $Exe) { Move-Item $Exe "$Exe.old" -Force -ErrorAction SilentlyContinue }
}

function Remove-Helper {
    Stop-Helper
    Remove-Item (Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude 2.lnk'), $Exe, "$Exe.old" -ErrorAction SilentlyContinue
    $reg = 'HKCU:\Software'
    $cmd = (Get-ItemProperty "$reg\Classes\claude\shell\open\command" -ErrorAction SilentlyContinue).'(default)'
    if ($cmd -and $cmd.Contains($Exe)) { Remove-Item "$reg\Classes\claude\shell" -Recurse }
    Remove-Item "$reg\Classes\Claude2.Tautan", "$reg\Claude2" -Recurse -ErrorAction SilentlyContinue
    Remove-ItemProperty "$reg\RegisteredApplications" 'Claude 2' -ErrorAction SilentlyContinue
}

function Install-Shortcut([string]$Number, [string]$Target, [string]$Arguments) {
    # WScript.Shell tidak bisa menyimpan ke folder bernama huruf asing, jadi disimpan di ProgramData dulu.
    $tmp = "$env:ProgramData\claude2-$PID.lnk"
    $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut($tmp)
    $lnk.TargetPath = $Target
    $lnk.Arguments = $Arguments
    $lnk.WorkingDirectory = '%USERPROFILE%'
    $lnk.WindowStyle = $(if ($Target -like '*cmd.exe') { 7 } else { 1 })
    if (Test-Path "$HomeDir\ikon$Number.ico") { $lnk.IconLocation = "%USERPROFILE%\Claude2\ikon$Number.ico,0" }
    $lnk.Save()
    Copy-Item $tmp "$Desktop\Claude $Number.lnk" -Force
    Remove-Item $tmp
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
        Stop-Helper
        $logo = $null
        try { $logo = Get-ClaudeLogo } catch { Write-Output "Catatan: logo Claude tidak terbaca, jadi Claude 2 memakai ikon angka 2. $_" }
        foreach ($n in 1, 2) { try { Write-Icon $n $(if ($n -eq 2) { $logo }) } catch { Write-Output "Catatan: ikon khusus gagal dibuat, pakai ikon bawaan. $_" } }

        foreach ($n in 1, 2) { Install-Shortcut $n '%USERPROFILE%\Claude2\claude2.exe' $n }
        $status = -1
        try { Build-Helper; $status = Invoke-Helper 'daftar' 30 } catch { Write-Output "  $_" }
        if ($status -lt 0) {
            # Misalnya diblokir Smart App Control. Dua akun tetap jalan lewat cmd, seperti versi pertama.
            Write-Output 'Catatan: program bantu tidak bisa jalan di sini. Claude 2 tetap bisa dipakai, tapi ikonnya di taskbar digabung dan login lewat browser lari ke Claude biasa.'
            Remove-Helper
            # %...% dibiarkan apa adanya: cmd yang mengisinya saat shortcut diklik.
            $cmd = Join-Path $env:SystemRoot 'System32\cmd.exe'
            $start = 'start "" "' + $claude + '"'
            $set = if ($ShareCode) { '' } else { 'set "CLAUDE_CONFIG_DIR=%USERPROFILE%\.claude-2"& ' }
            Install-Shortcut 1 $cmd ('/d /s /c "' + $start + '"')
            Install-Shortcut 2 $cmd ('/d /s /c "' + $set + $start + ' "--user-data-dir=%USERPROFILE%\Claude2\claude2-data""')
        }
        foreach ($n in 1, 2) { Write-Output "OK: $Desktop\Claude $n.lnk" }
        # Kalau Claude 2 sedang terbuka, tombol taskbar-nya langsung terpisah.
        if ($status -in 0, 2, 3) { Start-Process $Exe 'jaga' }
        if ($status -in 2, 3) {
            Write-Output ''
            Write-Output 'Satu langkah lagi, supaya login lewat browser kembali ke Claude yang benar.'
            Write-Output 'Di jendela Windows yang muncul, klik "Claude 1 atau 2", lalu klik Always (Selalu) atau OK.'
            $status = [Math]::Abs((Invoke-Helper 'pilih' 150))
        }
        if ($status -eq 0) { Write-Output 'OK: tautan login masuk ke Claude yang terakhir dipakai.' }
        elseif ($status -eq 3) { Write-Output 'Catatan: belum ada yang dipilih. Nanti Windows bertanya lagi saat ada tautan login: pilih "Claude 1 atau 2", lalu Always (Selalu).' }
        elseif ($status -eq 4) { Write-Output 'Catatan: buka Claude 2 dari Desktop. Kalau nanti Windows bertanya aplikasi untuk tautan login, pilih "Claude 1 atau 2", lalu Always (Selalu).' }
        elseif ($status -gt 0) { Write-Output 'Catatan: login lewat browser masih lari ke Claude biasa. Jalankan perintah ini sekali lagi, lalu pilih "Claude 1 atau 2" dan Always (Selalu).' }
    }
    'Doctor' {
        $pkg = Get-AppxPackage -Name Claude
        # Proses anak punya --type=, jadi tidak dihitung.
        $main = @(Get-CimInstance Win32_Process -Filter "Name = 'Claude.exe'" | Where-Object {
            $_.CommandLine -and $_.CommandLine.Contains($DataDir) -and -not $_.CommandLine.Contains('--type=')
        })
        $claude = Find-Claude
        $status = try { Invoke-Helper 'cek' 10 } catch { -1 }
        Write-Output "Versi Windows: $([Environment]::OSVersion.Version)"
        Write-Output "Versi Claude: $(if ($pkg) { $pkg.Version } else { 'bukan paket MSIX' })"
        Write-Output "Lokasi Claude: $(if ($claude) { $claude } else { 'tidak ketemu' })"
        Write-Output "Launcher: $(@(Get-ChildItem "$Desktop\Claude [12].lnk").Count) dari 2"
        Write-Output "Folder data: $(if (Test-Path -LiteralPath $DataDir) { 'ada' } else { 'belum ada' })"
        Write-Output "Proses Claude 2: $($main.Count)"
        Write-Output "Program bantu: $(if ($status -eq -1) { 'tidak jalan' } else { "bisa jalan, $(@(Get-Process claude2 -ErrorAction SilentlyContinue).Count) aktif" })"
        Write-Output "Tautan login: $(if ($status -eq 0) { 'ke Claude yang terakhir dipakai' } elseif ($status -eq 3) { 'belum dipilih' } else { 'ke Claude biasa' })"
    }
    'Uninstall' {
        Remove-Helper
        Remove-Item "$Desktop\Claude [12].lnk", "$HomeDir\claude[12].ico", "$HomeDir\ikon[12].ico" -ErrorAction SilentlyContinue
        Write-Output 'OK: launcher dihapus. Data akun kedua masih ada di:'
        Write-Output "  $DataDir"
        Write-Output "  $CodeDir"
    }
}
