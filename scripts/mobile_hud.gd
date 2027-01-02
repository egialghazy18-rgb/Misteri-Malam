extends Control

signal move_changed(direction: Vector2)
signal run_changed(pressed: bool)
signal interact_pressed
signal flashlight_pressed
signal pause_pressed
signal crouch_pressed
signal bag_pressed
signal mic_pressed
signal look_changed(delta: Vector2)

const WHITE := Color(0.94, 0.92, 0.93)
const RED := Color(0.88, 0.06, 0.1)
const GLASS := Color(0.02, 0.01, 0.018, 0.75)

var joy_pointer := -1
var look_pointer := -1
var run_pointer := -1
var joy_vector := Vector2.ZERO

var objective := ""
var take_label := "Ambil"
var speed := 0.0
var yaw := 0.0
var pitch := 0.0
var last_yaw := 0.0
var last_pitch := 0.0
var lag := Vector2.ZERO
var stride := 0.0
var walk := 0.0
var idle := 0.0
var reaching := 0.0
var click := 0.0
var was_on := true
var low := 0.0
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
var icons := {}
var online := false
var mic_on := true
var downed := false
var team: Array = []  # [teks, warna]

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    for id in ["lari", "jongkok", "senter", "tas", "ambil", "tangan_kiri", "tangan_kanan", "btn", "btn_on", "knob", "panel"]:
        icons[id] = load("res://assets/hud/%s.png" % id)

func show_message(text: String) -> void:
    message = text
    message_time = 4.0

func _process(delta: float) -> void:
    message_time -= delta
    # Gerak tangan: napas, ayunan langkah, ketinggalan saat menoleh, jongkok.
    idle += delta
    stride += delta * speed * 2.1
    walk = lerpf(walk, clampf(speed / 4.0, 0.0, 1.7), minf(delta * 8.0, 1.0))
    var turned := Vector2(wrapf(yaw - last_yaw, -PI, PI), pitch - last_pitch)
    last_yaw = yaw
    last_pitch = pitch
    lag += Vector2(turned.x, turned.y) * 420.0
    lag = lag.limit_length(80.0).lerp(Vector2.ZERO, minf(delta * 7.0, 1.0))
    reaching = maxf(reaching - delta, 0.0)
    if flash_on != was_on:
        was_on = flash_on
        click = 0.25
    click = maxf(click - delta, 0.0)
    low = lerpf(low, 1.0 if crouching else 0.0, minf(delta * 8.0, 1.0))
    queue_redraw()

func reach() -> void:
    reaching = 0.6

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

func _mic_center() -> Vector2:
    return Vector2(size.x - 72, 180)

func _text(pos: Vector2, text: String, font_size: int, color: Color, width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string_outline(get_theme_default_font(), pos, text, align, width, font_size, 5, Color(0, 0, 0, color.a * 0.8))
    draw_string(get_theme_default_font(), pos, text, align, width, font_size, color)

func _round(center: Vector2, radius: float, icon: String, label: String, lit: bool) -> void:
    var outer := radius * 1.14
    draw_texture_rect(icons["btn_on" if lit else "btn"], Rect2(center - Vector2(outer, outer), Vector2(outer, outer) * 2.0), false)
    var side := radius * 1.2
    if icon != "":
        draw_texture_rect(icons[icon], Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side)), false)
    if label != "":
        _text(center + Vector2(-radius, radius + 18), label, 19, WHITE, radius * 2, HORIZONTAL_ALIGNMENT_CENTER)

func _hand(id: String, x: float, right: bool) -> void:
    var texture: Texture2D = icons[id]
    var area := texture.get_size() * (size.y / 941.0)
    var side := 1.0 if right else -1.0
    var offset := Vector2(sin(idle * 1.4 + side) * 5.0, sin(idle * 2.1) * 7.0)
    offset += Vector2(sin(stride) * 30.0, absf(cos(stride)) * 26.0 + sin(stride) * 30.0 * side) * walk
    offset += lag + Vector2(0, low * 45.0)
    offset += Vector2(randf_range(-4, 4), randf_range(-4, 4)) * danger
    var angle := sin(idle * 1.1 + side) * 0.02 + sin(stride) * 0.06 * walk * side + lag.x * 0.0012
    if right:
        offset.y += sin(click / 0.25 * PI) * 24.0
    else:
        var grab := sin(reaching / 0.6 * PI)
        offset += Vector2(size.x * 0.17, -size.y * 0.2) * grab
        angle += 0.3 * grab
    var tone := Color(1.15, 1.05, 0.95) if flash_on else Color(0.55, 0.6, 0.75)
    draw_set_transform(Vector2(x, size.y + 40) + offset, angle)
    draw_texture_rect(texture, Rect2(Vector2(-area.x * 0.5, -area.y - 8), area), false, tone)
    draw_set_transform(Vector2.ZERO)

func _draw() -> void:
    if SaveManager.hands and not SaveManager.third_person:
        _hand("tangan_kiri", size.x * 0.29, false)
        _hand("tangan_kanan", size.x * 0.68, true)
    if SaveManager.show_fps:
        _text(Vector2(size.x - 260, 76), "%d FPS" % Engine.get_frames_per_second(), 18, Color(0.6, 1.0, 0.6))

    # Tepi merah saat hantu dekat
    if danger > 0.0:
        for i in 6:
            draw_rect(Rect2(Vector2.ONE * i * 14, size - Vector2.ONE * i * 28), Color(0.7, 0, 0, danger * 0.3 * (1.0 - i / 6.0)), false, 14)

    var pc := _pause_center()
    _round(pc, 38, "", "", false)
    draw_rect(Rect2(pc + Vector2(-13, -17), Vector2(9, 34)), WHITE)
    draw_rect(Rect2(pc + Vector2(5, -17), Vector2(9, 34)), WHITE)
    _round(_bag_center(), 44, "tas", "", false)

    if online:
        var mc := _mic_center()
        _round(mc, 38, "", "", mic_on)
        draw_circle(mc + Vector2(0, -10), 8, WHITE)
        draw_rect(Rect2(mc + Vector2(-8, -10), Vector2(16, 12)), WHITE)
        draw_circle(mc + Vector2(0, 2), 8, WHITE)
        draw_arc(mc + Vector2(0, 1), 15, 0.0, PI, 20, WHITE, 3.0, true)
        draw_line(mc + Vector2(0, 16), mc + Vector2(0, 23), WHITE, 3.0)
        if not mic_on:
            draw_line(mc + Vector2(-18, -18), mc + Vector2(18, 20), RED, 5.0, true)
        var row := 240.0
        for entry in team:
            _text(Vector2(24, row), entry[0], 17, entry[1])
            row += 26.0
        if downed:
            _text(Vector2(0, size.y * 0.62), "KAMU JATUH. Tunggu teman menolong.", 30, Color(1.0, 0.4, 0.35), size.x, HORIZONTAL_ALIGNMENT_CENTER)

    # Kotak tujuan
    draw_texture_rect(icons["panel"], Rect2(24, 118, 470, 92), false)
    draw_circle(Vector2(54, 148), 15, RED)
    _text(Vector2(50, 156), "!", 22, WHITE)
    _text(Vector2(76, 155), "Tujuan Utama:", 22, Color(1.0, 0.25, 0.28))
    _text(Vector2(76, 184), objective, 19, WHITE, 384)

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
    draw_texture_rect(icons["btn"], Rect2(jc - Vector2(122, 122), Vector2(244, 244)), false, Color(1, 1, 1, 0.8))
    for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        var side: Vector2 = d.orthogonal() * 10.0
        draw_colored_polygon(PackedVector2Array([jc + d * 94, jc + d * 78 + side, jc + d * 78 - side]), Color(1, 1, 1, 0.55))
    draw_texture_rect(icons["knob"], Rect2(jc + joy_vector * 60 - Vector2(54, 54), Vector2(108, 108)), false)

    _round(_run_center(), 62, "lari", "Lari", run_pointer != -1)
    _round(_crouch_center(), 58, "jongkok", "Jongkok", crouching)
    _round(_flash_center(), 68, "senter", "Senter", flash_on)
    draw_arc(_flash_center(), 74, -PI / 2, -PI / 2 + TAU * maxf(battery, 0.001), 64, Color(1.0, 0.8, 0.3), 5.0, true)
    if can_take:
        _round(_take_center(), 62, "ambil", take_label, true)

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
    elif online and pos.distance_to(_mic_center()) < 54:
        mic_pressed.emit()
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
