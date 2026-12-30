extends Node3D

var mission_done := false
var collected := false
var status_label: Label
var mission_label: Label
var hint_label: Label
var player: CharacterBody3D
var ghost: CharacterBody3D
var save_timer := 0.0

func _ready() -> void:
    _build_environment()
    _build_world()
    _build_ui()
    player = $Player
    ghost = $Ghost

    if SaveManager.has_save():
        player.global_position = SaveManager.load_position()
    if OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    else:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()

    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.012, 0.018, 0.035)

    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.30, 0.36, 0.52)
    env.ambient_light_energy = 0.65

    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.1

    env.fog_enabled = true
    env.fog_light_color = Color(0.12, 0.16, 0.23)
    env.fog_density = 0.018
    env.fog_sky_affect = 0.35

    world.environment = env
    add_child(world)

    var moon := DirectionalLight3D.new()
    moon.name = "MoonLight"
    moon.rotation_degrees = Vector3(-38, -28, 0)
    moon.light_color = Color(0.48, 0.57, 0.82)
    moon.light_energy = 0.75
    moon.shadow_enabled = true
    add_child(moon)

func _build_world() -> void:
    # Ground
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(64, 64)
    ground.mesh = plane

    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.10, 0.105, 0.095)
    ground_mat.roughness = 1.0
    ground.material_override = ground_mat
    add_child(ground)

    # Physical floor collider
    var floor_body := StaticBody3D.new()
    floor_body.name = "GroundCollider"

    var floor_collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = Vector3(64.0, 0.2, 64.0)
    floor_collision.shape = floor_shape
    floor_collision.position.y = -0.1

    floor_body.add_child(floor_collision)
    add_child(floor_body)

    # Village path
    _make_box(self, Vector3(4.2, 0.08, 31), Vector3(0, 0.04, -7),
        Color(0.19, 0.17, 0.14))

    # Small path stones
    for i in range(10):
        _make_box(self, Vector3(0.75, 0.07, 1.1),
            Vector3(-0.9 if i % 2 == 0 else 0.9, 0.09, 3.0 - i * 2.0),
            Color(0.24, 0.23, 0.21))

    # Houses
    _make_hut(Vector3(-7, 0, -5))
    _make_hut(Vector3(8, 0, -10))
    _make_hut(Vector3(-9, 0, -20))

    # Trees
    _make_tree(Vector3(-12, 0, 5))
    _make_tree(Vector3(12, 0, 4))
    _make_tree(Vector3(6, 0, 9))
    _make_tree(Vector3(-13, 0, -12))
    _make_tree(Vector3(13, 0, -18))
    _make_tree(Vector3(-5, 0, -26))
    _make_tree(Vector3(10, 0, -28))

    # Shrine
    _make_shrine(Vector3(0, 0, -15))

func _make_box(parent: Node3D, box_size: Vector3,
        pos: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = box_size
    item.mesh = mesh
    item.position = pos

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.95
    item.material_override = material

    parent.add_child(item)
    return item

func _make_hut(pos: Vector3) -> void:
    var hut := Node3D.new()
    hut.position = pos
    add_child(hut)

    _make_box(hut, Vector3(5, 2.5, 4),
        Vector3(0, 1.25, 0), Color(0.19, 0.12, 0.075))

    _make_box(hut, Vector3(5.8, 0.4, 4.8),
        Vector3(0, 2.65, 0), Color(0.065, 0.045, 0.03))

    _make_box(hut, Vector3(1.1, 1.8, 0.12),
        Vector3(0, 0.9, -2.06), Color(0.035, 0.025, 0.018))

    # Warm window
    var window := _make_box(hut, Vector3(0.85, 0.85, 0.08),
        Vector3(-1.45, 1.45, -2.08), Color(0.85, 0.43, 0.13))

    var window_mat := StandardMaterial3D.new()
    window_mat.albedo_color = Color(0.95, 0.45, 0.12)
    window_mat.emission_enabled = true
    window_mat.emission = Color(0.9, 0.28, 0.06)
    window_mat.emission_energy_multiplier = 1.2
    window.material_override = window_mat

    var warm_light := OmniLight3D.new()
    warm_light.position = Vector3(-1.45, 1.4, -2.5)
    warm_light.light_color = Color(1.0, 0.48, 0.19)
    warm_light.light_energy = 0.7
    warm_light.omni_range = 5.0
    hut.add_child(warm_light)

func _make_tree(pos: Vector3) -> void:
    var tree := Node3D.new()
    tree.position = pos
    add_child(tree)

    var trunk := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.22
    cylinder.bottom_radius = 0.38
    cylinder.height = 3.4
    trunk.mesh = cylinder
    trunk.position.y = 1.7

    var bark := StandardMaterial3D.new()
    bark.albedo_color = Color(0.11, 0.065, 0.04)
    trunk.material_override = bark
    tree.add_child(trunk)

    var crown := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 1.7
    sphere.height = 3.5
    crown.mesh = sphere
    crown.position.y = 3.8

    var leaves := StandardMaterial3D.new()
    leaves.albedo_color = Color(0.035, 0.075, 0.05)
    crown.material_override = leaves
    tree.add_child(crown)

func _make_shrine(pos: Vector3) -> void:
    var shrine := Node3D.new()
    shrine.position = pos
    add_child(shrine)

    _make_box(shrine, Vector3(3.2, 0.4, 2.5),
        Vector3(0, 0.2, 0), Color(0.27, 0.17, 0.09))

    _make_box(shrine, Vector3(0.25, 1.8, 0.25),
        Vector3(-1.1, 1.0, -0.7), Color(0.17, 0.095, 0.05))

    _make_box(shrine, Vector3(0.25, 1.8, 0.25),
        Vector3(1.1, 1.0, -0.7), Color(0.17, 0.095, 0.05))

    # Altar candle
    var candle := OmniLight3D.new()
    candle.position = Vector3(0, 1.1, 0)
    candle.light_color = Color(1.0, 0.32, 0.10)
    candle.light_energy = 1.5
    candle.omni_range = 7
    shrine.add_child(candle)

    var flame := _make_box(shrine, Vector3(0.12, 0.28, 0.12),
        Vector3(0, 0.65, 0), Color(1.0, 0.48, 0.08))

    var flame_mat := StandardMaterial3D.new()
    flame_mat.albedo_color = Color(1.0, 0.48, 0.08)
    flame_mat.emission_enabled = true
    flame_mat.emission = Color(1.0, 0.24, 0.035)
    flame_mat.emission_energy_multiplier = 2.0
    flame.material_override = flame_mat

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.name = "DesktopUI"
    add_child(layer)

    # Mobile HUD already contains its own mission panel.
    if OS.has_feature("mobile"):
        layer.visible = false
        return

    var panel := PanelContainer.new()
    panel.position = Vector2(18, 16)
    panel.custom_minimum_size = Vector2(360, 88)
    layer.add_child(panel)

    var box := VBoxContainer.new()
    panel.add_child(box)

    mission_label = Label.new()
    mission_label.text = "MISI 1: Temukan sesajen di altar"
    mission_label.add_theme_font_size_override("font_size", 18)
    box.add_child(mission_label)

    status_label = Label.new()
    status_label.text = "Cari altar di ujung desa. Tekan E untuk mengambil benda."
    box.add_child(status_label)

    hint_label = Label.new()
    hint_label.text = "WASD bergerak | Shift lari | F senter | E interaksi"
    hint_label.position = Vector2(18, 112)
    layer.add_child(hint_label)

    var crosshair := Label.new()
    crosshair.text = "+"
    crosshair.position = Vector2(632, 342)
    crosshair.add_theme_font_size_override("font_size", 24)
    layer.add_child(crosshair)

func _process(delta: float) -> void:
    save_timer += delta
    if save_timer >= 3.0 and is_instance_valid(player):
        SaveManager.save_position(player.global_position)
        save_timer = 0.0

    if mission_done:
        return

    if player and player.global_position.distance_to(Vector3(0, 0, -15)) < 3.2:
        if status_label:
            status_label.text = "Tekan E untuk mengambil sesajen."

        if Input.is_action_just_pressed("interact"):
            mission_done = true
            mission_label.text = "MISI SELESAI"

            if status_label:
                status_label.text = "Kamu mengambil sesajen... Ada sesuatu yang terbangun."

            if ghost:
                ghost.wake_up()

func player_caught() -> void:
    if mission_label:
        mission_label.text = "KAMU TERTANGKAP"

    if status_label:
        status_label.text = "Hantu menemukanmu. Tekan Esc lalu restart game."

    get_tree().paused = true
