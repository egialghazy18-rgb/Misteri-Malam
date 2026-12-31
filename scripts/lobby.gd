extends Control

const UI := preload("res://scripts/ui.gd")
const Audio := preload("res://scripts/audio.gd")
const GAME_SCENE := "res://scenes/gameplay.tscn"

var modal_layer: Control
var logo: TextureRect

func _ready() -> void:
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_menu()
    modal_layer = Control.new()
    modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(modal_layer)
    Audio.player(self, "drone", -10.0).play()
    if not SaveManager.splash_shown:
        SaveManager.splash_shown = true
        _play_splash()

func _image(parent: Control, path: String, mode: TextureRect.StretchMode) -> TextureRect:
    var image := TextureRect.new()
    image.texture = load(path)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = mode
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(image)
    return image

func _embers(parent: Node) -> void:
    var p := CPUParticles2D.new()
    p.position = Vector2(800, 760)
    p.amount = 70
    p.lifetime = 8.0
    p.preprocess = 8.0
    p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    p.emission_rect_extents = Vector2(900, 20)
    p.direction = Vector2(0.2, -1)
    p.spread = 20.0
    p.gravity = Vector2.ZERO
    p.initial_velocity_min = 40.0
    p.initial_velocity_max = 110.0
    p.scale_amount_min = 1.5
    p.scale_amount_max = 4.0
    p.color = Color(1.0, 0.2, 0.12, 0.6)
    parent.add_child(p)

func _build_menu() -> void:
    _image(self, "res://assets/menu_background.png", TextureRect.STRETCH_KEEP_ASPECT_COVERED).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.015, 0.0, 0.01, 0.38)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(shade)
    _embers(self)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right"]:
        margin.add_theme_constant_override("margin_" + side, 64)
    for side in ["top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 26)
    add_child(margin)
    var row := HBoxContainer.new()
    margin.add_child(row)

    var left := VBoxContainer.new()
    left.custom_minimum_size = Vector2(440, 0)
    left.add_theme_constant_override("separation", 10)
    row.add_child(left)
    logo = _image(left, "res://assets/title_logo.png", TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
    logo.custom_minimum_size = Vector2(440, 100)
    left.add_child(UI.label("JANGAN BERMAIN SENDIRIAN...", 16, UI.MUTED))

    var new_button := UI.button("▶   NEW GAME", true)
    new_button.pressed.connect(_choose_map)
    left.add_child(new_button)
    var load_button := UI.button("▣   LOAD GAME")
    load_button.disabled = not SaveManager.has_save()
    load_button.pressed.connect(_start.bind(true))
    left.add_child(load_button)
    for entry in [["⚙   SETTING", _settings], ["?   CARA MAIN", _guide], ["ⓘ   ABOUT", _about], ["✕   QUIT", get_tree().quit]]:
        var b := UI.button(entry[0])
        b.pressed.connect(entry[1])
        left.add_child(b)
    left.add_child(UI.label("MISTERI MALAM  •  v0.4.0", 13, UI.MUTED))

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)

    var right := VBoxContainer.new()
    right.custom_minimum_size = Vector2(430, 0)
    right.alignment = BoxContainer.ALIGNMENT_CENTER
    right.add_theme_constant_override("separation", 14)
    row.add_child(right)
    _card(right, "INFORMASI GAME", "Jelajahi desa yang ditinggalkan. Temukan sesajen dan hadapi sesuatu yang seharusnya tidak pernah bangun.")
    _card(right, "EPISODE 01  •  GARUT 1941", "3 lokasi  •  3 tingkat kesulitan  •  5 sesajen per map")
    _card(right, "TIPS BERTAHAN", "Sorot dia dengan senter supaya langkahnya melambat.")

    var flicker := create_tween().set_loops()
    flicker.tween_property(logo, "modulate:a", 0.75, 0.08).set_delay(2.3)
    flicker.tween_property(logo, "modulate:a", 1.0, 0.1)

func _card(parent: Node, title: String, text: String) -> void:
    var p := UI.panel()
    parent.add_child(p)
    var box := VBoxContainer.new()
    p.add_child(box)
    box.add_child(UI.label(title, 21, UI.RED))
    box.add_child(UI.label(text, 17, UI.WHITE))

func _open(title: String) -> VBoxContainer:
    _close()
    return UI.modal(modal_layer, title)

func _close() -> void:
    for child in modal_layer.get_children():
        child.queue_free()

func _back(box: VBoxContainer) -> void:
    var b := UI.button("KEMBALI")
    b.pressed.connect(_close)
    box.add_child(b)

func _choose_map() -> void:
    var box := _open("PILIH LOKASI")
    var difficulty := UI.button("KESULITAN: " + SaveManager.DIFFICULTIES[SaveManager.difficulty])
    difficulty.pressed.connect(func() -> void:
        SaveManager.difficulty = (SaveManager.difficulty + 1) % 3
        difficulty.text = "KESULITAN: " + SaveManager.DIFFICULTIES[SaveManager.difficulty])
    var cards := HBoxContainer.new()
    cards.add_theme_constant_override("separation", 14)
    box.add_child(cards)
    for i in SaveManager.MAPS.size():
        var column := VBoxContainer.new()
        column.custom_minimum_size = Vector2(340, 0)
        cards.add_child(column)
        var preview := TextureButton.new()
        preview.texture_normal = load("res://assets/maps/%s.png" % ["desa", "hutan", "kuburan"][i])
        preview.ignore_texture_size = true
        preview.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
        preview.custom_minimum_size = Vector2(340, 196)
        preview.pressed.connect(func() -> void:
            SaveManager.map_id = i
            _start(false))
        column.add_child(preview)
        var pick := UI.button(SaveManager.MAPS[i]["name"], true)
        pick.custom_minimum_size = Vector2(340, 58)
        pick.pressed.connect(func() -> void:
            SaveManager.map_id = i
            _start(false))
        column.add_child(pick)
        column.add_child(UI.label(SaveManager.MAPS[i]["desc"], 16, UI.MUTED))
    box.add_child(difficulty)
    _back(box)

func _slider(box: VBoxContainer, title: String, low: float, high: float, value: float, changed: Callable) -> void:
    box.add_child(UI.label(title, 18, UI.WHITE))
    var s := HSlider.new()
    s.min_value = low
    s.max_value = high
    s.step = 0.05
    s.value = value
    s.custom_minimum_size = Vector2(440, 40)
    s.value_changed.connect(changed)
    box.add_child(s)

func _settings() -> void:
    var box := _open("SETTING")
    _slider(box, "VOLUME", 0.0, 1.0, SaveManager.volume, func(v: float) -> void:
        SaveManager.volume = v
        SaveManager.apply_volume()
        SaveManager.save_settings())
    _slider(box, "SENSITIVITAS KAMERA", 0.4, 2.0, SaveManager.sensitivity, func(v: float) -> void:
        SaveManager.sensitivity = v
        SaveManager.save_settings())
    _back(box)

func _guide() -> void:
    var box := _open("CARA MAIN")
    box.add_child(UI.label("Kiri: joystick untuk jalan.\nGeser sisi kanan layar untuk melihat.\nLari (tahan), Jongkok, Senter, Ambil saat dekat sesajen.\nPanah atas menunjuk tujuan terdekat.\nKumpulkan 5 sesajen lalu lari ke gerbang.", 19, UI.WHITE))
    _back(box)

func _about() -> void:
    var box := _open("ABOUT")
    box.add_child(UI.label("Misteri Malam\nGame horor survival Indonesia.\nVersi 0.4.0", 19, UI.WHITE))
    _back(box)

func _start(resume: bool) -> void:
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
    var scene := _image(splash, "res://assets/menu_background.png", TextureRect.STRETCH_KEEP_ASPECT_COVERED)
    scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scene.modulate = Color(0.55, 0.08, 0.1)
    _embers(splash)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    splash.add_child(center)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 22)
    center.add_child(box)
    var title := _image(box, "res://assets/title_logo.png", TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
    title.custom_minimum_size = Vector2(760, 180)
    box.add_child(UI.label("MEMUAT MISTERI...", 24, UI.WHITE))
    var bar := ProgressBar.new()
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(520, 16)
    bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    bar.add_theme_stylebox_override("background", UI.style(Color(0.04, 0.02, 0.03), Color(0.6, 0.1, 0.15)))
    var fill := StyleBoxFlat.new()
    fill.bg_color = UI.RED
    bar.add_theme_stylebox_override("fill", fill)
    box.add_child(bar)
    box.add_child(UI.label("JANGAN PERNAH BERJALAN SENDIRIAN DI MALAM HARI...", 15, UI.MUTED))

    var tween := create_tween()
    tween.tween_property(bar, "value", 100.0, 3.0)
    tween.tween_property(splash, "modulate:a", 0.0, 0.6)
    tween.tween_callback(splash.queue_free)
