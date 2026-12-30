extends Control

signal move_changed(direction: Vector2)
signal run_changed(pressed: bool)
signal interact_pressed
signal flashlight_pressed
signal look_changed(delta: Vector2)

const WHITE := Color(0.94, 0.96, 1.0)
const RED := Color(0.85, 0.12, 0.17)
const GLASS := Color(0.025, 0.035, 0.055, 0.82)
const BORDER := Color(0.75, 0.82, 0.92, 0.35)

var joy_pointer := -1
var look_pointer := -1
var run_pointer := -1
var joy_vector := Vector2.ZERO

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 100
    queue_redraw()

func _joy_center() -> Vector2:
    return Vector2(size.x * 0.12, size.y * 0.78)

func _run_center() -> Vector2:
    return Vector2(size.x * 0.90, size.y * 0.78)

func _pickup_center() -> Vector2:
    return Vector2(size.x * 0.90, size.y * 0.55)

func _flash_center() -> Vector2:
    return Vector2(size.x * 0.76, size.y * 0.78)

func _draw() -> void:
    if size.x < 100 or size.y < 100:
        return

    # Mission
    _panel(Vector2(22, 22), Vector2(245, 70))
    draw_string(ThemeDB.fallback_font, Vector2(38, 46),
        "TUJUAN MISI", HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
        Color(1.0, 0.32, 0.35))
    draw_string(ThemeDB.fallback_font, Vector2(38, 73),
        "Temukan sesajen", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WHITE)

    # Battery
    _panel(Vector2(size.x - 175, 22), Vector2(153, 46))
    draw_circle(Vector2(size.x - 153, 45), 7,
        Color(0.35, 0.9, 0.55))
    draw_string(ThemeDB.fallback_font,
        Vector2(size.x - 136, 50), "SENTER 80%",
        HORIZONTAL_ALIGNMENT_LEFT, -1, 12, WHITE)

    # Pause
    var pause_pos := Vector2(size.x - 58, 83)
    _panel(pause_pos, Vector2(36, 36))
    draw_rect(Rect2(pause_pos + Vector2(10, 10), Vector2(4, 16)), WHITE)
    draw_rect(Rect2(pause_pos + Vector2(21, 10), Vector2(4, 16)), WHITE)

    # Joystick
    var jc := _joy_center()
    draw_circle(jc, 68, Color(0.02, 0.025, 0.04, 0.42))
    draw_arc(jc, 68, 0, TAU, 64, BORDER, 2.0, true)
    draw_arc(jc, 51, 0, TAU, 64, Color(1, 1, 1, 0.12), 1.0, true)
    draw_circle(jc + joy_vector * 34, 27,
        Color(0.22, 0.27, 0.36, 0.95))
    draw_arc(jc + joy_vector * 34, 27, 0, TAU, 48,
        Color(1, 1, 1, 0.55), 2.0, true)

    # Run
    var rc := _run_center()
    _button(rc, 49, RED, "LARI")
    _draw_run_icon(rc)

    # Interact
    var pc := _pickup_center()
    _button(pc, 38, Color(0.12, 0.16, 0.22, 0.95), "AMBIL")
    _draw_hand_icon(pc)

    # Flashlight
    var fc := _flash_center()
    _button(fc, 38, Color(0.12, 0.16, 0.22, 0.95), "SENTER")
    _draw_flash_icon(fc)

    # Stamina
    var bp := Vector2(size.x - 205, size.y - 40)
    draw_string(ThemeDB.fallback_font, bp, "STAMINA",
        HORIZONTAL_ALIGNMENT_LEFT, -1, 10, WHITE)
    draw_rect(Rect2(bp + Vector2(0, 8), Vector2(165, 7)),
        Color(0.05, 0.06, 0.08, 0.9), true)
    draw_rect(Rect2(bp + Vector2(0, 8), Vector2(125, 7)),
        RED, true)

func _panel(pos: Vector2, panel_size: Vector2) -> void:
    draw_rect(Rect2(pos, panel_size), GLASS, true)
    draw_rect(Rect2(pos, panel_size), BORDER, false, 1.0)

func _button(center: Vector2, radius: float, color: Color,
        label: String) -> void:
    draw_circle(center, radius, color)
    draw_arc(center, radius, 0, TAU, 64,
        Color(1, 1, 1, 0.4), 2.0, true)
    draw_string(ThemeDB.fallback_font,
        center + Vector2(-radius, radius + 17), label,
        HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 10, WHITE)

func _draw_run_icon(c: Vector2) -> void:
    draw_circle(c + Vector2(2, -20), 7, WHITE)
    draw_line(c + Vector2(0, -11), c + Vector2(-8, 5), WHITE, 5)
    draw_line(c + Vector2(-4, -5), c + Vector2(15, 1), WHITE, 5)
    draw_line(c + Vector2(-7, 4), c + Vector2(-20, 18), WHITE, 5)
    draw_line(c + Vector2(-7, 4), c + Vector2(10, 17), WHITE, 5)
    draw_line(c + Vector2(0, -10), c + Vector2(13, -15), WHITE, 4)

func _draw_hand_icon(c: Vector2) -> void:
    draw_line(c + Vector2(-12, 5), c + Vector2(-5, 14), WHITE, 4)
    draw_line(c + Vector2(-5, 14), c + Vector2(11, 8), WHITE, 4)
    draw_line(c + Vector2(11, 8), c + Vector2(15, -5), WHITE, 4)
    draw_line(c + Vector2(15, -5), c + Vector2(10, -7), WHITE, 4)
    draw_line(c + Vector2(10, -7), c + Vector2(6, 3), WHITE, 4)
    draw_line(c + Vector2(6, 3), c + Vector2(5, -14), WHITE, 4)
    draw_line(c + Vector2(5, -14), c + Vector2(0, -14), WHITE, 4)
    draw_line(c + Vector2(0, -14), c + Vector2(-1, 2), WHITE, 4)

func _draw_flash_icon(c: Vector2) -> void:
    draw_colored_polygon(PackedVector2Array([
        c + Vector2(-7, -18),
        c + Vector2(7, -18),
        c + Vector2(5, -7),
        c + Vector2(-5, -7)
    ]), WHITE)
    draw_rect(Rect2(c + Vector2(-5, -7), Vector2(10, 22)), WHITE)
    draw_line(c + Vector2(-12, 18), c + Vector2(12, 18), WHITE, 3)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_start(event.index, event.position)
        else:
            _touch_end(event.index)
        get_viewport().set_input_as_handled()

    elif event is InputEventScreenDrag:
        _touch_move(event.index, event.position, event.relative)
        get_viewport().set_input_as_handled()

func _touch_start(index: int, pos: Vector2) -> void:
    if pos.distance_to(_joy_center()) < 95 and joy_pointer == -1:
        joy_pointer = index
        _update_joy(pos)
        return

    if pos.distance_to(_run_center()) < 58 and run_pointer == -1:
        run_pointer = index
        run_changed.emit(true)
        return

    if pos.distance_to(_pickup_center()) < 48:
        interact_pressed.emit()
        return

    if pos.distance_to(_flash_center()) < 48:
        flashlight_pressed.emit()
        return

    if pos.x > size.x * 0.42 and pos.y > 100.0 \
            and pos.y < size.y - 100.0 and look_pointer == -1:
        look_pointer = index

func _touch_move(index: int, pos: Vector2,
        relative: Vector2) -> void:
    if index == joy_pointer:
        _update_joy(pos)
    elif index == look_pointer:
        look_changed.emit(relative)

func _touch_end(index: int) -> void:
    if index == joy_pointer:
        joy_pointer = -1
        joy_vector = Vector2.ZERO
        move_changed.emit(Vector2.ZERO)
        queue_redraw()

    if index == look_pointer:
        look_pointer = -1

    if index == run_pointer:
        run_pointer = -1
        run_changed.emit(false)

func _update_joy(pos: Vector2) -> void:
    var delta := pos - _joy_center()
    joy_vector = delta.limit_length(68.0) / 68.0
    move_changed.emit(joy_vector)
    queue_redraw()
