extends CharacterBody3D

@export var walk_speed := 4.0
@export var sprint_speed := 6.5
@export var mouse_sensitivity := 0.0022
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D
var flashlight: SpotLight3D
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
        _build_touch_controls()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative)
    elif event is InputEventScreenDrag:
        _look(event.relative)
    if event.is_action_pressed("flashlight"):
        flashlight.visible = not flashlight.visible
    if event.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    var input_dir := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    ).normalized()
    var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()


func _look(relative: Vector2) -> void:
    yaw -= relative.x * mouse_sensitivity
    pitch = clamp(pitch - relative.y * mouse_sensitivity, -1.35, 1.35)
    rotation.y = yaw
    camera.rotation.x = pitch

func _build_touch_controls() -> void:
    var layer := CanvasLayer.new()
    layer.name = "TouchControls"
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root)

    _touch_button(root, "↑", Vector2(104, -174), "move_forward")
    _touch_button(root, "↓", Vector2(104, -62), "move_back")
    _touch_button(root, "←", Vector2(48, -118), "move_left")
    _touch_button(root, "→", Vector2(160, -118), "move_right")
    _touch_button(root, "LARI", Vector2(-220, -174), "sprint")
    _touch_button(root, "SENTER", Vector2(-220, -112), "flashlight")
    _touch_button(root, "AMBIL", Vector2(-220, -50), "interact")

func _touch_button(parent: Control, caption: String, offset: Vector2, action: String) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(54, 54)
    button.anchor_left = 0.0 if offset.x >= 0 else 1.0
    button.anchor_right = button.anchor_left
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.position = offset
    button.modulate = Color(1, 1, 1, 0.72)
    button.button_down.connect(func(): Input.action_press(action))
    button.button_up.connect(func(): Input.action_release(action))
    parent.add_child(button)
