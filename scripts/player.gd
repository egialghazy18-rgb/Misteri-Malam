extends CharacterBody3D

const Audio := preload("res://scripts/audio.gd")

@export var walk_speed := 3.8
@export var sprint_speed := 6.4
@export var touch_sensitivity := 0.0035

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera: Camera3D  # mata: dipakai senter, interaksi, hantu
var view_cam: Camera3D
var body: Node3D
var third_person := true
var pov_button: Button
var flash_on := true
var crouching := false
var flicker := false
var walk_cycle := 0.0
var mobile_move := Vector2.ZERO
var mobile_running := false
var yaw := 0.0
var pitch := 0.0
var stamina := 1.0
var battery := 1.0
var tired := false
var downed := false
var locked := false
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
    view_cam = Camera3D.new()
    view_cam.fov = 72
    camera.add_child(view_cam)
    view_cam.current = true
    body = preload("res://scripts/avatar.gd").new()
    body.top_level = true
    add_child(body)
    body.build(SaveManager.gender, " ")
    body.tag.visible = false
    body.plain()
    _add_dust()
    body.material.set_shader_parameter("studio", 0.7)  # isian cahaya agar tidak siluet
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)
    pov_button = preload("res://scripts/ui.gd").button("POV")
    pov_button.custom_minimum_size = Vector2(100, 56)
    layer.add_child(pov_button)
    pov_button.position = Vector2(get_viewport().get_visible_rect().size.x - 420, 24)
    step_sound = Audio.player(self, "step", -10.0)

# Debu melayang di sekitar pemain supaya udara terasa hidup.
func _add_dust() -> void:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    mat.albedo_color = Color(0.85, 0.78, 0.62, 0.22)
    var quad := QuadMesh.new()
    quad.size = Vector2(0.014, 0.014)
    quad.material = mat
    var dust := CPUParticles3D.new()
    dust.mesh = quad
    dust.amount = 60
    dust.lifetime = 7.0
    dust.preprocess = 7.0
    dust.local_coords = false
    dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    dust.emission_box_extents = Vector3(3.5, 1.4, 3.5)
    dust.direction = Vector3(1, 0, 0)
    dust.spread = 180.0
    dust.gravity = Vector3(0, -0.01, 0)
    dust.initial_velocity_min = 0.02
    dust.initial_velocity_max = 0.08
    add_child(dust)
    dust.position.y = 1.4

func toggle_view() -> void:
    third_person = not third_person

func _input(event: InputEvent) -> void:
    if pov_button.visible and event is InputEventScreenTouch and event.pressed and pov_button.get_global_rect().has_point(event.position):
        toggle_view()
        get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
        toggle_view()

func _update_view() -> void:
    pov_button.visible = not locked
    body.visible = third_person
    SaveManager.third_person = third_person
    var flags := (1 if flash_on else 0) | (2 if crouching else 0) | (4 if downed else 0)
    body.update_state(global_position, yaw, pitch, flags)
    body.tag.visible = false
    view_cam.far = camera.far
    var eye := camera.global_position
    var goal := eye
    if third_person:
        goal = camera.global_transform * Vector3(0.45, 0.2, 2.1)
        var ray := PhysicsRayQueryParameters3D.create(eye, goal, 0xFFFFFFFF, [get_rid()])
        var hit := get_world_3d().direct_space_state.intersect_ray(ray)
        if hit:
            goal = eye.lerp(hit.position, 0.85)
    view_cam.global_position = goal
    var breath := Time.get_ticks_msec() * 0.0016
    view_cam.rotation = Vector3(sin(breath) * 0.004, cos(breath * 0.5) * 0.003, 0.0)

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

func toggle_crouch() -> void:
    crouching = not crouching

func toggle_flashlight() -> void:
    if battery > 0.0:
        flash_on = not flash_on

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        look(event.relative * 0.65)
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
        toggle_crouch()
    if event.is_action_pressed("flashlight"):
        toggle_flashlight()

func _process(_delta: float) -> void:
    _update_view()
    var t := camera.global_transform
    RenderingServer.global_shader_parameter_set("flash_pos", t.origin)
    RenderingServer.global_shader_parameter_set("flash_dir", -t.basis.z)
    RenderingServer.global_shader_parameter_set("flash_on", (randf_range(0.15, 1.0) if flicker and randf() < 0.25 else 1.0) if flash_on else 0.0)

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    if mobile_move.length() > 0.08:
        input_dir = mobile_move
    if locked:
        input_dir = Vector2.ZERO
    var direction := transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
    var sprinting := (mobile_running or Input.is_action_pressed("sprint")) and not tired and not crouching and not downed and input_dir.length() > 0.1
    if sprinting:
        stamina = maxf(stamina - delta * 0.2, 0.0)
        tired = stamina <= 0.0
    else:
        stamina = minf(stamina + delta * 0.12, 1.0)
        if stamina > 0.3:
            tired = false
    var speed := sprint_speed if sprinting else walk_speed
    if crouching:
        speed = walk_speed * 0.5
    if downed:
        speed = 0.7
    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()

    # Baterai turun saat nyala, terisi pelan saat mati.
    if flash_on:
        battery = maxf(battery - delta / 150.0, 0.0)
        if battery <= 0.0:
            flash_on = false
    else:
        battery = minf(battery + delta / 60.0, 1.0)

    var eye := 0.95 if crouching else 1.55
    if downed:
        eye = 0.5
    if input_dir.length() > 0.1 and is_on_floor():
        step += delta * speed
        walk_cycle += delta * speed
        eye += sin(step * 2.6) * 0.045
        if step > 2.2:
            step = 0.0
            step_sound.pitch_scale = randf_range(0.85, 1.15)
            step_sound.play()
    camera.position.y = lerpf(camera.position.y, eye, minf(delta * 10.0, 1.0))
