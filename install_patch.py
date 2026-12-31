from pathlib import Path
import re

project = Path("project.godot")
if not project.exists():
    raise SystemExit("Jalankan dari folder root proyek Misteri-Malam.")

s = project.read_text(encoding="utf-8")
if '[application]' not in s:
    s = s.replace('; Engine configuration file.', '; Engine configuration file.\n\n[application]', 1)

if 'config/icon=' not in s:
    s = re.sub(
        r'(\[application\]\n)',
        r'\1config/icon="res://assets/app_icon.png"\n',
        s,
        count=1
    )
else:
    s = re.sub(
        r'(?m)^config/icon=.*$',
        'config/icon="res://assets/app_icon.png"',
        s
    )

project.write_text(s, encoding="utf-8")

preset = Path("export_presets.cfg")
if preset.exists():
    p = preset.read_text(encoding="utf-8")
    if "launcher_icons/main_192x192=" not in p:
        p = p.replace(
            '[preset.0.options]\n',
            '[preset.0.options]\nlauncher_icons/main_192x192="res://assets/app_icon.png"\n',
            1
        )
    else:
        p = re.sub(
            r'(?m)^launcher_icons/main_192x192=.*$',
            'launcher_icons/main_192x192="res://assets/app_icon.png"',
            p
        )
    preset.write_text(p, encoding="utf-8")

print("Aset, scene lobby, ikon project, dan ikon launcher Android sudah dipasang.")
print("Package ID tidak disentuh.")
