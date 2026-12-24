# Claude 2

Buka app desktop Claude dengan dua akun sekaligus, tiap akun di jendela sendiri. Untuk macOS dan Windows.

- Yang dibuka tetap app Claude resmi, tidak disalin dan tidak diubah.
- Akun kedua punya folder data sendiri, jadi akun utamamu tidak tersentuh.
- Dua akunmu pakai email yang sama? Tidak perlu ini. Klik inisial di kiri bawah app, lalu ganti akun di situ.
- Proyek ini tidak resmi dan tidak berafiliasi dengan Anthropic.

## Pasang

App Claude harus sudah terpasang dari https://claude.com/download.

### macOS

1. Tekan Cmd+Spasi, ketik `Terminal`, lalu Enter.
2. Tempel baris ini, lalu Enter:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/GregahSeira/Claude-Dekstop-App-Clone/HEAD/mac/claude2.sh | bash -s install
   ```

3. Berhasil kalau muncul `OK:` dan Finder menampilkan `Claude 1` dan `Claude 2`. Tarik dua-duanya ke Dock.

Muncul "Mungkin malware, Tempel diblokir" ("Possible malware, Paste blocked")? macOS menampilkannya untuk teks apa pun dari browser kalau Terminal jarang dipakai. Pastikan barisnya sama persis dengan yang di atas, lalu klik **Tetap Tempel** (**Paste Anyway**).

### Windows

1. Tekan tombol Windows, ketik `PowerShell`, lalu Enter.
2. Tempel baris ini, lalu Enter:

   ```powershell
   powershell -ExecutionPolicy Bypass -c "irm https://raw.githubusercontent.com/GregahSeira/Claude-Dekstop-App-Clone/HEAD/win/claude2.ps1 | iex"
   ```

3. Kalau Windows bertanya aplikasi untuk membuka tautan `claude`, klik **Claude 1 atau 2**, lalu **Always** (**Selalu**) atau **OK**. Tanpa ini, login lewat browser lari ke Claude biasa.
4. Berhasil kalau muncul `OK:`. Di Desktop ada ikon `Claude 1` dan `Claude 2`.

Salah pilih di langkah 3, atau masih pakai versi lama? Jalankan perintah yang sama sekali lagi. Login dan datamu tetap ada.

## Pakai

- `Claude 1` membuka akun utama, `Claude 2` membuka akun kedua. Klik lagi kapan saja untuk pindah akun.
- **Windows:** Claude 2 punya tombol sendiri di taskbar, bergambar logo Claude warna biru. Tautan dari browser masuk ke Claude yang terakhir kamu pakai. Kalau Claude 2 tertutup, tautan masuk ke akun utama.
- **macOS:** biasakan buka `Claude 1` dulu. Ikon Claude biasa dan tautan dari browser bisa mengikuti akun yang lebih dulu dibuka.
- Pintasan keyboard Claude ikut akun yang lebih dulu dibuka.

## Login akun kedua

### Windows

1. Buka `Claude 2`, klik **Get started**, lalu login seperti biasa.
2. Saat browser menawarkan membuka **Claude 1 atau 2**, klik **Open** (**Buka**). Kamu kembali ke Claude 2.

Malah masuk ke akun utama? Klik jendela Claude 2 sekali, lalu klik tautannya lagi.

### macOS

1. Buka `Claude 2`, klik **Get started**.
2. Ketik email akun kedua, klik **Continue with email**. Jangan pakai tombol Google, walaupun biasanya kamu masuk lewat Google.
3. Buka email dari Claude di HP, ketuk tautannya, lalu ketik kode yang muncul ke jendela Claude 2.

Emailnya cuma bisa dibuka di komputer yang sama? Batalkan saat browser menawarkan membuka Claude, lalu klik **Sign in with a code**.

Akun kantor yang wajib SSO: pakai sebagai akun utama, dan tutup Claude 2 dulu saat login.

### Setelah login

Cek sekali:

- Klik inisial di kiri bawah. Email yang tampil harus beda di tiap jendela.
- Di tab Code milik Claude 2, ketik `/status`. Emailnya harus email akun kedua.

## Yang perlu kamu tahu

- **Ikon di Dock** Mac sama untuk dua akun. Kalau ragu, klik inisial di kiri bawah untuk melihat emailnya.
- **Program bantu di Windows** (`claude2.exe`) dirakit di komputermu saat pemasangan, bukan diunduh. Tugasnya memisahkan tombol taskbar dan mengarahkan tautan. Kalau Windows atau antivirus memblokirnya, jalankan perintah pemasangan sekali lagi. Dua akun tetap bisa dipakai, tapi dua hal itu tidak jalan, jadi login-nya pakai langkah macOS di atas.
- **Claude tertutup sendiri** biasanya karena update. Di Windows, tinggal buka lagi. Di Mac, tutup juga akun satunya dengan Cmd+Q, tunggu 30 detik, lalu buka lagi dua-duanya.
- **Konektor** untuk akun kedua: sambungkan di https://claude.ai/customize/connectors lewat browser yang login dengan akun kedua. Hasilnya ikut muncul di Claude 2.
- **Skill, plugin, dan `CLAUDE.md`** di folder `~/.claude` tidak ikut ke Claude 2, karena setelan Claude Code-nya terpisah.
- **Folder `~/Claude`** (file proyek dan tugas terjadwal) dipakai bersama.
- **Cowork** di Claude 2 belum teruji. Kalau muncul "Virtualization is not available", tutup akun satunya dulu.
- Ini memisahkan login, bukan mengunci. Siapa pun yang memakai komputermu bisa membuka dua-duanya.

## Copot

macOS, tempel di Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/GregahSeira/Claude-Dekstop-App-Clone/HEAD/mac/claude2.sh | bash -s uninstall
```

Windows, tempel di PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -c "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/GregahSeira/Claude-Dekstop-App-Clone/HEAD/win/claude2.ps1))) -Action Uninstall"
```

Setelah itu Windows bisa bertanya lagi soal tautan `claude`. Pilih **Claude**, lalu **Always** (**Selalu**).

Data akun kedua tidak ikut terhapus. Mau dihapus juga?

- macOS: pastikan Claude 2 sudah ditutup dengan Cmd+Q, lalu tempel ini di Terminal:

  ```bash
  rm -rf "$HOME/Library/Application Support/Claude-2" "$HOME/.claude-2"
  ```

- Windows: buka `Claude 2`, klik **☰ > File > Exit**, lalu buka File Explorer, tempel `%USERPROFILE%` di kolom alamat, lalu hapus folder `Claude2` dan `.claude-2`. Kalau ditolak karena masih dipakai, restart komputer lalu coba lagi.
