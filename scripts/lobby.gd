extends Control

const UI := preload("res://scripts/ui.gd")
const Audio := preload("res://scripts/audio.gd")
const SettingsUI := preload("res://scripts/settings_ui.gd")
const MpLobby := preload("res://scripts/mp_lobby.gd")
const GAME_SCENE := "res://scenes/gameplay.tscn"
const PREVIEWS := ["desa", "hutan", "kuburan", "rumahsakit"]
const TIPS := [
    "Sorot dia dengan senter supaya langkahnya melambat.",
    "Jongkok dan matikan senter kalau ingin bersembunyi.",
    "Baca setiap catatan. Jawaban teka-teki ada di sana.",
    "Baterai senter terisi pelan saat dimatikan.",
    "Main bersama: teman yang jatuh bisa kamu tolong.",
]

var modal_layer: Control

func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_menu()
    # Muat model karakter di latar belakang supaya layar pilih tidak patah-patah.
    for model in ["cowok", "cewek", "cowok2"]:
        var path := "res://assets/chars/%s.fbx" % model
        if ResourceLoader.exists(path):
            ResourceLoader.load_threaded_request(path)
    var wait := 0.25
    for item in find_children("*", "Button", true, false):
        item.modulate.a = 0.0
        item.create_tween().tween_property(item, "modulate:a", 1.0, 0.35).set_delay(wait)
        wait += 0.09
    preload("res://scripts/ui.gd").fade_in(self)
    modal_layer = Control.new()
    modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(modal_layer)
    Audio.player(self, "drone", -10.0).play()
    if not SaveManager.splash_shown:
        SaveManager.splash_shown = true
        _play_splash()

func _image(parent: Control, path: String) -> TextureRect:
    var image := TextureRect.new()
    image.texture = load(path)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(image)
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return image

# Gelap di kiri supaya teks terbaca, gambar tetap terlihat di kanan.
func _shade(parent: Control) -> void:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
    gradient.colors = PackedColorArray([Color(0, 0, 0, 0.96), Color(0, 0, 0, 0.72), Color(0, 0, 0, 0.18)])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.width = 256
    texture.height = 8
    var rect := TextureRect.new()
    rect.texture = texture
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(rect)
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _margins(parent: Control) -> MarginContainer:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right"]:
        margin.add_theme_constant_override("margin_" + side, 72)
    for side in ["top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 34)
    parent.add_child(margin)
    return margin

func _build_menu() -> void:
    var back := _image(self, "res://assets/menu_background.png")
    # Latar bergerak pelan seperti kamera hidup.
    back.resized.connect(func() -> void: back.pivot_offset = back.size * 0.5)
    var drift := back.create_tween().set_loops()
    drift.tween_property(back, "scale", Vector2(1.09, 1.09), 14.0).set_trans(Tween.TRANS_SINE)
    drift.tween_property(back, "scale", Vector2.ONE, 14.0).set_trans(Tween.TRANS_SINE)
    back.modulate = Color(0.82, 0.86, 0.92)
    _shade(self)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 2)
    _margins(self).add_child(column)
    var title := UI.heading("MISTERI MALAM", 76)
    column.add_child(title)
    var sub := UI.label("Jangan berjalan sendirian.", 17, UI.MUTED)
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    column.add_child(sub)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(gap)
    var entries: Array = []
    if SaveManager.has_save():
        entries.append(["LANJUTKAN", _start.bind(true)])
    entries.append_array([["MAIN BARU", _choose_map], ["MAIN BERSAMA", _multiplayer], ["PENGATURAN", _settings],
        ["KARAKTER", _characters], ["CARA MAIN", _guide], ["TENTANG", _about], ["KELUAR", get_tree().quit]])
    for entry in entries:
        var item := UI.menu_item(entry[0])
        item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        item.pressed.connect(entry[1])
        column.add_child(item)
    var version := UI.label("v0.12.0", 13, UI.MUTED)
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    column.add_child(version)

    var flicker := create_tween().set_loops()
    flicker.tween_property(title, "modulate:a", 0.55, 0.06).set_delay(3.7)
    flicker.tween_property(title, "modulate:a", 1.0, 0.09)

func _open(title: String) -> VBoxContainer:
    _close()
    return UI.modal(modal_layer, title)

func _close() -> void:
    for child in modal_layer.get_children():
        child.queue_free()

func _back(box: VBoxContainer) -> void:
    var b := UI.button("KEMBALI")
    b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    b.pressed.connect(_close)
    box.add_child(b)

func _locked(map: int) -> bool:
    return map > SaveManager.unlocked and map != 3

# Halaman pilih lokasi: gambar penuh, daftar di kiri.
func _choose_map(selected: int = -1) -> void:
    _close()
    if selected < 0:
        selected = SaveManager.map_id
    var page := Control.new()
    page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal_layer.add_child(page)
    var block := ColorRect.new()
    block.color = Color.BLACK
    block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    page.add_child(block)
    var picture := _image(page, "res://assets/maps/%s.png" % PREVIEWS[selected])
    if _locked(selected):
        picture.modulate = Color(0.3, 0.3, 0.32)
    _shade(page)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    _margins(page).add_child(column)
    column.add_child(UI.heading("PILIH LOKASI", 40))
    for i in SaveManager.MAPS.size():
        var item := UI.menu_item(SaveManager.MAPS[i]["name"] + ("  (TERKUNCI)" if _locked(i) else ""))
        item.add_theme_font_size_override("font_size", 27)
        item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        if i == selected:
            item.add_theme_stylebox_override("normal", item.get_theme_stylebox("pressed"))
            item.add_theme_color_override("font_color", UI.WHITE)
        item.pressed.connect(_choose_map.bind(i))
        column.add_child(item)
    var desc := UI.label(SaveManager.MAPS[selected]["desc"], 18, UI.WHITE)
    desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    desc.custom_minimum_size = Vector2(440, 0)
    desc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    column.add_child(desc)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(gap)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    column.add_child(row)
    var back := UI.button("KEMBALI")
    back.custom_minimum_size = Vector2(170, 60)
    back.pressed.connect(_close)
    row.add_child(back)
    var difficulty := UI.button("KESULITAN: " + SaveManager.DIFFICULTIES[SaveManager.difficulty])
    difficulty.custom_minimum_size = Vector2(260, 60)
    difficulty.pressed.connect(func() -> void:
        SaveManager.difficulty = (SaveManager.difficulty + 1) % 3
        difficulty.text = "KESULITAN: " + SaveManager.DIFFICULTIES[SaveManager.difficulty])
    row.add_child(difficulty)
    var play := UI.button("MULAI", true)
    play.custom_minimum_size = Vector2(240, 60)
    play.disabled = _locked(selected)
    play.pressed.connect(func() -> void:
        SaveManager.map_id = selected
        _start(false))
    row.add_child(play)

func _multiplayer() -> void:
    _close()
    var page := MpLobby.new()
    page.closed.connect(_close)
    modal_layer.add_child(page)

func _settings() -> void:
    var box := _open("PENGATURAN")
    SettingsUI.fill(box, _nothing, _settings)
    _back(box)

func _nothing() -> void:
    pass

func _guide() -> void:
    var box := _open("CARA MAIN")
    box.add_child(UI.label("Joystick kiri untuk jalan, geser sisi kanan untuk melihat.\nTahan Lari, sentuh Jongkok dan Senter.\nDekati benda atau pintu untuk memeriksa.\nPanah atas menunjuk tujuan terdekat.\nMain bersama: semua HP harus di WiFi atau hotspot yang sama.", 19, UI.WHITE))
    _back(box)

func _about() -> void:
    var box := _open("TENTANG")
    box.add_child(UI.label("Misteri Malam 0.12.0\nGame horor bertahan hidup Indonesia.\nFont Anton dan DM Sans (SIL Open Font License).", 19, UI.WHITE))
    _back(box)

func _start(resume: bool) -> void:
    Net.leave()
    SaveManager.resume = resume
    if not resume:
        SaveManager.clear_save()
    get_tree().change_scene_to_file(GAME_SCENE)

func _play_splash() -> void:
    var splash := Control.new()
    splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(splash)
    var black := ColorRect.new()
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    black.color = Color.BLACK
    splash.add_child(black)
    var column := VBoxContainer.new()
    _margins(splash).add_child(column)
    var gap := Control.new()
    gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(gap)
    column.add_child(UI.heading("MISTERI MALAM", 64))
    var tip := UI.label(TIPS.pick_random(), 18, UI.MUTED)
    tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    column.add_child(tip)
    var bar := ProgressBar.new()
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(0, 3)
    var empty := StyleBoxFlat.new()
    empty.bg_color = UI.LINE
    var fill := StyleBoxFlat.new()
    fill.bg_color = UI.RED
    bar.add_theme_stylebox_override("background", empty)
    bar.add_theme_stylebox_override("fill", fill)
    column.add_child(bar)
    var tween := create_tween()
    tween.tween_property(bar, "value", 100.0, 2.4)
    tween.tween_property(splash, "modulate:a", 0.0, 0.5)
    tween.tween_callback(splash.queue_free)

func _characters() -> void:
    add_child(preload("res://scripts/char_select.gd").new())
