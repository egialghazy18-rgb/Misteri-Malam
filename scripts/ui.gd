extends RefCounted
# Gaya UI: datar, gelap, satu warna aksen. Judul Anton, teks DM Sans.

const RED := Color(0.80, 0.12, 0.13)
const WHITE := Color(0.91, 0.89, 0.86)
const MUTED := Color(0.56, 0.54, 0.52)
const LINE := Color(1, 1, 1, 0.10)
const HEADING := preload("res://assets/fonts/Anton.ttf")

static func style(bg: Color, border: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(2)
    s.set_corner_radius_all(16)
    s.corner_detail = 8
    s.shadow_color = Color(0, 0, 0, 0.35)
    s.shadow_size = 6
    s.set_content_margin_all(18)
    return s

static func panel() -> PanelContainer:
    var p := PanelContainer.new()
    var s := style(Color(0.035, 0.032, 0.034, 0.96), LINE)
    s.set_content_margin_all(26)
    p.add_theme_stylebox_override("panel", s)
    return p

static func label(text: String, font_size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    return l

static func heading(text: String, font_size: int, color: Color = WHITE) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_override("font", HEADING)
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    return l

static func button(caption: String, highlighted: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(320, 56)
    b.add_theme_font_size_override("font_size", 20)
    for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
        b.add_theme_color_override(key, WHITE)
    var normal := style(RED.darkened(0.3) if highlighted else Color(0.1, 0.085, 0.08, 0.92), Color(0.87, 0.73, 0.45) if highlighted else Color(0.87, 0.73, 0.45, 0.35))
    normal.set_content_margin_all(8)
    var pressed: StyleBoxFlat = normal.duplicate()
    pressed.bg_color = RED
    pressed.border_color = Color(1.0, 0.86, 0.55)
    b.add_theme_stylebox_override("normal", normal)
    b.add_theme_stylebox_override("hover", normal)
    b.add_theme_stylebox_override("pressed", pressed)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    var off := style(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.04))
    off.set_content_margin_all(8)
    b.add_theme_stylebox_override("disabled", off)
    return b

# Baris menu utama: teks saja, garis merah saat disentuh.
static func menu_item(caption: String) -> Button:
    var b := Button.new()
    b.text = caption
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.custom_minimum_size = Vector2(380, 56)
    b.add_theme_font_override("font", HEADING)
    b.add_theme_font_size_override("font_size", 32)
    b.add_theme_color_override("font_color", Color(WHITE, 0.72))
    for key in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
        b.add_theme_color_override(key, WHITE)
    var idle := StyleBoxEmpty.new()
    idle.content_margin_left = 20.0
    var active := StyleBoxFlat.new()
    active.bg_color = Color(RED, 0.16)
    active.border_color = RED
    active.border_width_left = 5
    active.content_margin_left = 28.0
    for key in ["normal", "focus", "disabled"]:
        b.add_theme_stylebox_override(key, idle)
    b.add_theme_stylebox_override("hover", active)
    b.add_theme_stylebox_override("pressed", active)
    return b

# Jendela di tengah layar; isi dimasukkan ke VBox yang dikembalikan.
static func modal(parent: Node, title: String) -> VBoxContainer:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    parent.add_child(root)
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0, 0, 0, 0.82)
    root.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(center)
    var frame := panel()
    frame.custom_minimum_size = Vector2(520, 0)
    center.add_child(frame)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 14)
    frame.add_child(box)
    var head := heading(title, 34)
    head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    box.add_child(head)
    var rule := ColorRect.new()
    rule.color = RED
    rule.custom_minimum_size = Vector2(56, 3)
    rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    box.add_child(rule)
    return box

# Layar memudar dari hitam, tetap berjalan saat game dijeda.
static func fade_in(parent: Node, seconds: float = 0.9) -> void:
    var layer := CanvasLayer.new()
    layer.layer = 50
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    parent.add_child(layer)
    var black := ColorRect.new()
    black.color = Color.BLACK
    black.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(black)
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var tween := black.create_tween()
    tween.tween_property(black, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)
    tween.tween_callback(layer.queue_free)
