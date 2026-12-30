MISTERI MALAM — VISUAL PATCH
=============================

Isi:
- assets/app_icon.png          : ikon launcher Android dan splash
- assets/menu_background.png   : background desa horor lobby
- scripts/lobby.gd             : splash animasi dan menu interaktif
- scenes/main.tscn             : scene awal lobby
- install_patch.py             : set project icon dan Android launcher icon

Pasang di Termux:
1. Ekstrak ZIP ke folder root ~/Misteri-Malam.
2. Jalankan: python install_patch.py
3. Jalankan: git diff --check
4. Jangan push sebelum melihat hasil pemeriksaan.

Catatan:
- Scene gameplay lama tetap di scenes/gameplay.tscn.
- scripts/save_manager.gd tetap diperlukan.
- Ikon launcher Android memakai launcher_icons/main_192x192 dan project icon.
- Package ID dan pengaturan signing tidak diubah.
- Splash: 3.4 detik, logo pulse, progress bar animasi, dan fade-out.
- Menu menggunakan background gambar desa, bukan latar hitam kosong.
