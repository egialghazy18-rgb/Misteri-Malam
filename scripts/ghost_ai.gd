extends CharacterBody3D

signal caught

const Textures := preload("res://scripts/textures.gd")
# [gambar, tinggi dalam meter]
const KINDS := [["kunti", 2.1], ["merangkak", 1.5], ["pocong", 2.0]]

var active := false
var player: CharacterBody3D
var speed := 2.6
var kind := 0
var time := 0.0
var figure: MeshInstance3D
var material: ShaderMaterial
var texture: Texture2D
var far_time := 0.0
var stun := 0.0

func setup(target: CharacterBody3D, start: Vector3, difficulty: int, ghost_kind: int) -> void:
    player = target
    kind = ghost_kind
    speed = [2.1, 2.7, 3.4][difficulty]
    global_position = start
    texture = Textures.get_texture("res://assets/ghosts/%s.png" % KINDS[kind][0])
    var height: float = KINDS[kind][1]
    var width := height * texture.get_width() / texture.get_height()
    var quad := QuadMesh.new()
    quad.size = Vector2(width, height)
    quad.center_offset = Vector3(0, height * 0.5, 0)
    quad.subdivide_width = 14
    quad.subdivide_depth = 24
    material = ShaderMaterial.new()
    material.shader = load("res://shaders/ghost.gdshader")
    material.set_shader_parameter("tex", texture)
    material.set_shader_parameter("kind", kind)
    material.set_shader_parameter("half_width", width * 0.5)
    figure = MeshInstance3D.new()
    figure.mesh = quad
    figure.material_override = material
    figure.extra_cull_margin = 2.0
    add_child(figure)

func retreat() -> void:
    var behind: Vector3 = player.global_transform.basis.z * 16.0
    var p := player.global_position + behind
    if absf(p.x) > 32.0 or absf(p.z) > 32.0:
        p = player.global_position - behind
    global_position = Vector3(clampf(p.x, -32, 32), 0, clampf(p.z, -32, 32))

func wake_up() -> void:
    active = true

func speed_up() -> void:
    speed += 0.18

# Hantu menembus benda, jadi tidak pernah nyangkut.
func _physics_process(delta: float) -> void:
    if player == null:
        return
    time += delta
    var move := 1.0
    var lift := 0.0
    if kind == 2:
        # Pocong melompat-lompat
        var hop := fmod(time * (1.7 if active else 0.6), 1.0)
        lift = sin(minf(hop / 0.65, 1.0) * PI) * (0.55 if active else 0.12)
        move = 1.55 if hop < 0.65 else 0.0
    elif kind == 1:
        move = 0.55 + absf(sin(time * 5.0)) * 0.75
    else:
        lift = 0.06 + sin(time * 2.2) * 0.06
    figure.position.y = lift
    material.set_shader_parameter("moving", 1.0 if active else 0.0)
    if not active:
        return
    if stun > 0.0:
        stun -= delta
        return
    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    var current := speed
    var forward: Vector3 = -player.camera.global_transform.basis.z
    if player.flash_on and distance < 12.0 and forward.dot(-to_player.normalized()) > 0.9:
        current *= 0.45
    # Jongkok dengan senter mati membuat dia susah menemukanmu.
    if player.crouching and not player.flash_on and distance > 6.0:
        current *= 0.25
    global_position += to_player.normalized() * current * move * delta
    far_time = far_time + delta if distance > 22.0 else 0.0
    if far_time > 7.0:
        far_time = 0.0
        var behind: Vector3 = player.global_transform.basis.z * 13.0
        global_position = Vector3(clampf(player.global_position.x + behind.x, -32, 32), 0, clampf(player.global_position.z + behind.z, -32, 32))
    if distance < 1.1:
        stun = 3.0
        caught.emit()
