extends RefCounted
# Buku/kertas yang bisa dibuka, pemutar rekaman, dan periksa barang 3D.

const UI := preload("res://scripts/ui.gd")
const INK := Color(0.18, 0.09, 0.05)

static func _window(layer: CanvasLayer, size: Vector2) -> Control:
    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0, 0, 0, 0.82)
    layer.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(center)
    var holder := Control.new()
    holder.custom_minimum_size = size
    center.add_child(holder)
    return holder

static func _button(parent: Control, text: String, pos: Vector2, width: float, action: Callable) -> Button:
    var b := UI.button(text, true)
    b.custom_minimum_size = Vector2(width, 56)
    b.position = pos
    b.pressed.connect(action)
    parent.add_child(b)
    return b

static func _paper(parent: Control, pos: Vector2, size: Vector2, color: Color) -> Panel:
    var p := Panel.new()
    p.position = pos
    p.size = size
    var s := StyleBoxFlat.new()
    s.bg_color = color
    s.set_corner_radius_all(6)
    s.border_color = color.darkened(0.45)
    s.set_border_width_all(3)
    s.shadow_size = 18
    s.shadow_color = Color(0, 0, 0, 0.6)
    p.add_theme_stylebox_override("panel", s)
    parent.add_child(p)
    return p

static func _write(parent: Control, pos: Vector2, size: Vector2, font_size: int) -> Label:
    var l := Label.new()
    l.position = pos
    l.size = size
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", INK)
    l.add_theme_constant_override("line_spacing", 6)
    parent.add_child(l)
    return l

# Buku dua halaman. pages = daftar teks.
static func book(layer: CanvasLayer, title: String, pages: Array, close: Callable) -> void:
    var root := _window(layer, Vector2(1000, 620))
    _paper(root, Vector2(0, 0), Vector2(1000, 540), Color(0.28, 0.09, 0.06))
    var sheets: Array = []
    var texts: Array = []
    var numbers: Array = []
    for i in 2:
        var sheet := _paper(root, Vector2(24 + i * 478, 20), Vector2(474, 500), Color(0.86, 0.78, 0.6))
        for n in 11:
            var rule := ColorRect.new()
            rule.position = Vector2(30, 100 + n * 34)
            rule.size = Vector2(414, 1)
            rule.color = Color(0.4, 0.3, 0.2, 0.25)
            sheet.add_child(rule)
        texts.append(_write(sheet, Vector2(34, 70), Vector2(406, 390), 22))
        numbers.append(_write(sheet, Vector2(220, 462), Vector2(60, 30), 16))
        sheets.append(sheet)
    _write(sheets[0], Vector2(34, 18), Vector2(406, 34), 24).text = title
    var state := {"page": 0}
    var show := func() -> void:
        for i in 2:
            var index: int = state["page"] + i
            texts[i].text = pages[index] if index < pages.size() else ""
            numbers[i].text = str(index + 1)
    show.call()
    var turn := func(step: int) -> void:
        var next: int = state["page"] + step
        if next < 0 or next >= pages.size():
            return
        state["page"] = next
        var sheet: Panel = sheets[1 if step > 0 else 0]
        sheet.pivot_offset = Vector2(0 if step > 0 else 474, 250)
        var tween := sheet.create_tween()
        tween.tween_property(sheet, "scale:x", 0.05, 0.16)
        tween.tween_callback(show)
        tween.tween_property(sheet, "scale:x", 1.0, 0.16)
    _button(root, "◀ HALAMAN", Vector2(0, 560), 220, turn.bind(-2))
    _button(root, "TUTUP BUKU", Vector2(370, 560), 260, close)
    _button(root, "HALAMAN ▶", Vector2(780, 560), 220, turn.bind(2))

# Selembar catatan.
static func note(layer: CanvasLayer, title: String, text: String, close: Callable) -> void:
    var root := _window(layer, Vector2(560, 620))
    var sheet := _paper(root, Vector2(0, 0), Vector2(560, 540), Color(0.84, 0.75, 0.55))
    _write(sheet, Vector2(44, 30), Vector2(470, 60), 28).text = title
    _write(sheet, Vector2(44, 110), Vector2(470, 400), 24).text = text
    sheet.pivot_offset = Vector2(280, 270)
    sheet.rotation = -0.02
    sheet.scale = Vector2(0.3, 0.3)
    sheet.create_tween().tween_property(sheet, "scale", Vector2.ONE, 0.25)
    _button(root, "SIMPAN", Vector2(150, 560), 260, close)

# Pemutar kaset dengan roda berputar.
static func tape(layer: CanvasLayer, title: String, text: String, play: Callable, close: Callable) -> void:
    var root := _window(layer, Vector2(720, 600))
    _paper(root, Vector2(60, 0), Vector2(600, 300), Color(0.13, 0.11, 0.12))
    _paper(root, Vector2(110, 40), Vector2(500, 80), Color(0.82, 0.74, 0.55))
    _write(root, Vector2(130, 62), Vector2(460, 40), 24).text = title
    _paper(root, Vector2(150, 145), Vector2(420, 120), Color(0.04, 0.03, 0.035))
    var reels: Array = []
    for x in [240.0, 480.0]:
        var reel := Node2D.new()
        reel.position = Vector2(x, 205)
        root.add_child(reel)
        var disc := Polygon2D.new()
        var points := PackedVector2Array()
        for i in 24:
            var r := 46.0 if i % 4 < 2 else 36.0
            points.append(Vector2(cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * r)
        disc.polygon = points
        disc.color = Color(0.75, 0.72, 0.7)
        reel.add_child(disc)
        reels.append(reel)
    var words := UI.label(text, 24, UI.WHITE)
    words.position = Vector2(0, 325)
    words.size = Vector2(720, 170)
    words.visible_ratio = 0.0
    root.add_child(words)
    var start := func() -> void:
        play.call()
        words.visible_ratio = 0.0
        words.create_tween().tween_property(words, "visible_ratio", 1.0, text.length() * 0.06)
        for reel in reels:
            reel.create_tween().tween_property(reel, "rotation", reel.rotation + TAU * 3.0, text.length() * 0.06 + 0.5)
    _button(root, "▶ PUTAR", Vector2(100, 525), 240, start)
    _button(root, "■ SELESAI", Vector2(380, 525), 240, close)

# Barang 3D yang bisa diputar dengan jari.
static func inspect(layer: CanvasLayer, title: String, text: String, item: Node3D, close: Callable) -> void:
    var root := _window(layer, Vector2(720, 620))
    _write(root, Vector2(0, 0), Vector2(720, 40), 30).text = title
    root.get_child(0).add_theme_color_override("font_color", UI.RED)
    root.get_child(0).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var frame := SubViewportContainer.new()
    frame.position = Vector2(160, 55)
    frame.size = Vector2(400, 340)
    frame.stretch = true
    root.add_child(frame)
    var view := SubViewport.new()
    view.own_world_3d = true
    view.transparent_bg = true
    frame.add_child(view)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 0.55, 1.1)
    camera.rotation.x = -0.46
    camera.fov = 45
    view.add_child(camera)
    var pivot := Node3D.new()
    view.add_child(pivot)
    pivot.add_child(item)
    var spin := pivot.create_tween().set_loops()
    spin.tween_property(pivot, "rotation:y", TAU, 7.0).from(0.0)
    frame.gui_input.connect(func(event: InputEvent) -> void:
        if event is InputEventMouseMotion and event.button_mask != 0:
            spin.kill()
            pivot.rotation.y += event.relative.x * 0.012)
    var words := UI.label(text, 22, UI.WHITE)
    words.position = Vector2(0, 410)
    words.size = Vector2(720, 130)
    root.add_child(words)
    _button(root, "SIMPAN", Vector2(230, 550), 260, close)
