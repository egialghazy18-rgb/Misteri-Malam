extends Control

# Ruang pilih karakter: panggung 3D, geser untuk memutar, kartu di bawah.
const UI := preload("res://scripts/ui.gd")
const Avatar := preload("res://scripts/avatar.gd")
var stage: Node3D
var preview: Node3D
var cards: Array[Button] = []
var title: Label
var choice := 0
var cache := {}
var view: SubViewport
var about: Label
var flash: ColorRect
const ABOUT := ["Anak kota yang nekat.\nDatang mencari kebenaran.", "Pemberani dan teliti.\nTak mudah ditakuti.", "Bekas petugas lapangan.\nSiap untuk yang terburuk."]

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
    view = SubViewport.new()
    view.own_world_3d = true
    view.transparent_bg = true
    frame.add_child(view)
    stage = Node3D.new()
    view.add_child(stage)
    var camera := Camera3D.new()
    camera.position = Vector3(0.45, 1.0, -3.7)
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
    # Potret besar di kiri, deretan karakter di bawah.
    var panel := UI.panel()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
    panel.offset_left = 32.0
    panel.offset_top = 28.0
    panel.offset_bottom = -132.0
    panel.offset_right = 412.0
    var column := VBoxContainer.new()
    panel.add_child(column)
    var portrait := SubViewportContainer.new()
    portrait.stretch = true
    portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
    portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(portrait)
    var close := SubViewport.new()
    close.world_3d = view.find_world_3d()
    portrait.add_child(close)
    var face := Camera3D.new()
    face.position = Vector3(0.0, 1.48, -1.25)
    face.rotation.y = PI
    face.fov = 36.0
    close.add_child(face)
    face.current = true
    title = UI.label("", 54, Color(0.95, 0.8, 0.48))
    column.add_child(title)
    about = UI.label("", 18, UI.MUTED)
    column.add_child(about)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_theme_constant_override("separation", 12)
    add_child(row)
    row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    row.offset_top = -108.0
    row.offset_bottom = -20.0
    for i in Avatar.NAMES.size():
        var card := UI.button(Avatar.NAMES[i])
        card.custom_minimum_size = Vector2(150, 88)
        card.pressed.connect(_show.bind(i))
        row.add_child(card)
        cards.append(card)
    var done := UI.button("PAKAI ▶", true)
    done.custom_minimum_size = Vector2(240, 88)
    done.pressed.connect(_confirm)
    row.add_child(done)
    flash = ColorRect.new()
    flash.color = Color(1.0, 0.75, 0.4, 0.0)
    flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(flash)
    flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
        preview.visible = false
    if not cache.has(choice):
        var made := Avatar.new()
        stage.add_child(made)
        made.build(choice, "")
        made.material.set_shader_parameter("studio", 1.0)
        made.torch.visible = false
        if made.anim != null and made.anim.has_animation("gerak/idle"):
            made.anim.play("gerak/idle")
        cache[choice] = made
    preview = cache[choice]
    preview.visible = true
    preview.rotation.y = 0.0
    about.text = ABOUT[choice]
    flash.color.a = 0.25
    flash.create_tween().tween_property(flash, "color:a", 0.0, 0.3)
    title.text = Avatar.NAMES[choice]
    for i in cards.size():
        cards[i].modulate = Color(1.35, 1.15, 0.75) if i == choice else Color(0.55, 0.55, 0.55)

func _drag(event: InputEvent) -> void:
    if event is InputEventMouseMotion and event.button_mask != 0:
        preview.rotation.y += event.relative.x * 0.01

func _process(delta: float) -> void:
    if is_instance_valid(preview):
        preview.rotation.y = lerp_angle(preview.rotation.y, sin(Time.get_ticks_msec() * 0.0006) * 0.35, delta)

func _confirm() -> void:
    SaveManager.gender = choice
    SaveManager.save_settings()
    queue_free()
