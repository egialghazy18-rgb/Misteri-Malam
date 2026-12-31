extends CanvasLayer
# Jumpscare bertahap: gelap sesaat, muka menerjang, tangan mencakar, layar rusak.

var time := 0.0
var keep := false
var style := 0
var faces: Array = []
var face: TextureRect
var hands: Array = []
var back: ColorRect
var glitch: ShaderMaterial

func _picture(texture: Texture2D) -> TextureRect:
    var image := TextureRect.new()
    image.texture = texture
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(image)
    return image

func _fill() -> ColorRect:
    var rect := ColorRect.new()
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(rect)
    return rect

func start(kind: String, stay: bool, sound: AudioStreamPlayer) -> void:
    layer = 25
    process_mode = Node.PROCESS_MODE_ALWAYS
    keep = stay
    style = randi() % 3
    for suffix in ["", "_2"]:
        faces.append(load("res://assets/ghosts/%s%s.png" % [kind, suffix]))
    back = _fill()
    back.color = Color.BLACK
    face = _picture(faces[0])
    for side in 2:
        var hand := _picture(load("res://assets/ghosts/%s_hand.png" % kind))
        hand.flip_h = side == 1
        hands.append(hand)
    var noise := _fill()
    glitch = ShaderMaterial.new()
    glitch.shader = load("res://shaders/glitch.gdshader")
    noise.material = glitch
    sound.play()
    SaveManager.buzz(600)
    _update()

func _process(delta: float) -> void:
    time += delta
    _update()
    if not keep and time > 1.35:
        queue_free()

func _update() -> void:
    var screen := get_viewport().get_visible_rect().size
    var rush := clampf((time - 0.1) / 0.22, 0.0, 1.0)
    rush = 1.0 - pow(1.0 - rush, 3.0)
    var fade := 1.0 if keep else clampf((1.35 - time) / 0.3, 0.0, 1.0)
    var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * screen.y * (0.035 if time < 0.9 else 0.012)

    face.visible = time > 0.1
    # Mulut membuka-menutup cepat seperti menjerit.
    face.texture = faces[int(time * 14.0) % 2] if time > 0.3 else faces[0]
    var zoom := lerpf(0.25, 1.45, rush) + maxf(time - 0.32, 0.0) * 0.45
    face.size = screen * zoom
    var offset := Vector2.ZERO
    var turn := 0.0
    if style == 1:
        # Menyambar dari samping.
        offset.x = (1.0 - rush) * screen.x * 0.8
        turn = lerpf(0.5, -0.08, rush)
    elif style == 2:
        # Turun terbalik dari atas.
        offset.y = (rush - 1.0) * screen.y * 0.9
        turn = lerpf(PI, 0.05, clampf((time - 0.2) / 0.3, 0.0, 1.0))
    face.pivot_offset = face.size * 0.5
    face.rotation = turn + randf_range(-0.04, 0.04)
    face.position = (screen - face.size) * 0.5 + offset + shake + Vector2(0, screen.y * 0.12 * rush)
    face.modulate = Color(1, 1, 1, fade)

    var reach := clampf((time - 0.28) / 0.18, 0.0, 1.0)
    for side in 2:
        var hand: TextureRect = hands[side]
        var dir := -1.0 if side == 0 else 1.0
        hand.size = Vector2(screen.y, screen.y) * (0.7 + reach * 0.6)
        hand.pivot_offset = hand.size * 0.5
        hand.rotation = -dir * lerpf(0.9, 0.35, reach)
        var away := screen.x * lerpf(0.85, 0.34, reach)
        hand.position = Vector2(screen.x * 0.5 + dir * away, screen.y * lerpf(1.2, 0.68, reach)) - hand.size * 0.5 - shake
        hand.modulate = Color(1, 1, 1, fade)

    var flash := 1.0 if (time > 0.1 and fmod(time, 0.16) < 0.035 and time < 0.8) else 0.0
    back.color = Color(0.35 * flash, 0.0, 0.0, fade)
    glitch.set_shader_parameter("strength", fade * (1.0 if time < 0.9 else 0.45))
    glitch.set_shader_parameter("blackout", 1.0 if (time > 0.06 and time < 0.1) else 0.0)
