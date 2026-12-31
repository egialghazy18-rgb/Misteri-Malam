extends RefCounted

const RED := Color(0.88, 0.035, 0.075)
const WHITE := Color(0.94, 0.92, 0.93)
const MUTED := Color(0.69, 0.65, 0.68)

static func style(bg: Color, border: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(2)
    s.set_corner_radius_all(8)
    s.set_content_margin_all(18)
    return s

static func panel() -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", style(Color(0.018, 0.008, 0.015, 0.92), Color(0.66, 0.035, 0.075)))
    return p

static func label(text: String, font_size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    return l

static func button(caption: String, highlighted: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(320, 58)
    b.add_theme_font_size_override("font_size", 21)
    b.add_theme_color_override("font_color", WHITE)
    var normal := style(Color(0.35, 0.012, 0.045, 0.95) if highlighted else Color(0.025, 0.012, 0.02, 0.94), RED if highlighted else Color(0.39, 0.1, 0.15))
    normal.set_content_margin_all(6)
    var pressed: StyleBoxFlat = normal.duplicate()
    pressed.bg_color = Color(0.5, 0.02, 0.06)
    pressed.border_color = Color(1.0, 0.2, 0.25)
    b.add_theme_stylebox_override("normal", normal)
    b.add_theme_stylebox_override("hover", normal)
    b.add_theme_stylebox_override("pressed", pressed)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    b.add_theme_stylebox_override("disabled", style(Color(0.03, 0.025, 0.03, 0.7), Color(0.2, 0.15, 0.17)))
    return b

# Jendela di tengah layar; isi dimasukkan ke VBox yang dikembalikan.
static func modal(parent: Node, title: String) -> VBoxContainer:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    parent.add_child(root)
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0, 0, 0, 0.78)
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
    box.add_child(label(title, 32, RED))
    return box
