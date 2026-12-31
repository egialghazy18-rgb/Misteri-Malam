extends Control

signal move_changed(direction: Vector2)
signal run_changed(pressed: bool)
signal interact_pressed
signal flashlight_pressed
signal pause_pressed
signal crouch_pressed
signal bag_pressed
signal look_changed(delta: Vector2)

const WHITE := Color(0.94, 0.92, 0.93)
const RED := Color(0.88, 0.06, 0.1)
const GLASS := Color(0.02, 0.01, 0.018, 0.75)

var joy_pointer := -1
var look_pointer := -1
var run_pointer := -1
var joy_vector := Vector2.ZERO

var collected := 0
var total := 5
var stamina := 1.0
var battery := 1.0
var distance := 0.0
var direction := 0.0
var danger := 0.0
var can_take := false
var message := ""
var message_time := 0.0
var health := 1.0
var crouching := false
var flash_on := true
var bob := 0.0
var icons := {}

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    for id in ["lari", "jongkok", "senter", "tas", "ambil", "tangan_kiri", "tangan_kanan"]:
        icons[id] = load("res://assets/hud/%s.png" % id)

func show_message(text: String) -> void:
    message = text
    message_time = 4.0

func _process(delta: float) -> void:
    message_time -= delta
    queue_redraw()

func release_all() -> void:
    joy_pointer = -1
    look_pointer = -1
    run_pointer = -1
    joy_vector = Vector2.ZERO
    move_changed.emit(Vector2.ZERO)
    run_changed.emit(false)

func _joy_center() -> Vector2:
    return Vector2(185, size.y - 195)

func _run_center() -> Vector2:
    return Vector2(size.x - 110, size.y - 300)

func _take_center() -> Vector2:
    return Vector2(size.x - 285, size.y - 300)

func _flash_center() -> Vector2:
    return Vector2(size.x - 108, size.y - 130)

func _crouch_center() -> Vector2:
    return Vector2(size.x - 280, size.y - 120)

func _pause_center() -> Vector2:
    return Vector2(68, 64)

func _bag_center() -> Vector2:
    return Vector2(size.x - 72, 70)

func _text(pos: Vector2, text: String, font_size: int, color: Color, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string_outline(ThemeDB.fallback_font, pos, text, align, width, font_size, 5, Color(0, 0, 0, color.a * 0.8))
    draw_string(ThemeDB.fallback_font, pos, text, align, width, font_size, color)

func _round(center: Vector2, radius: float, icon: String, label: String, lit: bool) -> void:
    draw_circle(center, radius, Color(0.5, 0.03, 0.07, 0.8) if lit else Color(0.02, 0.015, 0.02, 0.68))
    draw_arc(center, radius, 0, TAU, 64, Color(0.85, 0.82, 0.82, 0.55), 2.5, true)
    var side := radius * 1.25
    if icon != "":
        draw_texture_rect(icons[icon], Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), false)
    if label != "":
        _text(center + Vector2(-radius, radius + 18), label, 19, WHITE, radius * 2, HORIZONTAL_ALIGNMENT_CENTER)

func _hand(id: String, x: float) -> void:
    var texture: Texture2D = icons[id]
    var scale_factor := size.y / 941.0
    var area := texture.get_size() * scale_factor
    var sway := Vector2(sin(bob * 1.3) * 7.0, absf(cos(bob * 1.3)) * 9.0)
    var tone := Color(1.15, 1.05, 0.95) if flash_on else Color(0.55, 0.6, 0.75)
    draw_texture_rect(texture, Rect2(Vector2(x - area.x * 0.5, size.y - area.y + 12) + sway, area), false, tone)

func _draw() -> void:
    _hand("tangan_kiri", size.x * 0.29)
    _hand("tangan_kanan", size.x * 0.68)

    # Tepi merah saat hantu dekat
    if danger > 0.0:
        for i in 6:
            draw_rect(Rect2(Vector2.ONE * i * 14, size - Vector2.ONE * i * 28), Color(0.7, 0, 0, danger * 0.3 * (1.0 - i / 6.0)), false, 14)

    var pc := _pause_center()
    _round(pc, 38, "", "", false)
    draw_rect(Rect2(pc + Vector2(-13, -17), Vector2(9, 34)), WHITE)
    draw_rect(Rect2(pc + Vector2(5, -17), Vector2(9, 34)), WHITE)
    _round(_bag_center(), 44, "tas", "", false)

    # Kotak tujuan
    draw_rect(Rect2(28, 122, 330, 82), Color(0, 0, 0, 0.55))
    draw_rect(Rect2(40, 134, 24, 26), RED)
    _text(Vector2(48, 155), "!", 22, WHITE)
    _text(Vector2(76, 155), "Tujuan Utama:", 22, Color(1.0, 0.25, 0.28))
    var goal := "Cari sesajen (%d/%d)" % [collected, total] if collected < total else "Lari ke gerbang!"
    _text(Vector2(76, 184), goal, 20, WHITE)

    # Kompas ke tujuan
    var cc := Vector2(size.x * 0.5, 52)
    draw_circle(cc, 28, GLASS)
    var tip := Vector2(0, -23).rotated(direction)
    draw_colored_polygon(PackedVector2Array([cc + tip, cc + Vector2(0, 11).rotated(direction + 0.7), cc + Vector2(0, 11).rotated(direction - 0.7)]), RED)
    _text(cc + Vector2(-60, 50), "%d m" % int(distance), 16, WHITE, 120, HORIZONTAL_ALIGNMENT_CENTER)

    # Bidik
    var c := size * 0.5
    for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        draw_line(c + d * 8, c + d * 20, Color(1, 1, 1, 0.8), 3)

    var jc := _joy_center()
    draw_circle(jc, 105, Color(0, 0, 0, 0.4))
    draw_arc(jc, 105, 0, TAU, 64, Color(0.85, 0.82, 0.82, 0.5), 2.5, true)
    for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        var side: Vector2 = d.orthogonal() * 10.0
        draw_colored_polygon(PackedVector2Array([jc + d * 94, jc + d * 78 + side, jc + d * 78 - side]), Color(1, 1, 1, 0.55))
    draw_circle(jc + joy_vector * 60, 46, Color(0.75, 0.73, 0.74, 0.65))

    _round(_run_center(), 62, "lari", "Lari", run_pointer != -1)
    _round(_crouch_center(), 58, "jongkok", "Jongkok", crouching)
    _round(_flash_center(), 68, "senter", "Senter", flash_on)
    draw_arc(_flash_center(), 74, -PI / 2, -PI / 2 + TAU * maxf(battery, 0.001), 64, Color(1.0, 0.8, 0.3), 5.0, true)
    if can_take:
        _round(_take_center(), 62, "ambil", "Ambil", true)

    # Nyawa dan stamina
    var bar := Vector2(58, size.y - 46)
    draw_rect(Rect2(bar, Vector2(300, 18)), Color(0, 0, 0, 0.7))
    draw_rect(Rect2(bar + Vector2(2, 2), Vector2(296 * health, 14)), RED)
    draw_rect(Rect2(bar + Vector2(2, 23), Vector2(296 * stamina, 5)), Color(0.85, 0.82, 0.55, 0.9))
    var heart := Vector2(48, size.y - 37)
    draw_circle(heart, 25, Color(0.45, 0.02, 0.04))
    draw_rect(Rect2(heart + Vector2(-13, -4), Vector2(26, 8)), WHITE)
    draw_rect(Rect2(heart + Vector2(-4, -13), Vector2(8, 26)), WHITE)

    if message_time > 0.0:
        var y := size.y * 0.3
        for line in message.split("\n"):
            _text(Vector2(0, y), line, 26, Color(1, 0.9, 0.9, minf(message_time, 1.0)), size.x, HORIZONTAL_ALIGNMENT_CENTER)
            y += 36

func _input(event: InputEvent) -> void:
    if not visible:
        return
    if event is InputEventScreenTouch:
        var local: Vector2 = make_input_local(event).position
        if event.pressed:
            _touch_start(event.index, local)
        else:
            _touch_end(event.index)
    elif event is InputEventScreenDrag:
        var drag: InputEventScreenDrag = make_input_local(event)
        if event.index == joy_pointer:
            _update_joy(drag.position)
        elif event.index == look_pointer:
            look_changed.emit(drag.relative)

func _touch_start(index: int, pos: Vector2) -> void:
    if pos.distance_to(_pause_center()) < 56:
        pause_pressed.emit()
    elif pos.distance_to(_bag_center()) < 58:
        bag_pressed.emit()
    elif pos.distance_to(_joy_center()) < 160 and joy_pointer == -1:
        joy_pointer = index
        _update_joy(pos)
    elif pos.distance_to(_run_center()) < 74:
        run_pointer = index
        run_changed.emit(true)
    elif pos.distance_to(_flash_center()) < 80:
        flashlight_pressed.emit()
    elif pos.distance_to(_crouch_center()) < 72:
        crouch_pressed.emit()
    elif can_take and pos.distance_to(_take_center()) < 76:
        interact_pressed.emit()
    elif pos.x > size.x * 0.3 and look_pointer == -1:
        look_pointer = index

func _touch_end(index: int) -> void:
    if index == joy_pointer:
        joy_pointer = -1
        joy_vector = Vector2.ZERO
        move_changed.emit(Vector2.ZERO)
    if index == look_pointer:
        look_pointer = -1
    if index == run_pointer:
        run_pointer = -1
        run_changed.emit(false)

func _update_joy(pos: Vector2) -> void:
    joy_vector = (pos - _joy_center()).limit_length(95.0) / 95.0
    move_changed.emit(joy_vector)
