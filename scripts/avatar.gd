extends CharacterBody3D
# Tubuh pemain lain (tanpa tabrakan). Punya camera/flash_on/crouching
# supaya hantu bisa memburunya seperti pemain biasa.

const Model := preload("res://scripts/ghost_model.gd")
const FILES := ["cowok", "cewek"]

var camera: Node3D
var flash_on := true
var crouching := false
var downed := false
var pace := 0.0
var phase := 0.0
var target := Vector3.ZERO
var target_yaw := 0.0
var rig: Node3D
var nodes := {}
var tag: Label3D
var torch: MeshInstance3D
var material: ShaderMaterial
var nick := ""

func build(gender: int, player_name: String) -> void:
    nick = player_name
    camera = Node3D.new()
    camera.position.y = 1.55
    add_child(camera)
    rig = Node3D.new()
    add_child(rig)
    material = ShaderMaterial.new()
    material.shader = load("res://shaders/character.gdshader")
    for part in Model._load(FILES[gender]):
        var node := Node3D.new()
        node.position = part[2]
        var parent: Node3D = nodes[part[1]] if part[1] != "" else rig
        parent.add_child(node)
        var item := MeshInstance3D.new()
        item.mesh = part[3]
        item.material_override = material
        node.add_child(item)
        nodes[part[0]] = node
    torch = MeshInstance3D.new()
    var bulb := SphereMesh.new()
    bulb.radius = 0.035
    bulb.height = 0.07
    torch.mesh = bulb
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = Color(1.0, 0.93, 0.7)
    torch.material_override = glow
    torch.position = Vector3(0, -0.32, -0.04)
    nodes["elbow_r"].add_child(torch)
    tag = Label3D.new()
    tag.text = player_name
    tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    tag.font_size = 40
    tag.pixel_size = 0.004
    tag.outline_size = 10
    tag.position.y = 2.1
    add_child(tag)

# Di dalam game: warna asli model tanpa shader senter (di HP hasilnya hitam polos).
func plain() -> void:
    var flat := StandardMaterial3D.new()
    flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flat.cull_mode = BaseMaterial3D.CULL_DISABLED
    flat.vertex_color_use_as_albedo = true
    flat.vertex_color_is_srgb = true
    flat.albedo_color = Color(0.85, 0.82, 0.78)
    for item in find_children("*", "MeshInstance3D", true, false):
        if item.material_override == material:
            item.material_override = flat

func update_state(pos: Vector3, yaw: float, pitch: float, flags: int) -> void:
    if pos.distance_to(target) > 6.0:
        position = pos
    target = pos
    target_yaw = yaw
    camera.rotation.x = pitch
    flash_on = flags & 1 != 0
    crouching = flags & 2 != 0
    downed = flags & 4 != 0

func _process(delta: float) -> void:
    if rig == null or nick == "":
        return
    var before := position
    position = position.lerp(target, minf(delta * 12.0, 1.0))
    rotation.y = lerp_angle(rotation.y, target_yaw, minf(delta * 12.0, 1.0))
    var travelled := Vector2(position.x - before.x, position.z - before.z).length()
    pace = lerpf(pace, travelled / maxf(delta, 0.001), minf(delta * 8.0, 1.0))
    phase = fmod(phase + travelled * 3.6, TAU)
    var gait := clampf(pace / 3.0, 0.0, 1.0)
    var bend := 0.9 if crouching and not downed else 0.0
    for side in [-1.0, 1.0]:
        var key := "l" if side < 0 else "r"
        var p := phase + (0.0 if side < 0 else PI)
        nodes["hip_" + key].rotation.x = sin(p) * 0.55 * gait + bend
        nodes["knee_" + key].rotation.x = -maxf(cos(p), 0.0) * 0.8 * gait - bend * 1.7
        nodes["arm_" + key].rotation.x = -sin(p) * 0.4 * gait
    # Tangan kanan mengangkat senter.
    nodes["arm_r"].rotation.x = 0.35 if flash_on else -sin(phase + PI) * 0.4 * gait
    nodes["elbow_r"].rotation.x = 1.15 if flash_on else 0.15
    torch.visible = flash_on
    rig.position.y = (-0.32 if bend > 0.0 else 0.0) + absf(sin(phase)) * 0.03 * gait
    rig.rotation.x = 0.0
    if downed:
        rig.rotation.x = PI / 2
        rig.position.y = 0.2
    tag.text = nick + ("  BUTUH BANTUAN" if downed else "")
    tag.modulate = Color(1.0, 0.35, 0.3) if downed else Color(0.9, 0.9, 0.88)
