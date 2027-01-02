extends Control

# Ruang pilih karakter: panggung 3D, geser untuk memutar, kartu di bawah.
const UI := preload("res://scripts/ui.gd")
const Avatar := preload("res://scripts/avatar.gd")
var stage: Node3D
var preview: Node3D
var cards: Array[Button] = []
var title: Label
var choice := 0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    choice = SaveManager.gender
    var back := TextureRect.new()
    back.texture = load("res://assets/menu_background.png")
    back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    back.modulate = Color(0.3, 0.27, 0.27)
    add_child(back)
    back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var frame := SubViewportContainer.new()
    frame.stretch = true
    add_child(frame)
    frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    frame.gui_input.connect(_drag)
    var view := SubViewport.new()
    view.own_world_3d = true
    view.transparent_bg = true
    view.msaa_3d = Viewport.MSAA_2X
    frame.add_child(view)
    stage = Node3D.new()
    view.add_child(stage)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 1.0, -3.7)
    camera.rotation.y = PI
    camera.fov = 38.0
    stage.add_child(camera)
    camera.current = true
    RenderingServer.global_shader_parameter_set("flash_pos", camera.position + Vector3(0.6, 0.6, 0))
    RenderingServer.global_shader_parameter_set("flash_dir", Vector3(0, -0.2, 1))
    RenderingServer.global_shader_parameter_set("flash_on", 1.0)
    _disc(0.85, -0.06, Color(0.09, 0.075, 0.07))
    _disc(0.92, -0.075, Color(0.62, 0.48, 0.24))
    _disc(1.5, -0.12, Color(0.035, 0.03, 0.03))
    title = UI.label("", 38, Color(0.92, 0.78, 0.48))
    add_child(title)
    title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    title.offset_top = 24.0
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 14)
    add_child(row)
    row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    row.offset_top = -92.0
    row.offset_bottom = -24.0
    for i in Avatar.NAMES.size():
        var card := UI.button(Avatar.NAMES[i])
        card.custom_minimum_size = Vector2(190, 64)
        card.pressed.connect(_show.bind(i))
        row.add_child(card)
        cards.append(card)
    var done := UI.button("PAKAI KARAKTER", true)
    done.custom_minimum_size = Vector2(260, 64)
    done.pressed.connect(_confirm)
    row.add_child(done)
    _show(choice)

func _disc(radius: float, y: float, color: Color) -> void:
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = 0.08
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mesh.material = mat
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position.y = y
    stage.add_child(node)

func _show(index: int) -> void:
    choice = clampi(index, 0, Avatar.NAMES.size() - 1)
    if is_instance_valid(preview):
        preview.queue_free()
    preview = Avatar.new()
    stage.add_child(preview)
    preview.build(choice, "")
    preview.material.set_shader_parameter("studio", 1.0)
    if preview.anim != null and preview.anim.has_animation("gerak/idle"):
        preview.anim.play("gerak/idle")
    title.text = Avatar.NAMES[choice]
    for i in cards.size():
        cards[i].modulate = Color.WHITE if i == choice else Color(0.6, 0.6, 0.6)

func _drag(event: InputEvent) -> void:
    if event is InputEventMouseMotion and event.button_mask != 0:
        preview.rotation.y += event.relative.x * 0.01

func _process(delta: float) -> void:
    if is_instance_valid(preview):
        preview.rotation.y += delta * 0.25

func _confirm() -> void:
    SaveManager.gender = choice
    SaveManager.save_settings()
    queue_free()
