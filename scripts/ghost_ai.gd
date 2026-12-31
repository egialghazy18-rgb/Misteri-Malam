extends CharacterBody3D

signal caught

var active := false
var player: CharacterBody3D
var speed := 2.6
var spawn := Vector3.ZERO
var time := 0.0
var figure: Node3D
var far_time := 0.0

func _ready() -> void:
    figure = Node3D.new()
    add_child(figure)
    var dress := _mat(Color(0.82, 0.84, 0.82), 0.25)
    var skin := _mat(Color(0.6, 0.66, 0.62), 0.25)
    var hair := _mat(Color(0.008, 0.006, 0.008), 0.0)
    var eye := _mat(Color(1.0, 0.05, 0.03), 4.0)
    _part(_cylinder(0.2, 0.55, 1.35), Vector3(0, 0.85, 0), dress)
    for x in [-0.3, 0.3]:
        _part(_cylinder(0.06, 0.09, 0.85), Vector3(x, 1.12, -0.05), dress).rotation_degrees.z = x * 40.0
        _part(_cylinder(0.03, 0.05, 0.22), Vector3(x * 1.55, 0.66, -0.05), skin)
    _part(SphereMesh.new(), Vector3(0, 1.73, 0), skin).scale = Vector3(0.36, 0.42, 0.36)
    _part(SphereMesh.new(), Vector3(0, 1.82, 0.06), hair).scale = Vector3(0.47, 0.42, 0.45)
    _part(_cylinder(0.2, 0.34, 0.95), Vector3(0, 1.38, 0.13), hair)
    for x in [-0.17, 0.17]:
        _part(_cylinder(0.05, 0.02, 0.75), Vector3(x, 1.5, -0.13), hair)
    _part(_cylinder(0.04, 0.01, 0.4), Vector3(0.02, 1.68, -0.19), hair)
    for x in [-0.07, 0.07]:
        _part(SphereMesh.new(), Vector3(x, 1.73, -0.17), eye).scale = Vector3.ONE * 0.035
    var glow := OmniLight3D.new()
    glow.position = Vector3(0, 1.3, -0.7)
    glow.light_color = Color(0.6, 0.75, 0.8)
    glow.light_energy = 0.6
    glow.omni_range = 2.8
    add_child(glow)

func _mat(color: Color, glow: float) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    if glow > 0.0:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = glow
    return m

func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
    var c := CylinderMesh.new()
    c.top_radius = top
    c.bottom_radius = bottom
    c.height = height
    c.radial_segments = 10
    return c

func _part(shape: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.mesh = shape
    item.position = pos
    item.material_override = material
    figure.add_child(item)
    return item

func setup(target: CharacterBody3D, start: Vector3, difficulty: int) -> void:
    player = target
    spawn = start
    speed = [2.1, 2.7, 3.4][difficulty]
    global_position = start

func wake_up() -> void:
    active = true

func speed_up() -> void:
    speed += 0.18

# Hantu melayang menembus benda, jadi tidak pernah nyangkut.
func _physics_process(delta: float) -> void:
    if player == null:
        return
    time += delta
    figure.position.y = 0.12 + sin(time * 2.2) * 0.1
    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    if distance > 0.3:
        rotation.y = atan2(-to_player.x, -to_player.z)
    if not active:
        return
    var current := speed
    var forward: Vector3 = -player.camera.global_transform.basis.z
    if player.flashlight.visible and distance < 12.0 and forward.dot(-to_player.normalized()) > 0.9:
        current *= 0.45
    global_position += to_player.normalized() * current * delta
    far_time = far_time + delta if distance > 22.0 else 0.0
    if far_time > 7.0:
        far_time = 0.0
        var behind: Vector3 = player.global_transform.basis.z * 13.0
        global_position = Vector3(clampf(player.global_position.x + behind.x, -32, 32), 0, clampf(player.global_position.z + behind.z, -32, 32))
    if distance < 1.1:
        active = false
        caught.emit()
