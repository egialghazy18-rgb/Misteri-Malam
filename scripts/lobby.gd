extends Control

const GAME_SCENE := "res://scenes/gameplay.tscn"
const BACKGROUND_PATH := "res://assets/menu_background.png"
const ICON_PATH := "res://assets/app_icon.png"

const RED := Color(0.88, 0.035, 0.075)
const RED_DARK := Color(0.28, 0.015, 0.035)
const WHITE := Color(0.94, 0.92, 0.93)
const MUTED := Color(0.69, 0.65, 0.68)

var menu_root: Control
var splash_layer: Control
var settings_panel: PanelContainer
var load_button: Button
var _splash_logo: TextureRect
var _progress: ProgressBar


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    _build_menu()
    _build_settings_panel()
    await _play_splash()


func _make_fullscreen_texture(parent: Control, path: String) -> TextureRect:
    var image := TextureRect.new()
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_SCALE
    var texture := load(path) as Texture2D
    if texture != null:
        image.texture = texture
    parent.add_child(image)
    return image


func _make_panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.018, 0.008, 0.015, 0.91)
    style.border_color = Color(0.66, 0.035, 0.075, 0.95)
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.content_margin_left = 18
    style.content_margin_right = 18
    style.content_margin_top = 16
    style.content_margin_bottom = 16
    return style


func _build_menu() -> void:
    menu_root = Control.new()
    menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(menu_root)

    _make_fullscreen_texture(menu_root, BACKGROUND_PATH)

    var darken := ColorRect.new()
    darken.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    darken.color = Color(0.005, 0.003, 0.008, 0.48)
    darken.mouse_filter = Control.MOUSE_FILTER_IGNORE
    menu_root.add_child(darken)

    # Left menu panel.
    var panel := PanelContainer.new()
    panel.position = Vector2(34, 28)
    panel.size = Vector2(410, 664)
    panel.add_theme_stylebox_override("panel", _make_panel_style())
    menu_root.add_child(panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_bottom", 12)
    panel.add_child(margin)

    var stack := VBoxContainer.new()
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    stack.add_theme_constant_override("separation", 9)
    margin.add_child(stack)

    var logo := TextureRect.new()
    logo.texture = load(ICON_PATH) as Texture2D
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo.custom_minimum_size = Vector2(170, 150)
    stack.add_child(logo)

    var tagline := Label.new()
    tagline.text = "JANGAN BERMAIN SENDIRIAN..."
    tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tagline.add_theme_font_size_override("font_size", 14)
    tagline.add_theme_color_override("font_color", Color(0.84, 0.76, 0.79))
    stack.add_child(tagline)

    var gap := Control.new()
    gap.custom_minimum_size = Vector2(1, 8)
    stack.add_child(gap)

    var new_game_button := _make_menu_button("▶   NEW GAME", true)
    new_game_button.pressed.connect(_new_game)
    stack.add_child(new_game_button)

    load_button = _make_menu_button("▣   LOAD GAME")
    load_button.disabled = not SaveManager.has_save()
    load_button.pressed.connect(_load_game)
    stack.add_child(load_button)

    var setting_button := _make_menu_button("⚙   SETTING")
    setting_button.pressed.connect(_open_settings)
    stack.add_child(setting_button)

    var about_button := _make_menu_button("ⓘ   ABOUT")
    about_button.pressed.connect(_show_about)
    stack.add_child(about_button)

    var quit_button := _make_menu_button("✕   QUIT")
    quit_button.pressed.connect(_quit_game)
    stack.add_child(quit_button)

    var version := Label.new()
    version.text = "MISTERI MALAM  •  v0.1.0"
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    version.add_theme_font_size_override("font_size", 12)
    version.add_theme_color_override("font_color", MUTED)
    stack.add_child(version)

    # Right-side information card, leaving the village visible behind it.
    var info := PanelContainer.new()
    info.position = Vector2(810, 72)
    info.size = Vector2(420, 220)
    info.add_theme_stylebox_override("panel", _make_panel_style())
    menu_root.add_child(info)

    var info_box := VBoxContainer.new()
    info_box.add_theme_constant_override("separation", 12)
    info.add_child(info_box)

    var info_title := Label.new()
    info_title.text = "INFORMASI GAME"
    info_title.add_theme_font_size_override("font_size", 23)
    info_title.add_theme_color_override("font_color", RED)
    info_box.add_child(info_title)

    var info_text := Label.new()
    info_text.text = "Jelajahi desa yang ditinggalkan.\\nTemukan sesajen dan hadapi sesuatu\\nyang seharusnya tidak pernah bangun."
    info_text.add_theme_font_size_override("font_size", 17)
    info_text.add_theme_color_override("font_color", WHITE)
    info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info_box.add_child(info_text)

    var episode := Label.new()
    episode.text = "EPISODE 01  •  GARUT 1941"
    episode.add_theme_font_size_override("font_size", 16)
    episode.add_theme_color_override("font_color", Color(1.0, 0.34, 0.38))
    menu_root.add_child(episode)
    episode.position = Vector2(850, 320)
    episode.size = Vector2(350, 36)


func _make_menu_button(caption: String, highlighted: bool = false) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(330, 53)
    button.add_theme_font_size_override("font_size", 19)
    button.add_theme_color_override("font_color", WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.025, 0.012, 0.02, 0.94)
    normal.border_color = RED if highlighted else Color(0.39, 0.10, 0.15, 0.9)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(5)

    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.24, 0.015, 0.04, 0.98)
    hover.border_color = Color(1.0, 0.12, 0.19, 1.0)

    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.42, 0.012, 0.045, 1.0)

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", hover)
    return button


func _build_settings_panel() -> void:
    settings_panel = PanelContainer.new()
    settings_panel.set_anchors_preset(Control.PRESET_CENTER)
    settings_panel.position = Vector2(-245, -190)
    settings_panel.size = Vector2(490, 380)
    settings_panel.visible = false
    settings_panel.z_index = 40
    settings_panel.add_theme_stylebox_override("panel", _make_panel_style())
    add_child(settings_panel)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 18)
    settings_panel.add_child(box)

    var heading := Label.new()
    heading.text = "SETTING"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 30)
    heading.add_theme_color_override("font_color", RED)
    box.add_child(heading)

    var volume_title := Label.new()
    volume_title.text = "MASTER VOLUME"
    volume_title.add_theme_color_override("font_color", WHITE)
    box.add_child(volume_title)

    var volume_slider := HSlider.new()
    volume_slider.min_value = 0.0
    volume_slider.max_value = 1.0
    volume_slider.step = 0.05
    volume_slider.value = SaveManager.get_volume()
    volume_slider.custom_minimum_size = Vector2(410, 38)
    volume_slider.value_changed.connect(_set_volume)
    box.add_child(volume_slider)

    var back := _make_menu_button("KEMBALI")
    back.pressed.connect(func() -> void: settings_panel.visible = false)
    box.add_child(back)


func _build_splash() -> void:
    splash_layer = Control.new()
    splash_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    splash_layer.z_index = 100
    splash_layer.mouse_filter = Control.MOUSE_FILTER_STOP
    splash_layer.modulate.a = 0.0
    add_child(splash_layer)

    var black := ColorRect.new()
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    black.color = Color(0.0, 0.0, 0.0, 1.0)
    splash_layer.add_child(black)

    # A restrained village image appears over the black loading background.
    var scene_image := TextureRect.new()
    scene_image.texture = load(BACKGROUND_PATH) as Texture2D
    scene_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scene_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    scene_image.stretch_mode = TextureRect.STRETCH_SCALE
    scene_image.modulate = Color(0.40, 0.16, 0.20, 0.72)
    splash_layer.add_child(scene_image)

    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.0, 0.0, 0.0, 0.44)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    splash_layer.add_child(shade)

    _splash_logo = TextureRect.new()
    _splash_logo.texture = load(ICON_PATH) as Texture2D
    _splash_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _splash_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _splash_logo.set_anchors_preset(Control.PRESET_CENTER)
    _splash_logo.position = Vector2(-100, -190)
    _splash_logo.size = Vector2(200, 200)
    _splash_logo.pivot_offset = Vector2(100, 100)
    splash_layer.add_child(_splash_logo)

    var loading := Label.new()
    loading.text = "MEMUAT MISTERI..."
    loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    loading.set_anchors_preset(Control.PRESET_CENTER)
    loading.position = Vector2(-220, 105)
    loading.size = Vector2(440, 36)
    loading.add_theme_font_size_override("font_size", 20)
    loading.add_theme_color_override("font_color", WHITE)
    splash_layer.add_child(loading)

    _progress = ProgressBar.new()
    _progress.min_value = 0
    _progress.max_value = 100
    _progress.value = 0
    _progress.show_percentage = false
    _progress.set_anchors_preset(Control.PRESET_CENTER)
    _progress.position = Vector2(-220, 150)
    _progress.size = Vector2(440, 14)

    var bar_bg := StyleBoxFlat.new()
    bar_bg.bg_color = Color(0.035, 0.025, 0.03, 0.95)
    bar_bg.border_color = Color(0.62, 0.12, 0.18, 0.95)
    bar_bg.set_border_width_all(1)

    var bar_fill := StyleBoxFlat.new()
    bar_fill.bg_color = RED
    bar_fill.set_corner_radius_all(4)

    _progress.add_theme_stylebox_override("background", bar_bg)
    _progress.add_theme_stylebox_override("fill", bar_fill)
    splash_layer.add_child(_progress)

    var warning := Label.new()
    warning.text = "JANGAN PERNAH BERJALAN SENDIRIAN DI MALAM HARI..."
    warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    warning.set_anchors_preset(Control.PRESET_CENTER)
    warning.position = Vector2(-350, 184)
    warning.size = Vector2(700, 34)
    warning.add_theme_font_size_override("font_size", 13)
    warning.add_theme_color_override("font_color", Color(0.82, 0.73, 0.76))
    splash_layer.add_child(warning)


func _play_splash() -> void:
    _build_splash()

    var fade_in := create_tween()
    fade_in.tween_property(splash_layer, "modulate:a", 1.0, 0.35)

    var pulse := create_tween().set_loops()
    pulse.tween_property(_splash_logo, "scale", Vector2(1.045, 1.045), 0.85)
    pulse.tween_property(_splash_logo, "scale", Vector2(0.98, 0.98), 0.85)

    var loading_loop := create_tween().set_loops()
    loading_loop.tween_property(_progress, "value", 100.0, 1.45)
    loading_loop.tween_property(_progress, "value", 8.0, 0.12)

    await get_tree().create_timer(3.4).timeout

    if is_instance_valid(pulse):
        pulse.kill()
    if is_instance_valid(loading_loop):
        loading_loop.kill()

    var fade_out := create_tween()
    fade_out.tween_property(splash_layer, "modulate:a", 0.0, 0.7)
    await fade_out.finished

    if is_instance_valid(splash_layer):
        splash_layer.queue_free()


func _new_game() -> void:
    SaveManager.clear_save()
    get_tree().paused = false
    get_tree().change_scene_to_file(GAME_SCENE)


func _load_game() -> void:
    if not SaveManager.has_save():
        _show_message("BELUM ADA SAVE", "Mulai permainan baru terlebih dahulu.")
        return
    get_tree().paused = false
    get_tree().change_scene_to_file(GAME_SCENE)


func _open_settings() -> void:
    settings_panel.visible = true
    settings_panel.move_to_front()


func _set_volume(value: float) -> void:
    SaveManager.save_volume(value)
    var bus_index := AudioServer.get_bus_index("Master")
    if bus_index >= 0:
        AudioServer.set_bus_volume_linear(bus_index, value)


func _show_about() -> void:
    _show_message(
        "ABOUT MISTERI MALAM",
        "Misteri Malam\\nGame horor survival Indonesia.\\nJelajahi desa, temukan sesajen, dan bertahan hidup.\\n\\nVersi 0.1.0"
    )


func _show_message(caption: String, message: String) -> void:
    var dialog := AcceptDialog.new()
    dialog.title = caption
    dialog.dialog_text = message
    add_child(dialog)
    dialog.confirmed.connect(dialog.queue_free)
    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered()


func _quit_game() -> void:
    get_tree().quit()
