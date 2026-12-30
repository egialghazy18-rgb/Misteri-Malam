extends Control

const GAME_SCENE := "res://scenes/gameplay.tscn"

var splash: Control
var menu: VBoxContainer
var settings_panel: PanelContainer
var title: Label
var load_button: Button

const RED := Color("#e51c2a")
const DARK := Color("#080609")
const WHITE := Color("#f3edf0")

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _build_splash()
    _build_menu()
    _set_volume(SaveManager.get_volume())
    _show_splash()

func _style_button(button: Button, highlighted := false) -> void:
    button.custom_minimum_size = Vector2(300, 58)
    button.add_theme_font_size_override("font_size", 19)
    button.add_theme_color_override("font_color", WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#190d12")
    normal.border_color = RED if highlighted else Color("#593039")
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(5)
    normal.content_margin_left = 22
    normal.content_margin_right = 22

    var hover := normal.duplicate()
    hover.bg_color = Color("#4b1018")
    hover.border_color = Color("#ff3948")

    var pressed := normal.duplicate()
    pressed.bg_color = Color("#700d19")

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)

func _build_splash() -> void:
    splash = Control.new()
    splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    splash.mouse_filter = Control.MOUSE_FILTER_STOP
    splash.z_index = 10
    add_child(splash)

    var bg := ColorRect.new()
    bg.color = DARK
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    splash.add_child(bg)

    var title_label := Label.new()
    title_label.text = "MISTERI\nMALAM"
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title_label.set_anchors_preset(Control.PRESET_CENTER)
    title_label.position = Vector2(-270, -170)
    title_label.size = Vector2(540, 250)
    title_label.add_theme_font_size_override("font_size", 76)
    title_label.add_theme_color_override("font_color", RED)
    title_label.add_theme_color_override("font_shadow_color", Color("#50000a"))
    title_label.add_theme_constant_override("shadow_offset_x", 4)
    title_label.add_theme_constant_override("shadow_offset_y", 5)
    splash.add_child(title_label)

    var loading := Label.new()
    loading.text = "MEMUAT MISTERI..."
    loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    loading.set_anchors_preset(Control.PRESET_CENTER)
    loading.position = Vector2(-180, 105)
    loading.size = Vector2(360, 40)
    loading.add_theme_font_size_override("font_size", 17)
    loading.add_theme_color_override("font_color", WHITE)
    splash.add_child(loading)

    var bar := ProgressBar.new()
    bar.show_percentage = false
    bar.min_value = 0
    bar.max_value = 100
    bar.value = 0
    bar.set_anchors_preset(Control.PRESET_CENTER)
    bar.position = Vector2(-210, 155)
    bar.size = Vector2(420, 12)
    splash.add_child(bar)

    var tween := create_tween()
    tween.tween_property(bar, "value", 100.0, 2.2)
    tween.parallel().tween_property(title_label, "modulate:a", 1.0, 1.0)

    await get_tree().create_timer(2.5).timeout
    if is_instance_valid(splash):
        splash.queue_free()

func _show_splash() -> void:
    pass

func _build_menu() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#09070a")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var shade := ColorRect.new()
    shade.color = Color(0.20, 0.015, 0.035, 0.22)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.add_child(shade)

    var content := HBoxContainer.new()
    content.set_anchors_preset(Control.PRESET_CENTER)
    content.position = Vector2(-470, -290)
    content.size = Vector2(940, 580)
    content.add_theme_constant_override("separation", 45)
    add_child(content)

    var left := VBoxContainer.new()
    left.custom_minimum_size = Vector2(350, 0)
    left.add_theme_constant_override("separation", 14)
    content.add_child(left)

    title = Label.new()
    title.text = "MISTERI\nMALAM"
    title.add_theme_font_size_override("font_size", 66)
    title.add_theme_color_override("font_color", RED)
    title.add_theme_constant_override("line_spacing", -8)
    left.add_child(title)

    var tagline := Label.new()
    tagline.text = "JANGAN BERMAIN SENDIRIAN..."
    tagline.add_theme_font_size_override("font_size", 13)
    tagline.add_theme_color_override("font_color", Color("#b9aab0"))
    left.add_child(tagline)

    var spacer := Control.new()
    spacer.custom_minimum_size.y = 20
    left.add_child(spacer)

    var new_button := Button.new()
    new_button.text = "▶   NEW GAME"
    _style_button(new_button, true)
    new_button.pressed.connect(_new_game)
    left.add_child(new_button)

    load_button = Button.new()
    load_button.text = "▣   LOAD GAME"
    _style_button(load_button)
    load_button.disabled = not SaveManager.has_save()
    load_button.pressed.connect(_load_game)
    left.add_child(load_button)

    var settings_button := Button.new()
    settings_button.text = "⚙   SETTING"
    _style_button(settings_button)
    settings_button.pressed.connect(_show_settings)
    left.add_child(settings_button)

    var about_button := Button.new()
    about_button.text = "ⓘ   ABOUT"
    _style_button(about_button)
    about_button.pressed.connect(_show_about)
    left.add_child(about_button)

    var quit_button := Button.new()
    quit_button.text = "✕   QUIT"
    _style_button(quit_button)
    quit_button.pressed.connect(func(): get_tree().quit())
    left.add_child(quit_button)

    var right := VBoxContainer.new()
    right.custom_minimum_size = Vector2(520, 0)
    right.alignment = BoxContainer.ALIGNMENT_CENTER
    content.add_child(right)

    var warning := Label.new()
    warning.text = "MALAM MENYIMPAN RAHASIA."
    warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    warning.add_theme_font_size_override("font_size", 27)
    warning.add_theme_color_override("font_color", Color("#e7dce0"))
    right.add_child(warning)

    var description := Label.new()
    description.text = "Jelajahi desa yang ditinggalkan.\nTemukan sesajen dan hadapi sesuatu\nyang seharusnya tidak pernah bangun."
    description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    description.add_theme_font_size_override("font_size", 17)
    description.add_theme_color_override("font_color", Color("#a99da3"))
    right.add_child(description)

    var version := Label.new()
    version.text = "MISTERI MALAM  •  v0.1.0  •  GAME HOROR INDONESIA"
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    version.add_theme_font_size_override("font_size", 12)
    version.add_theme_color_override("font_color", Color("#75656c"))
    right.add_child(version)

    settings_panel = PanelContainer.new()
    settings_panel.visible = false
    settings_panel.set_anchors_preset(Control.PRESET_CENTER)
    settings_panel.position = Vector2(-220, -150)
    settings_panel.size = Vector2(440, 300)
    settings_panel.z_index = 5
    add_child(settings_panel)

func _new_game() -> void:
    SaveManager.clear_save()
    get_tree().change_scene_to_file(GAME_SCENE)

func _load_game() -> void:
    if SaveManager.has_save():
        get_tree().change_scene_to_file(GAME_SCENE)

func _show_settings() -> void:
    settings_panel.visible = true
    for child in settings_panel.get_children():
        child.queue_free()

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 18)
    settings_panel.add_child(box)

    var heading := Label.new()
    heading.text = "SETTING"
    heading.add_theme_font_size_override("font_size", 27)
    heading.add_theme_color_override("font_color", RED)
    box.add_child(heading)

    var volume_label := Label.new()
    volume_label.text = "MASTER VOLUME"
    box.add_child(volume_label)

    var slider := HSlider.new()
    slider.min_value = 0
    slider.max_value = 1
    slider.step = 0.05
    slider.value = SaveManager.get_volume()
    slider.value_changed.connect(_set_volume)
    box.add_child(slider)

    var close := Button.new()
    close.text = "KEMBALI"
    _style_button(close)
    close.pressed.connect(func(): settings_panel.visible = false)
    box.add_child(close)

func _set_volume(value: float) -> void:
    SaveManager.save_volume(value)
    var bus := AudioServer.get_bus_index("Master")
    if bus >= 0:
        AudioServer.set_bus_volume_linear(bus, value)

func _show_about() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "ABOUT MISTERI MALAM"
    dialog.dialog_text = "Misteri Malam\nGame horor survival Indonesia.\n\nJelajahi desa, temukan sesajen,\ndan bertahan hidup."
    add_child(dialog)
    dialog.confirmed.connect(dialog.queue_free)
    dialog.popup_centered()
