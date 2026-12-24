# Claude 2

Buka app desktop Claude dengan dua akun sekaligus, tiap akun di jendela sendiri. Untuk macOS dan Windows.

- Isinya cuma launcher. Yang dibuka tetap app Claude resmi, tidak disalin dan tidak diubah.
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

3. Berhasil kalau muncul `OK:`. Di Desktop ada ikon `Claude 1` dan `Claude 2`.

## Pakai

- `Claude 1` membuka akun utama, `Claude 2` membuka akun kedua. Klik lagi kapan saja untuk pindah akun.
- Biasakan buka `Claude 1` dulu. Ikon Claude biasa, tautan dari browser, dan pintasan keyboard Claude bisa mengikuti akun yang lebih dulu dibuka.

## Login akun kedua

1. Buka `Claude 2`, klik **Get started**.
2. Ketik email akun kedua, klik **Continue with email**. Jangan pakai tombol Google, walaupun biasanya kamu masuk lewat Google.
3. Buka email dari Claude di HP, ketuk tautannya, lalu ketik kode yang muncul ke jendela Claude 2.

Emailnya cuma bisa dibuka di komputer yang sama? Batalkan saat browser menawarkan membuka Claude, lalu klik **Sign in with a code**.

Akun kantor yang wajib SSO: pakai sebagai akun utama, dan tutup Claude 2 dulu saat login.

Setelah login, cek sekali:

- Klik inisial di kiri bawah. Email yang tampil harus beda di tiap jendela.
- Di tab Code milik Claude 2, ketik `/status`. Emailnya harus email akun kedua.

## Yang perlu kamu tahu

- **Ikon** di Dock atau taskbar sama untuk dua akun. Kalau ragu, klik inisial di kiri bawah untuk melihat emailnya.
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

Windows: buka `Claude 2`, klik **☰ > File > Exit**, lalu hapus ikon `Claude 1` dan `Claude 2` di Desktop.

Data akun kedua tidak ikut terhapus. Mau dihapus juga?

- macOS: pastikan Claude 2 sudah ditutup dengan Cmd+Q, lalu tempel ini di Terminal:

  ```bash
  rm -rf "$HOME/Library/Application Support/Claude-2" "$HOME/.claude-2"
  ```

- Windows: buka File Explorer, tempel `%USERPROFILE%` di kolom alamat, lalu hapus folder `Claude2` dan `.claude-2`. Kalau ditolak karena masih dipakai, restart komputer lalu coba lagi.
