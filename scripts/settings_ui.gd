extends RefCounted
# Menu pengaturan yang dipakai lobby dan menu jeda. Semua langsung berlaku.

const UI := preload("res://scripts/ui.gd")

const PRESETS := [
    {"res_scale": 0.6, "density": 0.45, "view": 0, "film": false},
    {"res_scale": 0.8, "density": 1.0, "view": 1, "film": true},
    {"res_scale": 1.0, "density": 1.4, "view": 2, "film": true},
]

static func _cycle(grid: GridContainer, title: String, values: Array, names: Array, key: String, after: Callable) -> void:
    var button := UI.button("")
    button.custom_minimum_size = Vector2(400, 52)
    var refresh := func() -> void:
        var index := values.find(SaveManager.get(key))
        button.text = "%s: %s" % [title, names[index] if index >= 0 else "KUSTOM"]
    refresh.call()
    button.pressed.connect(func() -> void:
        SaveManager.set(key, values[(values.find(SaveManager.get(key)) + 1) % values.size()])
        refresh.call()
        after.call())
    grid.add_child(button)

static func _slider(grid: GridContainer, title: String, low: float, high: float, key: String, after: Callable) -> void:
    var box := VBoxContainer.new()
    grid.add_child(box)
    var caption := UI.label("", 16, UI.WHITE)
    box.add_child(caption)
    var slider := HSlider.new()
    slider.min_value = low
    slider.max_value = high
    slider.step = 0.05
    slider.value = float(SaveManager.get(key))
    slider.custom_minimum_size = Vector2(400, 36)
    box.add_child(slider)
    caption.text = "%s  %d%%" % [title, roundi(slider.value * 100.0)]
    slider.value_changed.connect(func(v: float) -> void:
        SaveManager.set(key, v)
        caption.text = "%s  %d%%" % [title, roundi(v * 100.0)]
        after.call())

static func fill(box: VBoxContainer, changed: Callable, rebuild: Callable) -> void:
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(840, 430)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 16)
    grid.add_theme_constant_override("v_separation", 10)
    scroll.add_child(grid)
    var apply := func() -> void:
        SaveManager.apply_volume()
        SaveManager.apply_graphics(box.get_viewport())
        SaveManager.save_settings()
        changed.call()
    _cycle(grid, "GRAFIS", [0, 1, 2], ["RENDAH", "SEDANG", "TINGGI"], "quality", func() -> void:
        var preset: Dictionary = PRESETS[SaveManager.quality]
        for key in preset:
            SaveManager.set(key, preset[key])
        apply.call()
        rebuild.call())
    _cycle(grid, "BATAS FPS", [30, 45, 60, 90, 120], ["30", "45", "60", "90", "120"], "fps", apply)
    _cycle(grid, "TAMPILKAN FPS", [false, true], ["TIDAK", "YA"], "show_fps", apply)
    _cycle(grid, "KEPADATAN (map baru)", [0.45, 1.0, 1.4], ["RENDAH", "SEDANG", "TINGGI"], "density", apply)
    _cycle(grid, "JARAK PANDANG", [0, 1, 2], ["DEKAT", "SEDANG", "JAUH"], "view", apply)
    _cycle(grid, "EFEK FILM", [false, true], ["MATI", "NYALA"], "film", apply)
    _cycle(grid, "HANTU", [true, false], ["3D BERJALAN", "FOTO"], "ghost_3d", apply)
    _cycle(grid, "TANGAN", [true, false], ["TAMPIL", "SEMBUNYI"], "hands", apply)
    _cycle(grid, "GETAR", [true, false], ["NYALA", "MATI"], "vibrate", apply)
    _slider(grid, "RESOLUSI 3D", 0.5, 1.0, "res_scale", apply)
    _slider(grid, "KECERAHAN", 0.7, 1.8, "brightness", apply)
    _slider(grid, "VOLUME", 0.0, 1.0, "volume", apply)
    _slider(grid, "SENSITIVITAS", 0.4, 2.0, "sensitivity", apply)
