extends CharacterBody3D

signal caught

const Textures := preload("res://scripts/textures.gd")
const Model := preload("res://scripts/ghost_model.gd")
const KINDS := [["kunti", 2.1], ["merangkak", 1.5], ["pocong", 2.0]]

var active := false
var hunting := false
var aggression := 0.0
var player: CharacterBody3D
var speed := 2.4
var kind := 0
var time := 0.0
var figure: MeshInstance3D
var material: ShaderMaterial
var texture: Texture2D
var home := Vector3.ZERO
var stun := 0.0
var jump_timer := 10.0
var model: Node3D
var facing := 0.0

func setup(target: CharacterBody3D, start: Vector3, difficulty: int, ghost_kind: int) -> void:
    player = target
    kind = ghost_kind
    home = start
    speed = [1.9, 2.4, 3.0][difficulty]
    global_position = start
    texture = Textures.get_texture("res://assets/ghosts/%s.png" % KINDS[kind][0])
    var height: float = KINDS[kind][1]
    var width := height * texture.get_width() / texture.get_height()
    var quad := QuadMesh.new()
    quad.size = Vector2(width, height)
    quad.center_offset = Vector3(0, height * 0.5, 0)
    quad.subdivide_width = 18
    quad.subdivide_depth = 30
    material = ShaderMaterial.new()
    material.shader = load("res://shaders/ghost.gdshader")
    material.set_shader_parameter("tex", texture)
    material.set_shader_parameter("kind", kind)
    material.set_shader_parameter("half_width", width * 0.5)
    material.set_shader_parameter("height", height)
    figure = MeshInstance3D.new()
    figure.mesh = quad
    figure.material_override = material
    figure.extra_cull_margin = 3.0
    add_child(figure)
    model = Model.new()
    add_child(model)
    model.build(kind)
    apply_style()

func apply_style() -> void:
    figure.visible = not SaveManager.ghost_3d
    model.visible = SaveManager.ghost_3d

func wake_up() -> void:
    if not active:
        active = true
        stun = 6.0

func seen() -> bool:
    var forward: Vector3 = -player.camera.global_transform.basis.z
    var to_ghost := global_position - player.global_position
    to_ghost.y = 0.0
    return forward.dot(to_ghost.normalized()) > 0.75 and to_ghost.length() < 22.0

func lit() -> bool:
    return player.flash_on and seen() and global_position.distance_to(player.global_position) < 16.0

func _place(distance: float, angle: float) -> void:
    var forward: Vector3 = -player.global_transform.basis.z
    var p := player.global_position + forward.rotated(Vector3.UP, angle) * distance
    global_position = Vector3(clampf(p.x, -32, 32), 0, clampf(p.z, -32, 32))

func retreat() -> void:
    _place(17.0, PI)
    stun = 4.0

# Jebakan / jawaban salah: muncul di belakang pemain.
func ambush() -> void:
    active = true
    _place(8.0, PI)
    stun = 0.8

# Hantu menembus benda, jadi tidak pernah nyangkut.
func _physics_process(delta: float) -> void:
    if player == null:
        return
    time += delta
    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    var direction := to_player.normalized()
    var move := Vector3.ZERO
    var factor := 0.0
    var frozen := false
    stun = maxf(stun - delta, 0.0)

    if not active:
        # Berkeliaran pelan sebelum memburu.
        var goal := home + Vector3(sin(time * 0.35) * 5.0, 0, cos(time * 0.27) * 3.0)
        move = (goal - global_position).limit_length(1.0) * 0.9
    elif stun <= 0.0:
        factor = 1.0 + aggression * 0.35 + (0.2 if hunting else 0.0)
        jump_timer -= delta
        if kind == 0:
            # Kuntilanak: melayang meliuk, sesekali pindah tempat.
            move = direction.rotated(Vector3.UP, sin(time * 1.3) * 0.7) * speed * factor
            if jump_timer <= 0.0 and distance > 10.0:
                jump_timer = randf_range(8.0, 15.0) - aggression * 4.0
                _place(randf_range(9.0, 13.0), randf_range(-0.6, 0.6))
                stun = 1.3
        elif kind == 1:
            # Merangkak: mengintai, menerkam saat tidak dilihat.
            var pace := 0.7 if seen() else 1.35
            if distance > 12.0 and not hunting:
                pace *= 0.6
            move = direction * speed * factor * pace * (0.4 + absf(sin(time * 5.0)) * 0.9)
        else:
            # Pocong: diam saat disorot, melompat saat dipunggungi.
            frozen = lit() and distance > 2.5
            var hop := fmod(time * 1.7, 1.0)
            if not frozen and hop < 0.65:
                move = direction * speed * factor * 1.6
            if frozen and hunting:
                move = direction * speed * 0.2
            if jump_timer <= 0.0 and not seen() and distance > 9.0:
                jump_timer = randf_range(9.0, 16.0)
                _place(7.0, PI)
                stun = 1.0
        if lit() and kind != 2:
            move *= 0.5
        if player.crouching and not player.flash_on and distance > 6.0 and not hunting:
            move *= 0.25
    global_position += move * delta
    global_position.y = 0.0

    var lift := 0.08 + sin(time * 2.2) * 0.09
    var squash := 1.0
    if kind == 1:
        lift = absf(sin(time * 5.0)) * 0.08
    elif kind == 2:
        var hop := fmod(time * (1.7 if active else 0.8), 1.0)
        var air := sin(minf(hop / 0.65, 1.0) * PI)
        lift = 0.0 if frozen else air * (0.6 if active else 0.3)
        squash = 1.0 if frozen else 0.9 + air * 0.14
    figure.position.y = lift
    if SaveManager.ghost_3d:
        # Saat berjalan menghadap arah jalan, saat diam menatap pemain.
        var look: Vector3 = move if move.length() > 0.15 else direction
        facing = lerp_angle(facing, atan2(-look.x, -look.z), minf(delta * 6.0, 1.0))
        model.rotation.y = facing
        model.position.y = lift if kind == 2 else 0.0
        model.scale = Vector3(2.0 - squash, squash, 2.0 - squash)
        model.animate(delta, move.length() * delta, frozen)
    material.set_shader_parameter("moving", clampf(move.length() / 2.0, 0.0, 1.0))
    material.set_shader_parameter("squash", squash)
    material.set_shader_parameter("still", 1.0 if frozen else 0.0)

    if active and stun <= 0.0 and distance < 1.15:
        stun = 3.0
        caught.emit()
