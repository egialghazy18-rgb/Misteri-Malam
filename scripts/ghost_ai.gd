extends CharacterBody3D

@export var speed := 2.8
@export var detection_range := 13.0
var active := false
var player: Node3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void:
    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.9
    capsule.radius = 0.42
    collider.shape = capsule
    collider.position.y = 0.95
    add_child(collider)

    var body := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = 0.42
    mesh.height = 1.9
    body.mesh = mesh
    body.position.y = 0.95
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.7, 0.72, 0.68)
    mat.emission_enabled = true
    mat.emission = Color(0.12, 0.13, 0.12)
    body.material_override = mat
    add_child(body)

    var face_light := OmniLight3D.new()
    face_light.position = Vector3(0, 1.55, -0.25)
    face_light.light_color = Color(0.8, 0.04, 0.025)
    face_light.light_energy = 0.7
    face_light.omni_range = 2.2
    add_child(face_light)

    player = get_parent().get_node_or_null("Player")

func wake_up() -> void:
    active = true

func _physics_process(delta: float) -> void:
    if not active or player == null:
        return
    var distance := global_position.distance_to(player.global_position)
    if distance <= detection_range:
        var target := player.global_position
        target.y = global_position.y
        var direction := (target - global_position).normalized()
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        look_at(Vector3(target.x, global_position.y, target.z), Vector3.UP)
        if distance < 1.25:
            get_parent().player_caught()
    else:
        velocity.x = move_toward(velocity.x, 0.0, speed * delta)
        velocity.z = move_toward(velocity.z, 0.0, speed * delta)
    move_and_slide()
