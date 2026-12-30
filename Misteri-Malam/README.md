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
- Pemeriksaan ukuran APK: wajib kurang dari 50 MB.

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

Catatan: export Android memerlukan konfigurasi Android SDK dan template Godot yang cocok. Periksa log Actions jika export gagal. Workflow tidak menganggap build sukses sebelum file APK benar-benar dihasilkan dan lolos pemeriksaan ukuran.

## Target
APK di bawah 50 MB. Ukuran final bergantung pada template export dan aset yang ditambahkan.
