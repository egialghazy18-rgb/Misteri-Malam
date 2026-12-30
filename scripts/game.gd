extends Node3D

var mission_done := false
var collected := false
var status_label: Label
var mission_label: Label
var hint_label: Label
var player: CharacterBody3D
var ghost: CharacterBody3D

func _ready() -> void:
    _build_world()
    _build_ui()
    player = $Player
    ghost = $Ghost
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_world() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(48, 48)
    ground.mesh = plane
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.055, 0.07, 0.065)
    mat.roughness = 1.0
    ground.material_override = mat
    add_child(ground)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -25, 0)
    sun.light_energy = 0.12
    sun.shadow_enabled = true
    add_child(sun)

    var moon := OmniLight3D.new()
    moon.position = Vector3(0, 7, 0)
    moon.light_color = Color(0.35, 0.42, 0.62)
    moon.light_energy = 0.55
    moon.omni_range = 24
    add_child(moon)

    # Ruined village huts, trees and a ritual shrine are generated from primitives
    _make_hut(Vector3(-7, 0, -5))
    _make_hut(Vector3(8, 0, -10))
    _make_tree(Vector3(-11, 0, 5))
    _make_tree(Vector3(11, 0, 4))
    _make_tree(Vector3(5, 0, 9))
    _make_shrine(Vector3(0, 0, -15))

    var fog := FogVolume.new()
    fog.size = Vector3(40, 5, 40)
    fog.position.y = 1.5
    var fog_mat := FogMaterial.new()
    fog_mat.density = 0.035
    fog.material = fog_mat
    add_child(fog)

func _make_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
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
    _make_box(hut, Vector3(5, 2.5, 4), Vector3(0, 1.25, 0), Color(0.12, 0.095, 0.07))
    _make_box(hut, Vector3(5.8, 0.35, 4.8), Vector3(0, 2.65, 0), Color(0.045, 0.04, 0.035))
    _make_box(hut, Vector3(1.1, 1.8, 0.12), Vector3(0, 0.9, -2.06), Color(0.018, 0.02, 0.018))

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
    bark.albedo_color = Color(0.055, 0.04, 0.03)
    trunk.material_override = bark
    tree.add_child(trunk)
    var crown := MeshInstance3D.new()
    var cone := SphereMesh.new()
    cone.radius = 1.7
    cone.height = 3.5
    crown.mesh = cone
    crown.position.y = 3.8
    var leaves := StandardMaterial3D.new()
    leaves.albedo_color = Color(0.018, 0.035, 0.025)
    crown.material_override = leaves
    tree.add_child(crown)

func _make_shrine(pos: Vector3) -> void:
    var shrine := Node3D.new()
    shrine.position = pos
    add_child(shrine)
    _make_box(shrine, Vector3(2.8, 0.35, 2.2), Vector3(0, 0.18, 0), Color(0.18, 0.12, 0.07))
    _make_box(shrine, Vector3(0.25, 1.8, 0.25), Vector3(-1.1, 1, -0.7), Color(0.12, 0.075, 0.045))
    _make_box(shrine, Vector3(0.25, 1.8, 0.25), Vector3(1.1, 1, -0.7), Color(0.12, 0.075, 0.045))
    var candle := OmniLight3D.new()
    candle.position = Vector3(0, 1.1, 0)
    candle.light_color = Color(1.0, 0.28, 0.08)
    candle.light_energy = 0.8
    candle.omni_range = 5
    shrine.add_child(candle)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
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
    hint_label.text = "WASD bergerak • Shift lari • F senter • E interaksi • Esc lepas mouse"
    hint_label.position = Vector2(18, 112)
    layer.add_child(hint_label)
    var crosshair := Label.new()
    crosshair.text = "+"
    crosshair.position = Vector2(632, 342)
    crosshair.add_theme_font_size_override("font_size", 24)
    layer.add_child(crosshair)

func _process(_delta: float) -> void:
    if mission_done:
        return
    if player and player.global_position.distance_to(Vector3(0, 0, -15)) < 3.2:
        status_label.text = "Tekan E untuk mengambil sesajen."
        if Input.is_action_just_pressed("interact"):
            mission_done = true
            mission_label.text = "MISI SELESAI"
            status_label.text = "Kamu mengambil sesajen... Ada sesuatu yang terbangun."
            if ghost:
                ghost.wake_up()

func player_caught() -> void:
    mission_label.text = "KAMU TERTANGKAP"
    status_label.text = "Hantu menemukanmu. Tekan Esc lalu restart game."
    get_tree().paused = true
