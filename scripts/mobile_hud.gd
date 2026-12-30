extends Control

signal move_changed(direction: Vector2)
signal run_changed(pressed: bool)
signal interact_pressed
signal flashlight_pressed
signal look_changed(delta: Vector2)

var joy_active := false
var joy_pointer := -1
var joy_vector := Vector2.ZERO
var look_pointer := -1
var run_pointer := -1
var last_look := Vector2.ZERO
var running := false

const WHITE := Color(0.94, 0.96, 1.0)
const RED := Color(0.85, 0.12, 0.17)
const GLASS := Color(0.025, 0.035, 0.055, 0.76)
const BORDER := Color(0.75, 0.82, 0.92, 0.25)

func _ready():
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    queue_redraw()

func _process(_delta):
    queue_redraw()

func _joy_center() -> Vector2:
    return Vector2(116, size.y - 132)

func _run_center() -> Vector2:
    return Vector2(size.x - 105, size.y - 145)

func _pickup_center() -> Vector2:
    return Vector2(size.x - 108, size.y - 285)

func _flash_center() -> Vector2:
    return Vector2(size.x - 235, size.y - 92)

func _draw():
    if size.x < 100:
        return

    # Mission panel
    _panel(Vector2(22, 22), Vector2(270, 76))
    draw_string(ThemeDB.fallback_font, Vector2(40, 49),
        "TUJUAN MISI", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.32, 0.34))
    draw_string(ThemeDB.fallback_font, Vector2(40, 75),
        "Temukan sesajen", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, WHITE)

    # Battery panel
    _panel(Vector2(size.x - 170, 22), Vector2(148, 48))
    draw_circle(Vector2(size.x - 148, 46), 7, Color(0.35, 0.9, 0.55))
    draw_string(ThemeDB.fallback_font, Vector2(size.x - 130, 51),
        "SENTER  80%", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, WHITE)

    # Joystick
    var jc := _joy_center()
    draw_circle(jc, 69, Color(0.02, 0.025, 0.04, 0.30))
    draw_arc(jc, 69, 0, TAU, 64, BORDER, 2.0, true)
    draw_arc(jc, 53, 0, TAU, 64, Color(1, 1, 1, 0.10), 1.0, true)
    draw_circle(jc + joy_vector * 36, 27, Color(0.18, 0.22, 0.29, 0.88))
    draw_arc(jc + joy_vector * 36, 27, 0, TAU, 48, Color(1,1,1,0.5), 2.0, true)

    # Run button
    _button(_run_center(), 49, RED, "LARI")
    _draw_run_icon(_run_center())

    # Pickup button
    _button(_pickup_center(), 37, Color(0.12, 0.16, 0.22, 0.92), "AMBIL")
    _draw_hand_icon(_pickup_center())

    # Flashlight button
    _button(_flash_center(), 37, Color(0.12, 0.16, 0.22, 0.92), "SENTER")
    _draw_flash_icon(_flash_center())

    # Stamina bar
    var bar_pos := Vector2(size.x - 205, size.y - 42)
    draw_string(ThemeDB.fallback_font, bar_pos, "STAMINA",
        HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1,1,1,0.75))
    draw_rect(Rect2(bar_pos + Vector2(0, 8), Vector2(165, 7)),
        Color(0.05, 0.06, 0.08, 0.8), true)
    draw_rect(Rect2(bar_pos + Vector2(0, 8), Vector2(125, 7)),
        Color(0.88, 0.18, 0.20), true)

    # Pause
    _panel(Vector2(size.x - 57, 84), Vector2(35, 35))
    draw_rect(Rect2(size.x - 46, 94, 4, 15), WHITE)
    draw_rect(Rect2(size.x - 37, 94, 4, 15), WHITE)

func _panel(pos: Vector2, panel_size: Vector2):
    draw_rect(Rect2(pos, panel_size), GLASS, true)
    draw_rect(Rect2(pos, panel_size), BORDER, false, 1.0)

func _button(center: Vector2, radius: float, color: Color, label: String):
    draw_circle(center, radius, color)
    draw_arc(center, radius, 0, TAU, 64, Color(1,1,1,0.35), 2.0, true)
    draw_string(ThemeDB.fallback_font,
        center + Vector2(-radius, radius + 18), label,
        HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 10, WHITE)

func _draw_run_icon(c: Vector2):
    draw_circle(c + Vector2(2, -20), 7, WHITE)
    draw_line(c + Vector2(0, -11), c + Vector2(-8, 5), WHITE, 5)
    draw_line(c + Vector2(-4, -5), c + Vector2(15, 1), WHITE, 5)
    draw_line(c + Vector2(-7, 4), c + Vector2(-20, 18), WHITE, 5)
    draw_line(c + Vector2(-7, 4), c + Vector2(10, 17), WHITE, 5)
    draw_line(c + Vector2(0, -10), c + Vector2(13, -15), WHITE, 4)

func _draw_hand_icon(c: Vector2):
    draw_line(c + Vector2(-12, 5), c + Vector2(-5, 14), WHITE, 4)
    draw_line(c + Vector2(-5, 14), c + Vector2(11, 8), WHITE, 4)
    draw_line(c + Vector2(11, 8), c + Vector2(15, -5), WHITE, 4)
    draw_line(c + Vector2(15, -5), c + Vector2(10, -7), WHITE, 4)
    draw_line(c + Vector2(10, -7), c + Vector2(6, 3), WHITE, 4)
    draw_line(c + Vector2(6, 3), c + Vector2(5, -14), WHITE, 4)
    draw_line(c + Vector2(5, -14), c + Vector2(0, -14), WHITE, 4)
    draw_line(c + Vector2(0, -14), c + Vector2(-1, 2), WHITE, 4)

func _draw_flash_icon(c: Vector2):
    draw_colored_polygon(PackedVector2Array([
        c + Vector2(-7, -18), c + Vector2(7, -18),
        c + Vector2(5, -7), c + Vector2(-5, -7)
    ]), WHITE)
    draw_rect(Rect2(c + Vector2(-5, -7), Vector2(10, 22)), WHITE, true)
    draw_line(c + Vector2(-12, 18), c + Vector2(12, 18), WHITE, 3)


func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            _touch_start(event.index, event.position)
        else:
            _touch_end(event.index)
        get_viewport().set_input_as_handled()

    elif event is InputEventScreenDrag:
        _touch_move(event.index, event.position, event.relative)
        get_viewport().set_input_as_handled()

    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _touch_start(-2, event.position)
        else:
            _touch_end(-2)

    elif event is InputEventMouseMotion:
        if joy_pointer == -2 or look_pointer == -2:
            _touch_move(-2, event.position, event.relative)

func _touch_start(index: int, pos: Vector2):
    if pos.distance_to(_joy_center()) < 85 and joy_pointer == -1:
        joy_pointer = index
        joy_active = true
        _update_joy(pos)
        return

    if pos.distance_to(_run_center()) < 55 and run_pointer == -1:
        run_pointer = index
        running = true
        run_changed.emit(true)
        return

    if pos.distance_to(_pickup_center()) < 45:
        interact_pressed.emit()
        return

    if pos.distance_to(_flash_center()) < 45:
        flashlight_pressed.emit()
        return

    # Area swipe kamera: sisi kanan bagian tengah layar.
    if pos.x >= size.x * 0.42 and pos.y > 140.0 and pos.y < size.y - 120.0 and look_pointer == -1:
        look_pointer = index

func _touch_move(index: int, pos: Vector2, relative: Vector2):
    if index == joy_pointer:
        _update_joy(pos)
    elif index == look_pointer:
        look_changed.emit(relative)

func _touch_end(index: int):
    if index == joy_pointer:
        joy_pointer = -1
        joy_active = false
        joy_vector = Vector2.ZERO
        move_changed.emit(Vector2.ZERO)

    if index == look_pointer:
        look_pointer = -1

    if index == run_pointer:
        run_pointer = -1
        running = false
        run_changed.emit(false)

func _update_joy(pos: Vector2):
    var delta := pos - _joy_center()
    joy_vector = delta.limit_length(69.0) / 69.0
    move_changed.emit(joy_vector)
