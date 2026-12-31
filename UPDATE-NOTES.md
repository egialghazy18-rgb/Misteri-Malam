# Misteri Malam — Update paket CI Android

Paket ini mempertahankan source game yang dikirim dan berisi perbaikan persiapan Android/GitHub Actions yang dapat diverifikasi secara statis.

## Perubahan

1. Menambahkan permission Android `INTERNET` pada preset export. Ini diperlukan saat game mulai memakai koneksi jaringan. **Ini belum mengimplementasikan multiplayer.**
2. Workflow sekarang memeriksa tiga GitHub Actions secrets sebelum mencoba signing: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, dan `ANDROID_KEY_ALIAS`.
3. Workflow memeriksa APK hasil export benar-benar ada dan arsip APK dapat dibaca sebelum mengunggah artifact.
4. Versi Godot tetap 4.3 agar sesuai dengan `project.godot` dan export template dalam workflow. Migrasi engine tidak dilakukan karena belum dapat diuji di lingkungan pembuatan paket.

## Cara pakai

1. Ekstrak ZIP ini. Folder `.github` harus berada di root repository, sejajar dengan `project.godot`, `export_presets.cfg`, `scenes/`, `scripts/`, dan `assets/`.
2. Upload/commit seluruh isi folder project ke branch `main` repository GitHub.
3. Pastikan tiga secrets signing di atas tersedia pada repository (Settings → Secrets and variables → Actions).
4. Buka tab Actions dan jalankan `Build Misteri Malam Android`, atau push commit ke `main`.
5. Jika workflow berhasil, unduh artifact `Misteri-Malam-Android`.

## Batasan yang belum diselesaikan

- Multiplayer LAN/online, host/join room, sinkronisasi pemain, hantu, misi, dan voice chat belum diimplementasikan.
- Redesign UI responsif dan loading berbasis progres resource belum dikerjakan dalam paket ini.
- Tidak ada klaim build/test berhasil: paket ini belum dijalankan di Godot pada lingkungan pembuat ZIP. GitHub Actions akan melakukan validasi saat workflow dijalankan.
