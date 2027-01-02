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
    # Sorot lampu hangat di belakang karakter.
    var ramp := Gradient.new()
    ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
    ramp.colors = PackedColorArray([Color(0.95, 0.68, 0.35, 0.34), Color(0.5, 0.12, 0.08, 0.12), Color(0, 0, 0, 0.75)])
    var radial := GradientTexture2D.new()
    radial.gradient = ramp
    radial.fill = GradientTexture2D.FILL_RADIAL
    radial.fill_from = Vector2(0.5, 0.48)
    radial.fill_to = Vector2(0.5, 1.15)
    radial.width = 512
    radial.height = 512
    var light := TextureRect.new()
    light.texture = radial
    light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    add_child(light)
    light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
    var panel := UI.panel()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
    panel.offset_left = 36.0
    panel.offset_top = 36.0
    panel.offset_bottom = -36.0
    panel.offset_right = 336.0
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    panel.add_child(column)
    column.add_child(UI.label("PILIH KARAKTER", 20, UI.MUTED))
    title = UI.label("", 46, Color(0.92, 0.78, 0.48))
    column.add_child(title)
    for i in Avatar.NAMES.size():
        var card := UI.button(Avatar.NAMES[i])
        card.custom_minimum_size = Vector2(240, 64)
        card.pressed.connect(_show.bind(i))
        column.add_child(card)
        cards.append(card)
    var done := UI.button("PAKAI KARAKTER", true)
    done.custom_minimum_size = Vector2(300, 68)
    done.pressed.connect(_confirm)
    add_child(done)
    done.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    done.offset_left = -336.0
    done.offset_right = -36.0
    done.offset_top = -104.0
    done.offset_bottom = -36.0
    var hint := UI.label("Geser untuk memutar", 18, UI.MUTED)
    add_child(hint)
    hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    hint.offset_top = -40.0
    hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    preload("res://scripts/ui.gd").fade_in(self, 0.5)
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
    preview.torch.visible = false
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
