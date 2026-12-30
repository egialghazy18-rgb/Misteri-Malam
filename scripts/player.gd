extends CharacterBody3D

@export var walk_speed := 4.0
@export var sprint_speed := 6.5
@export var mouse_sensitivity := 0.0022
@export var touch_sensitivity := 0.0030

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D
var flashlight: SpotLight3D
var mobile_move := Vector2.ZERO
var mobile_running := false
var yaw := 0.0
var pitch := 0.0

func _ready() -> void:
    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.height = 1.7
    capsule.radius = 0.35
    collider.shape = capsule
    collider.position.y = 0.85
    add_child(collider)

    camera = Camera3D.new()
    camera.position = Vector3(0, 1.55, 0)
    camera.current = true
    camera.fov = 78
    add_child(camera)

    flashlight = SpotLight3D.new()
    flashlight.position = Vector3(0, -0.12, -0.1)
    flashlight.rotation_degrees.x = -5
    flashlight.light_energy = 3.2
    flashlight.spot_range = 19
    flashlight.spot_angle = 35
    flashlight.shadow_enabled = true
    camera.add_child(flashlight)

    if OS.has_feature("mobile"):
        _build_mobile_hud()

func _build_mobile_hud() -> void:
    var hud_scene := load("res://scenes/mobile_hud.tscn") as PackedScene
    if hud_scene == null:
        push_error("Mobile HUD scene tidak ditemukan!")
        return

    var hud_layer := CanvasLayer.new()
    hud_layer.name = "MobileHUDLayer"
    hud_layer.layer = 20
    get_tree().current_scene.add_child(hud_layer)

    var hud := hud_scene.instantiate()
    hud.name = "MobileHUD"
    hud_layer.add_child(hud)

    hud.move_changed.connect(_on_mobile_move)
    hud.run_changed.connect(_on_mobile_run)
    hud.interact_pressed.connect(_on_mobile_interact)
    hud.flashlight_pressed.connect(_toggle_flashlight)
    hud.look_changed.connect(_on_mobile_look)

func _on_mobile_move(direction: Vector2) -> void:
    mobile_move = direction

func _on_mobile_run(pressed: bool) -> void:
    mobile_running = pressed

func _on_mobile_interact() -> void:
    Input.action_press("interact")
    await get_tree().process_frame
    Input.action_release("interact")

func _on_mobile_look(delta: Vector2) -> void:
    yaw -= delta.x * touch_sensitivity
    pitch = clampf(
        pitch - delta.y * touch_sensitivity,
        deg_to_rad(-78.0),
        deg_to_rad(78.0)
    )
    rotation.y = yaw
    camera.rotation.x = pitch

func _toggle_flashlight() -> void:
    flashlight.visible = not flashlight.visible

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look_mouse(event.relative)

    if event.is_action_pressed("flashlight"):
        _toggle_flashlight()

    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _look_mouse(relative: Vector2) -> void:
    yaw -= relative.x * mouse_sensitivity
    pitch = clampf(
        pitch - relative.y * mouse_sensitivity,
        deg_to_rad(-78.0),
        deg_to_rad(78.0)
    )
    rotation.y = yaw
    camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    elif velocity.y < 0.0:
        velocity.y = 0.0

    var keyboard_dir := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )

    var input_dir := mobile_move if mobile_move.length() > 0.05 else keyboard_dir
    input_dir = input_dir.limit_length(1.0)

    var direction := (
        transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
    ).normalized()

    var sprinting := mobile_running or Input.is_action_pressed("sprint")
    var speed := sprint_speed if sprinting else walk_speed

    velocity.x = direction.x * speed
    velocity.z = direction.z * speed

    move_and_slide()
