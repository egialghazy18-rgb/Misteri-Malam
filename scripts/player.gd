extends CharacterBody3D

const Audio := preload("res://scripts/audio.gd")

@export var walk_speed := 3.8
@export var sprint_speed := 6.4
@export var touch_sensitivity := 0.0035

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D
var flashlight: SpotLight3D
var mobile_move := Vector2.ZERO
var mobile_running := false
var yaw := 0.0
var pitch := 0.0
var stamina := 1.0
var battery := 1.0
var tired := false
var step := 0.0
var step_sound: AudioStreamPlayer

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
    camera.fov = 75
    add_child(camera)
    camera.current = true
    flashlight = SpotLight3D.new()
    flashlight.position = Vector3(0.15, -0.15, 0)
    flashlight.light_color = Color(1.0, 0.95, 0.82)
    flashlight.light_energy = 3.5
    flashlight.spot_range = 22
    flashlight.spot_angle = 34
    camera.add_child(flashlight)
    step_sound = Audio.player(self, "step", -10.0)

func set_yaw(value: float) -> void:
    yaw = value
    rotation.y = yaw

func set_move(direction: Vector2) -> void:
    mobile_move = direction

func set_run(pressed: bool) -> void:
    mobile_running = pressed

func look(delta: Vector2) -> void:
    var amount := touch_sensitivity * SaveManager.sensitivity
    set_yaw(yaw - delta.x * amount)
    pitch = clampf(pitch - delta.y * amount, -1.3, 1.3)
    camera.rotation.x = pitch

func toggle_flashlight() -> void:
    if battery > 0.0:
        flashlight.visible = not flashlight.visible

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        look(event.relative * 0.65)
    if event.is_action_pressed("flashlight"):
        toggle_flashlight()

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    if mobile_move.length() > 0.08:
        input_dir = mobile_move
    var direction := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
    var sprinting := (mobile_running or Input.is_action_pressed("sprint")) and not tired and input_dir.length() > 0.1
    if sprinting:
        stamina = maxf(stamina - delta * 0.2, 0.0)
        tired = stamina <= 0.0
    else:
        stamina = minf(stamina + delta * 0.12, 1.0)
        if stamina > 0.3:
            tired = false
    var speed := sprint_speed if sprinting else walk_speed
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()

    # Baterai turun saat nyala, terisi pelan saat mati.
    if flashlight.visible:
        battery = maxf(battery - delta / 150.0, 0.0)
        if battery <= 0.0:
            flashlight.visible = false
    else:
        battery = minf(battery + delta / 60.0, 1.0)

    if input_dir.length() > 0.1 and is_on_floor():
        step += delta * speed
        camera.position.y = 1.55 + sin(step * 2.6) * 0.045
        if step > 2.2:
            step = 0.0
            step_sound.pitch_scale = randf_range(0.85, 1.15)
            step_sound.play()
