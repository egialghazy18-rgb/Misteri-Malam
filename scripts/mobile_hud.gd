extends Control

signal move_changed(direction: Vector2)
signal run_changed(pressed: bool)
signal interact_pressed
signal flashlight_pressed
signal pause_pressed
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

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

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
    return Vector2(170, size.y - 160)

func _run_center() -> Vector2:
    return Vector2(size.x - 130, size.y - 140)

func _take_center() -> Vector2:
    return Vector2(size.x - 130, size.y - 310)

func _flash_center() -> Vector2:
    return Vector2(size.x - 290, size.y - 140)

func _pause_rect() -> Rect2:
    return Rect2(size.x - 100, 24, 60, 60)

func _text(pos: Vector2, text: String, font_size: int, color: Color, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string(ThemeDB.fallback_font, pos, text, align, width, font_size, color)

func _bar(pos: Vector2, label: String, value: float, color: Color) -> void:
    _text(pos, label, 14, WHITE)
    draw_rect(Rect2(pos + Vector2(0, 8), Vector2(180, 10)), GLASS)
    draw_rect(Rect2(pos + Vector2(0, 8), Vector2(180 * value, 10)), color)

func _draw() -> void:
    # Tepi merah saat hantu dekat
    if danger > 0.0:
        for i in 6:
            draw_rect(Rect2(Vector2.ONE * i * 14, size - Vector2.ONE * i * 28), Color(0.7, 0, 0, danger * 0.3 * (1.0 - i / 6.0)), false, 14)

    draw_rect(Rect2(24, 24, 300, 86), GLASS)
    draw_rect(Rect2(24, 24, 4, 86), RED)
    _text(Vector2(42, 50), "TUJUAN MISI", 14, Color(1.0, 0.35, 0.38))
    var goal := "Sesajen %d / %d" % [collected, total] if collected < total else "Keluar lewat gerbang!"
    _text(Vector2(42, 80), goal, 22, WHITE)
    _text(Vector2(42, 100), "Jarak %d m" % int(distance), 13, Color(0.75, 0.7, 0.72))

    # Kompas ke tujuan
    var cc := Vector2(size.x * 0.5, 60)
    draw_circle(cc, 30, GLASS)
    var tip := Vector2(0, -24).rotated(direction)
    draw_colored_polygon(PackedVector2Array([cc + tip, cc + Vector2(0, 12).rotated(direction + 0.7), cc + Vector2(0, 12).rotated(direction - 0.7)]), RED)

    _bar(Vector2(size.x - 390, 36), "STAMINA", stamina, RED)
    _bar(Vector2(size.x - 390, 76), "SENTER", battery, Color(0.95, 0.8, 0.3))

    var pause := _pause_rect()
    draw_rect(pause, GLASS)
    draw_rect(Rect2(pause.position + Vector2(19, 16), Vector2(7, 28)), WHITE)
    draw_rect(Rect2(pause.position + Vector2(34, 16), Vector2(7, 28)), WHITE)

    var center := size * 0.5
    draw_circle(center, 3, Color(1, 1, 1, 0.7))

    var jc := _joy_center()
    draw_circle(jc, 95, Color(0, 0, 0, 0.3))
    draw_arc(jc, 95, 0, TAU, 64, Color(1, 1, 1, 0.3), 3.0, true)
    draw_circle(jc + joy_vector * 60, 40, Color(0.8, 0.78, 0.8, 0.6))

    _button(_run_center(), 68, "LARI", run_pointer != -1)
    _button(_flash_center(), 55, "SENTER", false)
    if can_take:
        _button(_take_center(), 62, "AMBIL", true)

    if message_time > 0.0:
        var y := size.y * 0.24
        for line in message.split("\n"):
            _text(Vector2(0, y), line, 24, Color(1, 0.9, 0.9, minf(message_time, 1.0)), size.x, HORIZONTAL_ALIGNMENT_CENTER)
            y += 34

func _button(center: Vector2, radius: float, label: String, lit: bool) -> void:
    draw_circle(center, radius, Color(0.45, 0.02, 0.06, 0.85) if lit else GLASS)
    draw_arc(center, radius, 0, TAU, 64, RED, 3.0, true)
    _text(center + Vector2(-radius, 7), label, 20, WHITE, radius * 2, HORIZONTAL_ALIGNMENT_CENTER)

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
    if _pause_rect().grow(16).has_point(pos):
        pause_pressed.emit()
    elif pos.distance_to(_joy_center()) < 150 and joy_pointer == -1:
        joy_pointer = index
        _update_joy(pos)
    elif pos.distance_to(_run_center()) < 80:
        run_pointer = index
        run_changed.emit(true)
    elif pos.distance_to(_flash_center()) < 68:
        flashlight_pressed.emit()
    elif can_take and pos.distance_to(_take_center()) < 75:
        interact_pressed.emit()
    elif pos.x > size.x * 0.35 and look_pointer == -1:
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
