# Plan: app desktop Claude kedua untuk akun lain

Status: sudah dieksekusi pada 24 Desember 2026. Cara pakai ada di [README.md](README.md). Dokumen ini mencatat keputusan, yang berubah dari plan awal, bukti uji, dan yang belum terbukti.

## Keputusan desain

| Pilihan | Status | Alasan |
|---|---|---|
| Launcher + `--user-data-dir` | Dipakai | Login terpisah, dan update app resmi tetap ikut. |
| `CLAUDE_CONFIG_DIR` terpisah | Dipakai | Login, setelan, dan riwayat Claude Code ikut terpisah per akun. |
| Salin `Claude.app`, ganti identitasnya | Ditolak | Harus ditandatangani ulang dan diulang tiap update. |
| Bikin app Electron sendiri | Ditolak | Cuma jadi pembungkus web. Cowork dan tab Code hilang. |
| Tool pihak ketiga | Ditolak | Menaruh sesi login di kode orang lain. |
| Program bantu di Windows | Dipakai | Satu-satunya cara memisahkan tombol taskbar dan mengarahkan tautan login tanpa mengubah app resmi. |
| Menulis pilihan tautan langsung ke registry | Ditolak | Windows melindunginya dengan sidik khusus. Pemakai yang harus memilih, sekali saja. |

## Yang berubah dari plan awal

Plan awal baru teruji di Linux. Di macOS dan Windows asli, beberapa asumsinya salah:

- **Windows, folder data.** Folder di `%APPDATA%` ternyata dialihkan diam-diam ke `%LOCALAPPDATA%\Packages\Claude_...\LocalCache`, dan ikut terhapus saat Claude di-uninstall. Sekarang di `%USERPROFILE%\Claude2\claude2-data`.
- **Windows, cara membuka.** Membuka `Claude.exe` langsung dari `WindowsApps` ditolak di Server 2022 (`Access is denied`). Sekarang lewat perintah resmi `claude-desktop.exe`.
- **Windows, instalan lama.** Winget masih memasang versi `.exe` lama yang tidak punya `claude-desktop.exe`. Launcher mendukung dua-duanya.
- **Windows, taskbar.** Dua akun digabung jadi satu tombol, karena Windows mengenali keduanya sebagai paket yang sama. Sekarang jendela Claude 2 diberi ID, nama, dan ikon sendiri. Ikonnya logo Claude warna biru, dibuat saat pemasangan dari app Claude di komputer itu, jadi logonya tidak disimpan di repo ini. ID itu menempel di jendela, jadi program bantu ikut berjalan selama Claude 2 terbuka.
- **Windows, tautan login.** Tautan `claude://` dari browser selalu lari ke akun utama. Sekarang program bantu menerimanya dulu, lalu meneruskannya ke Claude yang terakhir dipakai. Kalau Claude 2 tertutup, tautan masuk ke akun utama.
- **Windows, kalau program bantu diblokir.** Shortcut kembali ke satu baris `cmd`. Dua akun tetap jalan, tapi tombol dan tautannya tidak terpisah.
- **macOS, klik berulang.** macOS membuka proses baru tiap launcher diklik, di folder data yang sama. Sekarang launcher mengecek dulu: kalau akunnya sudah terbuka, jendelanya yang dimunculkan.
- **Ikon Claude biasa.** Ikon itu bisa memunculkan akun mana saja yang lebih dulu dibuka, jadi akun utama bisa tidak terjangkau. Karena itu ada dua launcher, `Claude 1` dan `Claude 2`, di macOS maupun Windows.

## Bukti uji

Diuji otomatis dengan app Claude resmi, tanpa login, lewat GitHub Actions ([Windows](https://github.com/GregahSeira/Claude-Dekstop-App-Clone/actions/runs/51585081640), [macOS](https://github.com/GregahSeira/Claude-Dekstop-App-Clone/actions/runs/51563494678)).

| Sistem | Hasil |
|---|---|
| macOS 27, Apple silicon | 60 lulus, 0 gagal |
| macOS 26, Apple silicon | 60 lulus, 0 gagal |
| macOS 15, Intel | 60 lulus, 0 gagal |
| Windows 11, ARM | 80 lulus, 0 gagal |
| Windows Server 2025 | 80 lulus, 0 gagal |
| Windows Server 2022 | 80 lulus, 0 gagal |
| Windows Server 2025, Claude versi `.exe` lama | 76 lulus, 0 gagal |

- **Yang diuji:** pemasangan dengan perintah di README, dua akun jalan bareng dengan folder data terpisah, pindah akun, klik berulang, jendela ditutup lalu dibuka lagi, app ditutup lalu langsung diklik lagi, urutan buka dibalik, tautan browser, dan copot.
- **Khusus Windows:** tombol taskbar terpisah, tautan masuk ke akun yang terakhir dipakai, pasang ulang di atas versi lama, salah pilih aplikasi tautan, nama user berhuruf asing, dan program bantu diblokir.
- **Mac biasa:** Xcode dan alat developer disingkirkan dulu sebelum launcher dipasang.
- **Update sungguhan** dari 19.39161.7 ke 19.56994.1 saat dua akun terbuka: di Mac baru terpasang setelah dua-duanya ditutup, dan data Claude 2 tetap sama ([log](https://github.com/GregahSeira/Claude-Dekstop-App-Clone/actions/runs/51530742687)).

## Belum terbukti

Semua ini butuh akun sungguhan, jadi dicek sendiri setelah login:

- Login akun kedua lewat email dan kode.
- Login akun kedua lewat browser di Windows. Tautannya sudah terbukti masuk ke Claude 2, login-nya sendiri belum dicoba.
- Tab Code di Claude 2 memakai akun kedua (`/status`).
- Cowork di Claude 2, terutama di Windows.

## Sumber

- Login dan ganti akun: https://support.claude.com/en/articles/13189465-log-in-to-your-claude-account
- `CLAUDE_CONFIG_DIR`: https://code.claude.com/docs/en/env-vars
- Penyimpanan login Claude Code: https://code.claude.com/docs/en/authentication
- Pengalihan AppData di Windows: https://learn.microsoft.com/en-us/windows/msix/desktop/desktop-to-uwp-behind-the-scenes
