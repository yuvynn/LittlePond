# LittlePond

Tema sidebar untuk **YASB 3.0** yang terinspirasi dari **Pond** (`bflycomputer/pond-interface`). LittlePond menghadirkan floating card-stack sidebar dengan animasi transisi antara mode **Expanded** (`156px`) dan **Compact** (`48px`), lengkap dengan palet warna khas Pond serta popup interaktif untuk kontrol sistem Windows 11.

## ✨ Widget & Fitur

- **PondClock** — Menampilkan jam, tanggal, dan *battery strip*, serta flyout kalender dan detail status baterai.
- **PondWeather** — Kartu cuaca ringkas dengan flyout prakiraan cuaca multi-hari dan pemilih lokasi.
- **PondMinimap** — *Taskbar* dan *virtual desktop switcher* bergaya minimap spasial.
- **PondMedia** — Kartu pemutar media dengan *album art*, judul/artis, dan kontrol *playback* saat di-hover.
- **PondNotifications** — Ringkasan notifikasi dengan banner transien dan *Notification Center* flyout.
- **PondQuickBar** — Tombol aksi cepat: **Mute Mikrofon**, **Do Not Disturb (DND)**, dan **Pomodoro Timer** (klik kiri untuk popup pengaturan/kontrol, klik kanan untuk *start/pause* cepat).
- **PondSystem** — Pemantau penggunaan CPU, suhu CPU, dan penggunaan RAM secara *real-time*.
- **PondControls** — Kontrol cepat untuk **Wi-Fi** (hover untuk kecepatan *upload/download*, klik untuk popup jaringan), **Audio/Mixer** (hover untuk slider volume), **Settings & Power Menu** (ganti tema, atur *keybinds*, *dynamic daylight/custom wallpaper*, informasi sistem), serta tombol **Collapse/Expand** sidebar.
- **Pilihan Tema** — Mendukung 5 varian tema Pond: `wisteria` (default), `north`, `hazel`, `daylight`, dan `unthemed`.

## 📋 Persiapan Sebelum Instalasi

Pastikan hal-hal berikut sudah siap sebelum memasang LittlePond:

1. **Windows 11** — Tema ini menggunakan font sistem `Segoe UI Variable`, `Segoe Fluent Icons`, `Consolas`, serta PowerShell bawaan Windows untuk beberapa aksi sistem.
2. **YASB 3.0** — Tema ini dibuat khusus untuk **YASB 3.0** (berbasis Qt Quick / QML), **bukan** YASB 2.x. Unduh dan pasang dari repositori resmi [amnweb/yasb](https://github.com/amnweb/yasb).
3. **Font `IBM Plex Serif` (Disarankan)** — Digunakan untuk tipografi judul/aksen serif ala Pond. Anda dapat mengunduhnya dari Google Fonts atau repositori resmi IBM Plex.
4. **Backup Konfigurasi Lama** — Cadangkan isi folder `%USERPROFILE%\.config\yasb` Anda sebelum menimpanya.

## 🚀 Cara Instalasi

1. **Backup konfigurasi YASB Anda saat ini** (jika sudah ada):
   ```powershell
   Copy-Item "$env:USERPROFILE\.config\yasb" "$env:USERPROFILE\.config\yasb-backup" -Recurse
   ```

2. **Clone repositori ini** ke folder konfigurasi YASB:
   ```powershell
   git clone https://github.com/yuvynn/LittlePond.git "$env:USERPROFILE\.config\yasb"
   ```
   *(Atau unduh sebagai ZIP, ekstrak, lalu salin `config.yaml`, `layouts/`, `themes/`, dan `widgets/` ke `%USERPROFILE%\.config\yasb`.)*

3. **Pilih tema (opsional)** — Secara default `config.yaml` menggunakan `theme: wisteria`. Anda dapat mengubahnya di `config.yaml` (`north`, `hazel`, `wisteria`, `daylight`, `unthemed`) atau menggantinya langsung dari menu **Settings** di sidebar.

4. **Jalankan atau restart YASB 3.0** melalui aplikasi YASB atau CLI:
   ```powershell
   yasbc reload
   ```

## 🙏 Kredit & Referensi

Keseluruhan desain visual, tata letak *card-stack*, interaksi, dan palet warna pada tema ini sepenuhnya terinspirasi dari **Pond**, serta dibangun di atas ekosistem **YASB 3.0**:

- **Pond Interface Repository**: [bflycomputer/pond-interface](https://github.com/bflycomputer/pond-interface)
- **Pond Website & Butterfly**: [butterfly.so](https://butterfly.so) (Butterfly Interaction, Inc.)
- **YASB Repository**: [amnweb/yasb](https://github.com/amnweb/yasb)
- **YASB 3.0 Documentation**: [docs.yasb.dev](https://docs.yasb.dev)
