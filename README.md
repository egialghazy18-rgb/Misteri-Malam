# MISTERI MALAM

Prototype game horor 3D untuk Android, dibuat dengan Godot 4.

## Status jujur

Ini adalah **Milestone 1 / playable prototype**, bukan game multiplayer final.

Yang sudah disiapkan dalam source:
- Map desa malam sederhana yang dibuat dari primitive 3D.
- First-person controller, senter, sprint, dan interaksi.
- Misi mengambil sesajen di altar.
- Hantu yang aktif setelah misi dan mengejar pemain.
- GitHub Actions untuk mencoba export APK Android ARM64.
- Workflow memverifikasi APK hasil export dapat dibaca sebelum mengunggah artifact.

Belum diimplementasikan:
- Multiplayer online 2–8 pemain.
- Voice chat proximity.
- Pemilihan karakter cowok/cewek dan sistem lobby.
- Sistem akun, matchmaking, revive, dan misi co-op.

## Kontrol prototype desktop
- WASD: bergerak
- Mouse: melihat
- Shift: lari
- F: senter
- E: interaksi
- Esc: lepas/tangkap mouse

## Build
Push ke branch `main` atau jalankan workflow `Build Misteri Malam Android` secara manual di tab Actions.

Catatan: export Android memerlukan konfigurasi Android SDK, template Godot yang cocok, dan tiga GitHub Actions secrets signing. Workflow memeriksa keberadaan dan integritas APK sebelum mengunggah artifact.

Permission Android INTERNET sudah diaktifkan sebagai persiapan integrasi jaringan; fitur multiplayer belum diimplementasikan. Lihat `UPDATE-NOTES.md`.

## Target
APK di bawah 50 MB. Ukuran final bergantung pada template export dan aset yang ditambahkan.
