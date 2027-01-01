extends RefCounted
# Semua benda diam digabung per petak dan per bahan supaya ringan.
# Cahaya bulan dan lentera dihitung sekali (vertex color), senter di shader.

const Textures := preload("res://scripts/textures.gd")
const Story := preload("res://scripts/story.gd")
const CHUNK := 22.0
const MOON_DIR := Vector3(-0.35, 0.75, -0.55)

# nama: [tekstur, warna, skala, glow]
const SOLIDS := {
    "dirt": ["dirt", Color(1, 1, 1), 0.3, 0.0],
    "grass": ["grass", Color(1, 1, 1), 0.25, 0.0],
    "wood": ["wood", Color(1, 1, 1), 0.5, 0.0],
    "darkwood": ["wood", Color(0.42, 0.37, 0.34), 0.6, 0.0],
    "stone": ["stone", Color(1, 1, 1), 0.6, 0.0],
    "roof": ["roof", Color(1, 1, 1), 0.45, 0.0],
    "bark": ["bark", Color(1, 1, 1), 0.7, 0.0],
    "cloth": ["cloth", Color(0.85, 0.85, 0.8), 0.9, 0.0],
    "clay": ["dirt", Color(1.0, 0.6, 0.45), 1.2, 0.0],
    "tile": ["tile", Color(0.8, 0.85, 0.82), 0.5, 0.0],
    "plaster": ["plaster", Color(0.82, 0.86, 0.8), 0.35, 0.0],
    "ceiling": ["plaster", Color(0.4, 0.42, 0.4), 0.35, 0.0],
    "metal": ["stone", Color(0.7, 0.78, 0.85), 1.4, 0.0],
    "green": ["cloth", Color(0.3, 0.55, 0.48), 1.0, 0.0],
    "red": ["cloth", Color(0.55, 0.05, 0.06), 1.0, 0.0],
    "neon": ["cloth", Color(0.7, 1.0, 0.88), 1.0, 0.75],
    "weave": ["weave", Color(0.95, 0.9, 0.85), 0.8, 0.0],
    "warm": ["cloth", Color(1.0, 0.55, 0.15), 1.0, 1.0],
    "black": ["bark", Color(0.12, 0.12, 0.14), 1.0, 0.0],
}

var root: Node3D
var rng := RandomNumberGenerator.new()
var parts := {}
var lamps: Array = []
var primitives := {}
var doors: Array = []
var blocks: Array = []
var nav := AStarGrid2D.new()
var indoor := Rect2()
const CELL := 0.5
const EDGE := 34.0
var ambient := Color(0.11, 0.15, 0.27)
var moonlight := Color(0.2, 0.27, 0.42)

func build(parent: Node3D, map_id: int) -> Dictionary:
    root = parent
    rng.seed = 1941 + map_id
    var info: Dictionary
    match map_id:
        1:
            info = _forest()
        2:
            info = _cemetery()
        3:
            info = _hospital()
        _:
            info = _village()
    _dress(map_id, info)
    _finalize()
    _build_nav()
    return info

# ---------- geometri ----------
func xf(pos: Vector3, yaw: float = 0.0, rot: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> Transform3D:
    var turn := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y + yaw), deg_to_rad(rot.z)))
    return Transform3D(turn * Basis.from_scale(size), pos)

func _add(material: String, arrays: Array, transform: Transform3D) -> void:
    var key := "%s|%d|%d" % [material, floori(transform.origin.x / CHUNK), floori(transform.origin.z / CHUNK)]
    if not parts.has(key):
        parts[key] = []
    parts[key].append([arrays, transform])

func box(material: String, size: Vector3, at: Transform3D) -> void:
    var key := "b%s" % size
    if not primitives.has(key):
        var m := BoxMesh.new()
        m.size = size
        m.subdivide_width = int(size.x / 1.2)
        m.subdivide_height = int(size.y / 1.2)
        m.subdivide_depth = int(size.z / 1.2)
        primitives[key] = m.get_mesh_arrays()
    _add(material, primitives[key], at)

func cyl(material: String, top: float, bottom: float, height: float, at: Transform3D) -> void:
    var key := "c%s_%s_%s" % [top, bottom, height]
    if not primitives.has(key):
        var m := CylinderMesh.new()
        m.top_radius = top
        m.bottom_radius = bottom
        m.height = height
        m.radial_segments = 8
        m.rings = int(height / 1.5)
        primitives[key] = m.get_mesh_arrays()
    _add(material, primitives[key], at)

func ball(material: String, size: Vector3, pos: Vector3) -> void:
    if not primitives.has("ball"):
        var m := SphereMesh.new()
        m.radius = 0.5
        m.height = 1.0
        m.radial_segments = 9
        m.rings = 5
        primitives["ball"] = m.get_mesh_arrays()
    _add(material, primitives["ball"], xf(pos, rng.randf() * 360.0, Vector3.ZERO, size))

func gable(material: String, size: Vector3, at: Transform3D) -> void:
    var key := "p%s" % size
    if not primitives.has(key):
        var m := PrismMesh.new()
        m.size = size
        m.subdivide_depth = int(size.z / 1.2)
        primitives[key] = m.get_mesh_arrays()
    _add(material, primitives[key], at)

# Kartu silang bertekstur untuk daun, rumput, pisang, bambu.
func card(texture: String, pos: Vector3, width: float, height: float, sway: bool = true, planes: int = 2) -> void:
    var verts := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var uv2 := PackedVector2Array()
    var indices := PackedInt32Array()
    var yaw := rng.randf() * PI
    for p in planes:
        var side := Vector3(cos(yaw + PI * p / planes), 0, sin(yaw + PI * p / planes)) * width * 0.5
        var base := verts.size()
        for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
            verts.append(side * (corner.x * 2.0 - 1.0) + Vector3(0, (1.0 - corner.y) * height, 0))
            normals.append(Vector3.UP)
            uvs.append(corner)
            uv2.append(Vector2(1.0 - corner.y if sway else 0.0, 0))
        for i in [0, 1, 2, 0, 2, 3]:
            indices.append(base + i)
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_TEX_UV2] = uv2
    arrays[Mesh.ARRAY_INDEX] = indices
    _add("card_" + texture, arrays, Transform3D(Basis(), pos))

func _material(key: String) -> ShaderMaterial:
    var m := ShaderMaterial.new()
    if key.begins_with("card_"):
        m.shader = load("res://shaders/card.gdshader")
        m.set_shader_parameter("tex", Textures.get_texture("res://assets/tex/%s.png" % key.substr(5)))
    else:
        var spec: Array = SOLIDS[key]
        m.shader = load("res://shaders/world.gdshader")
        m.set_shader_parameter("tex", Textures.get_texture("res://assets/tex/%s.png" % spec[0]))
        m.set_shader_parameter("tint", spec[1])
        m.set_shader_parameter("scale", spec[2])
        m.set_shader_parameter("glow", spec[3])
        m.set_shader_parameter("bump", 0.0 if SaveManager.quality == 0 else 1.0)
    return m

func _bake(p: Vector3, n: Vector3, near: Array) -> Color:
    var c := ambient + moonlight * maxf(n.dot(MOON_DIR.normalized()), 0.0)
    for source_light in near:
        var d: Vector3 = source_light[0] - p
        var dist := d.length()
        if dist < source_light[2]:
            var att := 1.0 - dist / float(source_light[2])
            var facing := maxf(n.dot(d / maxf(dist, 0.01)), 0.0) * 0.6 + 0.4
            c += source_light[1] * (att * att * facing)
    return Color(c.r * 0.5, c.g * 0.5, c.b * 0.5, 1.0)

func _finalize() -> void:
    var materials := {}
    for key in parts:
        var info: PackedStringArray = key.split("|")
        var center := Vector3((int(info[1]) + 0.5) * CHUNK, 0, (int(info[2]) + 0.5) * CHUNK)
        var near: Array = []
        for entry in lamps:
            if Vector2(entry[0].x - center.x, entry[0].z - center.z).length() < entry[2] + CHUNK:
                near.append(entry)
        var verts := PackedVector3Array()
        var normals := PackedVector3Array()
        var colors := PackedColorArray()
        var uvs := PackedVector2Array()
        var uv2 := PackedVector2Array()
        var indices := PackedInt32Array()
        var is_card: bool = info[0].begins_with("card_")
        for part in parts[key]:
            var source: Array = part[0]
            var t: Transform3D = part[1]
            var normal_basis := t.basis.inverse().transposed()
            var base := verts.size()
            var source_verts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
            var source_normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
            for i in source_verts.size():
                var p := t * source_verts[i]
                var n := (normal_basis * source_normals[i]).normalized()
                verts.append(p)
                normals.append(n)
                colors.append(_bake(p, n, near))
            uvs.append_array(source[Mesh.ARRAY_TEX_UV])
            if is_card:
                uv2.append_array(source[Mesh.ARRAY_TEX_UV2])
            for i in source[Mesh.ARRAY_INDEX]:
                indices.append(base + i)
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = verts
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_COLOR] = colors
        arrays[Mesh.ARRAY_TEX_UV] = uvs
        if is_card:
            arrays[Mesh.ARRAY_TEX_UV2] = uv2
        arrays[Mesh.ARRAY_INDEX] = indices
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        if not materials.has(info[0]):
            materials[info[0]] = _material(info[0])
        var instance := MeshInstance3D.new()
        instance.mesh = mesh
        instance.material_override = materials[info[0]]
        root.add_child(instance)
    parts.clear()

func solid(pos: Vector3, size: Vector3, yaw: float = 0.0, wall: bool = false) -> void:
    if size.x < 60.0 and size.z < 60.0:
        blocks.append([pos, size, yaw])
    var body := StaticBody3D.new()
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    col.shape = shape
    body.add_child(col)
    body.collision_layer = 3 if wall else 1
    body.position = pos
    body.rotation_degrees.y = yaw
    root.add_child(body)

# ---------- benda ----------
func lamp(pos: Vector3, color: Color = Color(1.5, 0.7, 0.24), reach: float = 9.0) -> void:
    lamps.append([pos, color, reach])

func _lantern(pos: Vector3) -> void:
    cyl("darkwood", 0.05, 0.07, 1.9, xf(pos + Vector3(0, 0.95, 0)))
    box("warm", Vector3(0.22, 0.3, 0.22), xf(pos + Vector3(0, 2.05, 0)))
    box("black", Vector3(0.34, 0.06, 0.34), xf(pos + Vector3(0, 2.24, 0)))
    lamp(pos + Vector3(0, 2.0, 0))

func _sky(top: Color, horizon: Color, moon: Color, density: float) -> void:
    var sky_material := ShaderMaterial.new()
    sky_material.shader = load("res://shaders/sky.gdshader")
    sky_material.set_shader_parameter("top", top)
    sky_material.set_shader_parameter("horizon", horizon)
    sky_material.set_shader_parameter("moon_color", moon)
    var sky := Sky.new()
    sky.sky_material = sky_material
    sky.radiance_size = Sky.RADIANCE_SIZE_32
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
    env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    var world := WorldEnvironment.new()
    world.environment = env
    root.add_child(world)
    var linear := horizon.srgb_to_linear()
    RenderingServer.global_shader_parameter_set("fog_color", Vector3(linear.r, linear.g, linear.b))
    RenderingServer.global_shader_parameter_set("fog_density", density)

func _ground(material: String) -> void:
    var plane := PlaneMesh.new()
    plane.size = Vector2(11, 11)
    plane.subdivide_width = 9
    plane.subdivide_depth = 9
    var arrays := plane.get_mesh_arrays()
    for x in 8:
        for z in 8:
            _add(material, arrays, xf(Vector3(-38.5 + x * 11, 0, -38.5 + z * 11)))
    solid(Vector3(0, -0.5, 0), Vector3(90, 1, 90))
    for side in [-1.0, 1.0]:
        solid(Vector3(34.0 * side, 2, 0), Vector3(1, 4, 70))
        solid(Vector3(0, 2, 34.0 * side), Vector3(70, 4, 1))
    # Dinding hutan di tepi map
    for i in 110:
        var a := TAU * i / 110.0
        var r := rng.randf_range(35, 39)
        var p := Vector3(clampf(cos(a) * r * 1.3, -r, r), 0, clampf(sin(a) * r * 1.3, -r, r))
        _tree(p, false)
        card("leaves", p * 1.06, 5.0, 4.5, false)

func _tree(pos: Vector3, collide: bool = true) -> void:
    var h := rng.randf_range(4.0, 6.5)
    cyl("bark", 0.14, 0.36, h, xf(pos + Vector3(0, h / 2, 0), rng.randf() * 360.0))
    for i in 9:
        var offset := Vector3(rng.randf_range(-1.3, 1.3), h - 1.6 + rng.randf_range(-0.6, 1.2), rng.randf_range(-1.3, 1.3))
        card("leaves", pos + offset, rng.randf_range(2.2, 3.4), rng.randf_range(2.0, 3.0))
    if collide:
        solid(pos + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6))

func _palm(pos: Vector3) -> void:
    cyl("bark", 0.12, 0.25, 6.5, xf(pos + Vector3(0, 3.25, 0), 0, Vector3(0, 0, rng.randf_range(-6, 6))))
    card("banana", pos + Vector3(0, 4.8, 0), 4.6, 3.0, true, 3)
    solid(pos + Vector3(0, 1.5, 0), Vector3(0.5, 3, 0.5))

func _plants(amount: int, texture: String, low: float, high: float, clear_x: float) -> void:
    for i in int(amount * SaveManager.density):
        var p := Vector3(rng.randf_range(-33, 33), 0, rng.randf_range(-33, 33))
        if absf(p.x) > clear_x and not indoor.has_point(Vector2(p.x, p.z)):
            var h := rng.randf_range(low, high)
            card(texture, p, h * 1.3, h, true)

func _rocks(amount: int) -> void:
    for i in int(amount * SaveManager.density):
        var p := Vector3(rng.randf_range(-32, 32), 0.08, rng.randf_range(-32, 32))
        var s := rng.randf_range(0.2, 0.8)
        if absf(p.x) > 3.0 and not indoor.has_point(Vector2(p.x, p.z)):
            ball("stone", Vector3(s, s * 0.6, s * rng.randf_range(0.7, 1.4)), p)

func _log(pos: Vector3, yaw: float) -> void:
    cyl("bark", 0.3, 0.34, 3.2, xf(pos + Vector3(0, 0.32, 0), yaw, Vector3(0, 0, 90)))
    solid(pos + Vector3(0, 0.35, 0), Vector3(3.2, 0.7, 0.7), yaw)

func _pot(pos: Vector3) -> void:
    ball("clay", Vector3(0.7, 0.75, 0.7), pos + Vector3(0, 0.34, 0))
    cyl("clay", 0.22, 0.16, 0.18, xf(pos + Vector3(0, 0.75, 0)))

func _wall(t: Transform3D, material: String, size: Vector3, pos: Vector3, yaw: float) -> void:
    box(material, size, t * xf(pos))
    solid(t * pos, size, yaw, true)

func _house(pos: Vector3, yaw: float, warm: bool) -> void:
    var t := xf(pos, yaw)
    box("darkwood", Vector3(5.4, 0.08, 4.2), t * xf(Vector3(0, 0.04, 0)))
    box("wood", Vector3(5.4, 0.07, 1.4), t * xf(Vector3(0, 0.035, 2.75)))
    _wall(t, "weave", Vector3(5, 2.6, 0.16), Vector3(0, 1.3, -1.9), yaw)
    for x in [-2.5, 2.5]:
        _wall(t, "weave", Vector3(0.16, 2.6, 3.8), Vector3(x, 1.3, 0), yaw)
    for x in [-1.6, 1.6]:
        _wall(t, "weave", Vector3(1.9, 2.6, 0.16), Vector3(x, 1.3, 1.9), yaw)
    box("weave", Vector3(1.3, 0.5, 0.16), t * xf(Vector3(0, 2.35, 1.9)))
    for x in [-2.55, -0.72, 0.72, 2.55]:
        box("darkwood", Vector3(0.14, 2.6, 0.22), t * xf(Vector3(x, 1.3, 1.9)))
    box("darkwood", Vector3(5.1, 0.08, 3.9), t * xf(Vector3(0, 2.66, 0)))
    gable("roof", Vector3(5.6, 1.9, 6.2), t * xf(Vector3(0, 3.66, 0), 90))
    box("roof", Vector3(5.8, 0.1, 1.9), t * xf(Vector3(0, 2.75, 2.7), 0, Vector3(14, 0, 0)))
    for x in [-2.6, 2.6]:
        box("darkwood", Vector3(0.14, 2.6, 0.14), t * xf(Vector3(x, 1.3, 3.3)))
    for x in [-1.7, 1.7]:
        box("warm" if warm else "black", Vector3(0.85, 0.8, 0.04), t * xf(Vector3(x, 1.6, 2.0)))
        box("darkwood", Vector3(0.07, 0.86, 0.05), t * xf(Vector3(x, 1.6, 2.03)))
        box("darkwood", Vector3(0.9, 0.07, 0.05), t * xf(Vector3(x, 1.6, 2.03)))
    _house_detail(t, warm)
    _furniture(t, yaw)
    lamp(t * Vector3(0, 2.2, 0), Color(1.1, 0.6, 0.26) if warm else Color(0.5, 0.38, 0.3), 4.5)
    box("warm", Vector3(0.16, 0.22, 0.16), t * xf(Vector3(0, 2.4, 0)))
    if warm:
        lamp(t * Vector3(0, 2.3, 2.8), Color(1.3, 0.6, 0.2), 7.0)
        box("warm", Vector3(0.2, 0.3, 0.2), t * xf(Vector3(1.0, 2.3, 2.9)))
    _door(t * xf(Vector3(-0.63, 1.05, 1.9)))

# Detail rumah panggung: dinding segitiga, lis atap, bubungan, pondasi, daun jendela, kusen.
func _house_detail(t: Transform3D, warm: bool) -> void:
    for x in [-3.11, 3.11]:
        gable("weave", Vector3(4.5, 1.5, 0.04), t * xf(Vector3(x, 3.48, 0), 90))
        box("darkwood", Vector3(0.08, 1.45, 0.1), t * xf(Vector3(x * 1.008, 3.45, 0)))
        box("black", Vector3(0.05, 0.3, 0.6), t * xf(Vector3(x * 1.006, 3.55, 0)))
        for side in [-1.0, 1.0]:
            box("darkwood", Vector3(0.12, 0.14, 3.4), t * xf(Vector3(x * 1.012, 3.66, 1.4 * side), 0, Vector3(34 * side, 0, 0)))
    box("darkwood", Vector3(6.35, 0.16, 0.22), t * xf(Vector3(0, 4.62, 0)))
    for i in 9:
        box("darkwood", Vector3(0.08, 0.09, 0.5), t * xf(Vector3(-2.6 + i * 0.65, 2.62, -2.2)))
    box("stone", Vector3(5.3, 0.3, 0.12), t * xf(Vector3(0, 0.15, -2.02)))
    for x in [-2.62, 2.62]:
        box("stone", Vector3(0.12, 0.3, 4.1), t * xf(Vector3(x, 0.15, 0)))
    for x in [-0.68, 0.68]:
        box("wood", Vector3(0.1, 2.2, 0.28), t * xf(Vector3(x, 1.1, 1.9)))
    box("wood", Vector3(1.5, 0.12, 0.3), t * xf(Vector3(0, 2.18, 1.9)))
    for x in [-1.7, 1.7]:
        for y in [1.17, 2.04]:
            box("wood", Vector3(1.04, 0.09, 0.12), t * xf(Vector3(x, y, 2.03)))
        for side in [-1.0, 1.0]:
            box("wood", Vector3(0.09, 0.95, 0.1), t * xf(Vector3(x + side * 0.48, 1.6, 2.03)))
        var out := signf(x)
        box("darkwood", Vector3(0.4, 0.84, 0.05), t * xf(Vector3(x + out * 0.66, 1.6, 2.1), -28 * out))
        for i in 4:
            box("black", Vector3(0.32, 0.03, 0.06), t * xf(Vector3(x + out * 0.66, 1.34 + i * 0.17, 2.12), -28 * out))
    if warm:
        lamp(t * Vector3(0, 1.6, 2.6), Color(1.0, 0.45, 0.14), 3.5)

func _furniture(t: Transform3D, yaw: float) -> void:
    # Dipan dengan tikar dan bantal
    box("darkwood", Vector3(1.0, 0.35, 1.9), t * xf(Vector3(1.85, 0.25, -0.8)))
    box("cloth", Vector3(0.92, 0.1, 1.8), t * xf(Vector3(1.85, 0.47, -0.8)))
    box("clay", Vector3(0.7, 0.16, 0.34), t * xf(Vector3(1.85, 0.58, -1.45)))
    solid(t * Vector3(1.85, 0.4, -0.8), Vector3(1.0, 0.8, 1.9), yaw)
    # Meja dan kursi
    box("wood", Vector3(1.1, 0.08, 0.7), t * xf(Vector3(-1.75, 0.55, -1.35)))
    for x in [-2.2, -1.3]:
        for z in [-1.6, -1.1]:
            box("darkwood", Vector3(0.08, 0.55, 0.08), t * xf(Vector3(x, 0.28, z)))
    box("darkwood", Vector3(0.45, 0.4, 0.45), t * xf(Vector3(-0.7, 0.2, -1.35)))
    # Lemari, tempayan, tikar, pigura
    box("darkwood", Vector3(0.55, 1.8, 1.1), t * xf(Vector3(-2.15, 0.9, 0.5)))
    box("black", Vector3(0.02, 1.5, 0.03), t * xf(Vector3(-1.86, 0.9, 0.5)))
    solid(t * Vector3(-2.15, 0.9, 0.5), Vector3(0.55, 1.8, 1.1), yaw)
    _pot(t * Vector3(2.05, 0, 1.3))
    box("roof", Vector3(1.8, 0.02, 1.2), t * xf(Vector3(0, 0.09, -0.3)))
    for x in [-0.6, 0.5]:
        box("darkwood", Vector3(0.6, 0.45, 0.05), t * xf(Vector3(x, 1.7, -1.79)))
        box("cloth", Vector3(0.48, 0.34, 0.06), t * xf(Vector3(x, 1.7, -1.78)))

func _door(at: Transform3D) -> void:
    var hinge := Node3D.new()
    hinge.transform = at
    root.add_child(hinge)
    _piece(hinge, BoxMesh.new(), Vector3(0.63, 0, 0), Color(0.075, 0.042, 0.026), Vector3(1.24, 2.1, 0.08))
    _piece(hinge, BoxMesh.new(), Vector3(1.05, -0.05, 0.06), Color(0.4, 0.3, 0.1), Vector3(0.08, 0.08, 0.06))
    var body := StaticBody3D.new()
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.24, 2.1, 0.1)
    col.shape = shape
    col.position = Vector3(0.63, 0, 0)
    body.add_child(col)
    body.collision_layer = 3
    hinge.add_child(body)
    doors.append({"node": hinge, "center": at * Vector3(0.63, 0, 0), "closed": hinge.rotation.y, "open": false})

func door_near(from: Vector3) -> Dictionary:
    for door in doors:
        if Vector2(door["center"].x - from.x, door["center"].z - from.z).length() < 1.9:
            return door
    return {}

func _swing(door: Dictionary, open: bool) -> void:
    door["open"] = open
    var node: Node3D = door["node"]
    var angle: float = door["closed"] + (1.75 if open else 0.0)
    node.create_tween().tween_property(node, "rotation:y", angle, 0.6)

func toggle_door(from: Vector3) -> bool:
    var door := door_near(from)
    if door.is_empty():
        return false
    _swing(door, not door["open"])
    return true

func _fence(from: Vector3, to: Vector3) -> void:
    var dir := to - from
    var count := maxi(int(dir.length() / 0.55), 1)
    var yaw := rad_to_deg(atan2(-dir.z, dir.x))
    for i in count + 1:
        box("wood", Vector3(0.11, 0.95, 0.07), xf(from + dir * (float(i) / count) + Vector3(0, rng.randf_range(0.36, 0.5), 0), yaw, Vector3(0, 0, rng.randf_range(-6, 6))))
    for y in [0.35, 0.75]:
        box("darkwood", Vector3(dir.length(), 0.08, 0.06), xf(from + dir * 0.5 + Vector3(0, y, 0), yaw))
    solid(from + dir * 0.5 + Vector3(0, 0.6, 0), Vector3(dir.length(), 1.2, 0.2), yaw)

func _well(pos: Vector3) -> void:
    cyl("stone", 1.0, 1.1, 0.9, xf(pos + Vector3(0, 0.45, 0)))
    cyl("black", 0.78, 0.78, 0.05, xf(pos + Vector3(0, 0.92, 0)))
    for x in [-0.9, 0.9]:
        box("darkwood", Vector3(0.14, 2.3, 0.14), xf(pos + Vector3(x, 1.15, 0)))
    gable("roof", Vector3(1.4, 0.6, 2.4), xf(pos + Vector3(0, 2.55, 0), 90))
    solid(pos + Vector3(0, 0.5, 0), Vector3(2, 1, 2))

func _cart(pos: Vector3, yaw: float) -> void:
    var t := xf(pos, yaw)
    box("wood", Vector3(2.4, 0.12, 1.3), t * xf(Vector3(0, 0.75, 0)))
    for z in [-0.65, 0.65]:
        for y in [0.95, 1.2]:
            box("wood", Vector3(2.4, 0.14, 0.07), t * xf(Vector3(0, y, z)))
        for x in [-1.15, 0.0, 1.15]:
            box("darkwood", Vector3(0.09, 0.6, 0.09), t * xf(Vector3(x, 1.05, z)))
    for z in [-0.82, 0.82]:
        for i in 14:
            var a := TAU * i / 14.0
            box("darkwood", Vector3(0.27, 0.1, 0.1), t * xf(Vector3(cos(a) * 0.6, 0.62 + sin(a) * 0.6, z), 0, Vector3(0, 0, rad_to_deg(a) + 90.0)))
        for i in 4:
            box("darkwood", Vector3(1.15, 0.06, 0.06), t * xf(Vector3(0, 0.62, z), 0, Vector3(0, 0, i * 45.0)))
    box("darkwood", Vector3(1.5, 0.09, 0.09), t * xf(Vector3(1.85, 0.55, 0), 0, Vector3(0, 0, -18)))
    solid(pos + Vector3(0, 0.7, 0), Vector3(2.6, 1.4, 1.8), yaw)

func _clothesline(pos: Vector3, width: float) -> void:
    for side in [-0.5, 0.5]:
        box("wood", Vector3(0.1, 2.3, 0.1), xf(pos + Vector3(width * side, 1.15, 0)))
    box("black", Vector3(width, 0.025, 0.025), xf(pos + Vector3(0, 2.2, 0)))
    for i in 3:
        box("cloth", Vector3(0.6, rng.randf_range(0.7, 1.1), 0.03), xf(pos + Vector3((i - 1) * width * 0.28, 1.7, 0), 0, Vector3(0, 0, rng.randf_range(-5, 5))))

func _banyan(pos: Vector3) -> void:
    cyl("bark", 0.8, 1.4, 6.0, xf(pos + Vector3(0, 3, 0)))
    for i in 9:
        var a := TAU * i / 9.0
        cyl("bark", 0.08, 0.3, 2.4, xf(pos + Vector3(cos(a) * 1.4, 0.8, sin(a) * 1.4), -rad_to_deg(a), Vector3(0, 0, 32)))
        cyl("bark", 0.04, 0.04, 4.0, xf(pos + Vector3(cos(a) * 2.6, 3.8, sin(a) * 2.6)))
    for i in 34:
        card("leaves", pos + Vector3(rng.randf_range(-4, 4), rng.randf_range(4.2, 7.0), rng.randf_range(-4, 4)), 3.6, 3.0)
    solid(pos + Vector3(0, 2, 0), Vector3(2.4, 4, 2.4))

func _gapura(pos: Vector3) -> void:
    for x in [-3.0, 3.0]:
        for i in 4:
            box("stone", Vector3(1.3 - i * 0.2, 0.8, 1.3 - i * 0.2), xf(pos + Vector3(x, 0.4 + i * 0.8, 0)))
        solid(pos + Vector3(x, 1.6, 0), Vector3(1.3, 3.2, 1.3))

# ---------- bangunan tambahan ----------
func _pendopo(pos: Vector3, w: float, d: float) -> void:
    box("stone", Vector3(w, 0.1, d), xf(pos + Vector3(0, 0.05, 0)))
    for x in [-0.45, 0.0, 0.45]:
        for z in [-0.45, 0.45]:
            box("darkwood", Vector3(0.22, 2.9, 0.22), xf(pos + Vector3(w * x, 1.45, d * z)))
            solid(pos + Vector3(w * x, 1.45, d * z), Vector3(0.3, 2.9, 0.3))
    gable("roof", Vector3(d + 1.2, 2.0, w + 1.2), xf(pos + Vector3(0, 3.9, 0), 90))
    for x in [-0.25, 0.25]:
        box("wood", Vector3(1.8, 0.12, 0.45), xf(pos + Vector3(w * x, 0.5, 0)))
    box("warm", Vector3(0.2, 0.3, 0.2), xf(pos + Vector3(0, 2.6, 0)))
    lamp(pos + Vector3(0, 2.5, 0))

func _ronda(pos: Vector3) -> void:
    box("wood", Vector3(2.6, 0.14, 2.0), xf(pos + Vector3(0, 0.55, 0)))
    for x in [-1.2, 1.2]:
        for z in [-0.9, 0.9]:
            box("darkwood", Vector3(0.14, 2.4, 0.14), xf(pos + Vector3(x, 1.2, z)))
    gable("roof", Vector3(2.8, 0.9, 3.2), xf(pos + Vector3(0, 2.85, 0), 90))
    cyl("wood", 0.16, 0.16, 0.9, xf(pos + Vector3(1.5, 1.5, 0.9)))
    box("black", Vector3(0.05, 0.6, 0.06), xf(pos + Vector3(1.5, 1.5, 1.06)))
    box("warm", Vector3(0.18, 0.26, 0.18), xf(pos + Vector3(0, 2.1, 0)))
    lamp(pos + Vector3(0, 2.0, 0))
    solid(pos + Vector3(0, 0.35, 0), Vector3(2.6, 0.7, 2.0))

func _warung(pos: Vector3) -> void:
    box("wood", Vector3(3.6, 1.0, 0.5), xf(pos + Vector3(0, 0.5, 0.8)))
    box("wood", Vector3(3.6, 2.4, 0.15), xf(pos + Vector3(0, 1.2, -0.9)))
    for x in [-1.75, 1.75]:
        box("darkwood", Vector3(0.14, 2.4, 0.14), xf(pos + Vector3(x, 1.2, 0.9)))
    box("roof", Vector3(4.2, 0.12, 2.8), xf(pos + Vector3(0, 2.55, 0.2), 0, Vector3(10, 0, 0)))
    for i in 9:
        ball("clay" if i % 2 == 0 else "cloth", Vector3(0.24, 0.3, 0.24), pos + Vector3(-1.5 + i * 0.37, 1.17, 0.8))
        card("leaves", pos + Vector3(-1.5 + i * 0.37, 1.7, -0.7), 0.3, 0.35, false)
    solid(pos + Vector3(0, 0.6, 0.8), Vector3(3.6, 1.2, 0.5))
    solid(pos + Vector3(0, 1.2, -0.9), Vector3(3.6, 2.4, 0.2))

func _sawah(pos: Vector3, w: float, d: float) -> void:
    box("black", Vector3(w, 0.03, d), xf(pos + Vector3(0, 0.015, 0)))
    for x in [-0.5, 0.5]:
        box("dirt", Vector3(0.5, 0.18, d), xf(pos + Vector3(w * x, 0.09, 0)))
    for z in [-0.5, 0.5]:
        box("dirt", Vector3(w, 0.18, 0.5), xf(pos + Vector3(0, 0.09, d * z)))
    for x in int(w / 0.8):
        for z in int(d / 0.8):
            card("tuft", pos + Vector3(x * 0.8 - w / 2 + 0.6, 0, z * 0.8 - d / 2 + 0.6), 0.55, 0.6)
    # Orang-orangan sawah
    box("wood", Vector3(0.1, 1.9, 0.1), xf(pos + Vector3(0, 0.95, 0)))
    box("wood", Vector3(1.5, 0.08, 0.08), xf(pos + Vector3(0, 1.4, 0)))
    box("cloth", Vector3(0.6, 0.8, 0.12), xf(pos + Vector3(0, 1.2, 0)))
    ball("clay", Vector3(0.36, 0.4, 0.36), pos + Vector3(0, 1.9, 0))
    cyl("roof", 0.02, 0.45, 0.25, xf(pos + Vector3(0, 2.15, 0)))

func _camp(pos: Vector3) -> void:
    for x in [-3.0, 3.0]:
        var tent := pos + Vector3(x, 0, 0)
        gable("cloth", Vector3(2.4, 1.5, 2.6), xf(tent + Vector3(0, 0.75, 0)))
        box("black", Vector3(0.7, 0.8, 0.05), xf(tent + Vector3(0, 0.4, 1.31)))
        solid(tent + Vector3(0, 0.7, 0), Vector3(2.2, 1.4, 2.6))
    for i in 7:
        var a := TAU * i / 7.0
        ball("stone", Vector3(0.3, 0.2, 0.3), pos + Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6 + 1.5))
    for i in 3:
        cyl("bark", 0.07, 0.07, 0.8, xf(pos + Vector3(0, 0.12, 1.5), i * 60.0, Vector3(0, 0, 90)))
    ball("warm", Vector3(0.3, 0.4, 0.3), pos + Vector3(0, 0.25, 1.5))
    lamp(pos + Vector3(0, 0.8, 1.5), Color(1.6, 0.7, 0.2), 8.0)

func _river(z: float) -> void:
    box("black", Vector3(62, 0.03, 3.4), xf(Vector3(0, 0.03, z)))
    for x in range(-30, 31, 3):
        for side in [-1.9, 1.9]:
            ball("stone", Vector3(0.9, 0.45, 0.7), Vector3(x + rng.randf_range(-1, 1), 0.08, z + side))
    for i in 9:
        box("wood", Vector3(3.2, 0.07, 0.42), xf(Vector3(0, 0.09, z - 2.0 + i * 0.5)))
    for x in [-1.6, 1.6]:
        for dz in [-2.0, 0.0, 2.0]:
            box("darkwood", Vector3(0.14, 1.1, 0.14), xf(Vector3(x, 0.55, z + dz)))
        box("wood", Vector3(0.1, 0.1, 4.2), xf(Vector3(x, 1.0, z)))

func _shrine(pos: Vector3) -> void:
    for i in 3:
        box("stone", Vector3(3.0 - i * 0.8, 0.35, 3.0 - i * 0.8), xf(pos + Vector3(0, 0.18 + i * 0.35, 0)))
    box("stone", Vector3(0.6, 1.3, 0.6), xf(pos + Vector3(0, 1.7, 0)))
    ball("stone", Vector3(0.8, 0.8, 0.8), pos + Vector3(0, 2.6, 0))
    for x in [-1.2, 1.2]:
        box("warm", Vector3(0.12, 0.2, 0.12), xf(pos + Vector3(x, 0.5, 1.2)))
    lamp(pos + Vector3(0, 0.9, 1.6), Color(0.9, 0.5, 0.2), 5.0)
    solid(pos + Vector3(0, 0.8, 0), Vector3(3, 1.6, 3))

func _keranda(pos: Vector3) -> void:
    for x in [-0.4, 0.4]:
        box("darkwood", Vector3(0.1, 0.1, 3.0), xf(pos + Vector3(x, 0.6, 0)))
        for z in [-0.9, 0.9]:
            box("darkwood", Vector3(0.1, 0.6, 0.1), xf(pos + Vector3(x, 0.3, z)))
    cyl("cloth", 0.45, 0.45, 2.0, xf(pos + Vector3(0, 0.85, 0), 0, Vector3(90, 0, 0)))
    solid(pos + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 3.0))

# ---------- map ----------
func _village() -> Dictionary:
    _sky(Color(0.015, 0.02, 0.06), Color(0.09, 0.12, 0.21), Color(0.9, 0.92, 0.85), 0.028)
    _ground("grass")
    box("dirt", Vector3(4.6, 0.04, 68), xf(Vector3(0, 0.02, 0)))
    box("dirt", Vector3(48, 0.04, 3.6), xf(Vector3(0, 0.025, -8)))
    # Halaman depan: sumur berpohon, rumah berlentera, gerobak, jemuran
    _well(Vector3(-4.6, 0, 19))
    _tree(Vector3(-4.6, 0, 19), false)
    _house(Vector3(8.6, 0, 17), -90, true)
    _house(Vector3(-11, 0, 15), 90, false)
    _cart(Vector3(4.0, 0, 11.5), 80)
    _clothesline(Vector3(-4.5, 0, 9), 3.4)
    card("banana", Vector3(-5.8, 0, 14), 4.0, 3.8)
    card("banana", Vector3(-6.8, 0, 22), 3.4, 3.2)
    _fence(Vector3(-3.2, 0, 17), Vector3(-3.2, 0, 11))
    _fence(Vector3(-3.4, 0, 27), Vector3(-3.4, 0, 21.5))
    _fence(Vector3(4.6, 0, 27), Vector3(4.6, 0, 20.5))
    var i := 0
    for z in [3.0, -18.0]:
        _house(Vector3(-9.5, 0, z), 90, i % 2 == 0)
        _house(Vector3(9.5, 0, z - 2), -90, i % 2 == 1)
        for side in [-1.0, 1.0]:
            _pot(Vector3(5.6 * side, 0, z + 3.0))
            card("banana", Vector3(10.5 * side, 0, z + 4.8), 3.2, 3.0)
            _fence(Vector3(4.2 * side, 0, z + 4.0), Vector3(4.2 * side, 0, z + 1.2))
        i += 1
    _house(Vector3(-21, 0, -13), 0, true)
    _house(Vector3(21, 0, -13), 0, false)
    for z in [22.0, 9.0, -2.0, -14.0, -26.0]:
        _lantern(Vector3(2.9 if int(z) % 2 == 0 else -2.9, 0, z))
    _gapura(Vector3(0, 0, -24))
    _fence(Vector3(-28, 0, 6), Vector3(-15, 0, 6))
    _fence(Vector3(15, 0, 3), Vector3(28, 0, 3))
    _well(Vector3(15, 0, 8))
    _pendopo(Vector3(-19, 0, -26), 8.0, 6.0)
    _pendopo(Vector3(22, 0, 25), 7.0, 6.0)
    _ronda(Vector3(7, 0, 27))
    _warung(Vector3(-16, 0, -2.5))
    _sawah(Vector3(20, 0, -25), 13.0, 11.0)
    _sawah(Vector3(-22, 0, -0.5), 6.0, 9.0)
    _house(Vector3(23, 0, 15), -90, false)
    _cart(Vector3(-12, 0, 27), 20)
    _banyan(Vector3(-23, 0, 20))
    for n in 70:
        var p := Vector3(rng.randf_range(15, 31) * (-1.0 if n % 2 == 0 else 1.0), 0, rng.randf_range(-31, 31))
        var reserved := false
        for spot in [Vector2(-19, -26), Vector2(22, 25), Vector2(-16, -2), Vector2(20, -25), Vector2(-22, 0), Vector2(23, 15), Vector2(-12, 27)]:
            if Vector2(p.x, p.z).distance_to(spot) < 8.0:
                reserved = true
        if not reserved and p.distance_to(Vector3(15, 0, 8)) > 4.0 and p.distance_to(Vector3(-23, 0, 20)) > 6.0 and absf(p.z + 8.0) > 4.0 and absf(p.z + 12.0) > 5.0:
            if n % 5 == 0:
                _palm(p)
            elif n % 5 == 1:
                card("bamboo", p, 3.6, 6.0)
            elif n % 5 == 2:
                card("banana", p, 3.4, 3.2)
            else:
                _tree(p)
    _log(Vector3(16, 0, 18), 30)
    _rocks(70)
    _plants(1100, "tuft", 0.25, 0.6, 2.8)
    _plants(160, "leaves", 0.6, 1.2, 6.0)
    return {"spawn": Vector3(0, 0.1, 27), "ghost": Vector3(0, 0, -22), "exit": Vector3(0, 0, -30), "kind": 0,
        "items": [Vector3(15, 0, 11), Vector3(-19, 0, -6), Vector3(20, 0, -5), Vector3(0, 0, -15), Vector3(-17, 0, 14)]}

func _forest() -> Dictionary:
    ambient = Color(0.09, 0.17, 0.2)
    moonlight = Color(0.16, 0.3, 0.32)
    _sky(Color(0.008, 0.025, 0.03), Color(0.07, 0.15, 0.15), Color(0.75, 0.95, 0.88), 0.052)
    _ground("grass")
    for z in range(-30, 31, 3):
        box("dirt", Vector3(2.8, 0.04, 3.6), xf(Vector3(sin(z * 0.13) * 1.2, 0.02 + (z % 2) * 0.003, z), cos(z * 0.13) * 9.0))
    var items := [Vector3(-22, 0, 14), Vector3(21, 0, 18), Vector3(-18, 0, -16), Vector3(23, 0, -12), Vector3(4, 0, -5)]
    var clear := items.duplicate()
    clear.append_array([Vector3(0, 0, 27), Vector3(0, 0, -29), Vector3(-11, 0, 2), Vector3(12, 0, -20)])
    for spot in [Vector2(16, 3), Vector2(19, 3), Vector2(13, 3), Vector2(-14, -25), Vector2(-21, 24),
            Vector2(6, 12), Vector2(-24, -4), Vector2(23, -12), Vector2(12, -17), Vector2(-7, 2)]:
        clear.append(Vector3(spot.x, 0, spot.y))
    for x in range(-30, 31, 5):
        for z in range(-30, 31, 5):
            var p := Vector3(x + rng.randf_range(-1.8, 1.8), 0, z + rng.randf_range(-1.8, 1.8))
            var open_spot := absf(p.x) > 3.0
            for c in clear:
                if p.distance_to(c) < 4.0:
                    open_spot = false
            if open_spot:
                if rng.randf() < 0.18:
                    card("bamboo", p, 3.4, 6.5)
                    solid(p + Vector3(0, 1, 0), Vector3(0.8, 2, 0.8))
                else:
                    _tree(p)
    _banyan(Vector3(12, 0, -20))
    _camp(Vector3(16, 0, 3))
    _river(10.0)
    _shrine(Vector3(-14, 0, -25))
    _house(Vector3(-21, 0, 24), 90, false)
    _house(Vector3(-11, 0, 2), 90, true)
    for i in 10:
        _log(Vector3(rng.randf_range(6, 28) * (-1.0 if i % 2 == 0 else 1.0), 0, rng.randf_range(-24, 6)), rng.randf() * 180.0)
    for p in items:
        _lantern(p + Vector3(1.5, 0, 0))
    for z in [20.0, -20.0]:
        _lantern(Vector3(-2.4, 0, z))
    _rocks(130)
    _plants(2200, "tuft", 0.3, 0.9, 2.0)
    _plants(380, "leaves", 0.7, 1.5, 3.2)
    return {"spawn": Vector3(0, 0.1, 27), "ghost": Vector3(8, 0, -24), "exit": Vector3(0, 0, -29), "kind": 1, "items": items}

func _grave(pos: Vector3) -> void:
    var tilt := rng.randf_range(-9, 9)
    var yaw := rng.randf_range(-10, 10)
    box("dirt", Vector3(0.95, 0.22, 2.0), xf(pos + Vector3(0, 0.11, 0), yaw))
    ball("dirt", Vector3(0.8, 0.4, 1.7), pos + Vector3(0, 0.2, 0))
    box("stone", Vector3(0.6, rng.randf_range(0.7, 1.1), 0.16), xf(pos + Vector3(0, 0.45, -1.0), yaw, Vector3(0, 0, tilt)))
    box("stone", Vector3(0.28, 0.45, 0.14), xf(pos + Vector3(0, 0.25, 1.0), yaw, Vector3(0, 0, -tilt)))
    if rng.randf() < 0.2:
        box("cloth", Vector3(0.68, 0.35, 0.22), xf(pos + Vector3(0, 0.65, -1.0), yaw, Vector3(0, 0, tilt)))
    solid(pos + Vector3(0, 0.4, -1.0), Vector3(0.7, 0.8, 0.3))

func _kamboja(pos: Vector3) -> void:
    cyl("bark", 0.14, 0.34, 2.2, xf(pos + Vector3(0, 1.1, 0)))
    for i in 5:
        var a := TAU * i / 5.0 + rng.randf()
        var tip := pos + Vector3(cos(a) * 1.2, 2.9, sin(a) * 1.2)
        cyl("bark", 0.05, 0.13, 1.9, xf(pos + Vector3(cos(a) * 0.6, 2.5, sin(a) * 0.6), -rad_to_deg(a), Vector3(0, 0, -52)))
        if rng.randf() < 0.75:
            card("leaves", tip - Vector3(0, 0.4, 0), 1.5, 1.2)
        for f in 3:
            ball("cloth", Vector3.ONE * 0.11, tip + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.2, 0.5), rng.randf_range(-0.5, 0.5)))
    solid(pos + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6))

func _cemetery() -> Dictionary:
    ambient = Color(0.17, 0.12, 0.2)
    moonlight = Color(0.34, 0.2, 0.28)
    _sky(Color(0.035, 0.005, 0.02), Color(0.17, 0.065, 0.1), Color(1.0, 0.45, 0.35), 0.033)
    _ground("dirt")
    box("stone", Vector3(3.6, 0.05, 66), xf(Vector3(0, 0.02, 0)))
    for x in [-20, -15, -10, -5, 5, 10, 15, 20]:
        for z in [-22, -17, -12, -7, 6, 11, 16]:
            if rng.randf() < 0.9:
                _grave(Vector3(x + rng.randf_range(-0.6, 0.6), 0, z + rng.randf_range(-0.6, 0.6)))
    for i in 26:
        var side := -1.0 if i % 2 == 0 else 1.0
        var p := Vector3(side * rng.randf_range(23, 30), 0, rng.randf_range(-30, 30))
        if i % 3 == 0:
            _tree(p)
        else:
            _kamboja(p)
    for z in [-19.0, -3.0, 13.0]:
        _kamboja(Vector3(-3.6, 0, z))
        _kamboja(Vector3(3.6, 0, z + 6.0))
    for side in [-1.0, 1.0]:
        _fence(Vector3(3.5 * side, 0, 22), Vector3(30.0 * side, 0, 22))
    _gapura(Vector3(0, 0, 22))
    _house(Vector3(-12, 0, 28), 90, true)
    _banyan(Vector3(-25, 0, -24))
    _banyan(Vector3(25, 0, 26))
    # Cungkup keramat di tengah
    for x in [-3.0, 3.0]:
        for z in [-2.5, 2.5]:
            box("darkwood", Vector3(0.3, 3.0, 0.3), xf(Vector3(x, 1.5, z)))
            solid(Vector3(x, 1.5, z), Vector3(0.4, 3, 0.4))
    gable("roof", Vector3(7.4, 2.0, 6.4), xf(Vector3(0, 4.0, 0)))
    box("cloth", Vector3(6.0, 0.5, 0.08), xf(Vector3(0, 2.75, -2.5)))
    for z in [18.0, 2.5, -10.0, -25.0]:
        _lantern(Vector3(2.6, 0, z))
    _well(Vector3(-24, 0, 2))
    _keranda(Vector3(-25, 0, -11))
    _keranda(Vector3(25, 0, -15))
    _pendopo(Vector3(23, 0, -3), 5.0, 5.0)
    _shrine(Vector3(-26, 0, 13))
    for i in 40:
        var cx := 5.0 * rng.randi_range(1, 4) * (-1.0 if i % 2 == 0 else 1.0)
        var cz: float = [-22, -17, -12, -7, 6, 11, 16][rng.randi_range(0, 6)]
        box("cloth", Vector3(0.06, 0.18, 0.06), xf(Vector3(cx + 0.4, 0.33, cz - 0.7)))
        ball("warm", Vector3(0.07, 0.12, 0.07), Vector3(cx + 0.4, 0.48, cz - 0.7))
    _rocks(90)
    _plants(900, "tuft", 0.2, 0.55, 2.4)
    return {"spawn": Vector3(0, 0.1, 29), "ghost": Vector3(0, 0, -26), "exit": Vector3(0, 0, -30), "kind": 2,
        "items": [Vector3(0, 0, 0), Vector3(-17.5, 0, -19.5), Vector3(17.5, 0, -19.5), Vector3(-17.5, 0, 13.5), Vector3(17.5, 0, 3)]}

# ---------- detail pengisi ----------
func flat(texture: String, pos: Vector3, size: float) -> void:
    var yaw := rng.randf() * TAU
    var x := Vector3(cos(yaw), 0, sin(yaw)) * size * 0.5
    var z := Vector3(-x.z, 0, x.x)
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([-x - z, x - z, x + z, -x + z])
    arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
    arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
    arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
    arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
    _add("card_" + texture, arrays, Transform3D(Basis(), pos + Vector3(0, rng.randf_range(0.055, 0.075), 0)))

func _free_spot(p: Vector3, radius: float, keep: Array) -> bool:
    for k in keep:
        if Vector2(p.x - k.x, p.z - k.z).length() < radius + 1.6:
            return false
    for b in blocks:
        var d: Vector3 = (p - b[0]).rotated(Vector3.UP, -deg_to_rad(b[2]))
        if absf(d.x) < b[1].x * 0.5 + radius and absf(d.z) < b[1].z * 0.5 + radius:
            return false
    return true

func _woodpile(p: Vector3, yaw: float) -> void:
    var t := xf(p, yaw)
    for row in 3:
        for i in 5 - row:
            cyl("bark", 0.11, 0.11, 1.1, t * xf(Vector3((i - (4 - row) * 0.5) * 0.23, 0.11 + row * 0.2, 0), 0, Vector3(90, 0, 0)))
    solid(p + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 1.1), yaw)

func _barrels(p: Vector3) -> void:
    for i in rng.randi_range(2, 3):
        var q := p + Vector3(i * 0.55 - 0.5, 0, rng.randf_range(-0.2, 0.2))
        cyl("wood", 0.25, 0.27, 0.8, xf(q + Vector3(0, 0.4, 0), rng.randf() * 360.0))
        for y in [0.15, 0.65]:
            cyl("black", 0.285, 0.285, 0.05, xf(q + Vector3(0, y, 0)))
    solid(p + Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 0.7))

func _crates(p: Vector3) -> void:
    var yaw := rng.randf() * 360.0
    box("wood", Vector3(0.75, 0.6, 0.75), xf(p + Vector3(0, 0.3, 0), yaw))
    box("darkwood", Vector3(0.79, 0.07, 0.79), xf(p + Vector3(0, 0.45, 0), yaw))
    box("wood", Vector3(0.5, 0.42, 0.5), xf(p + Vector3(0.1, 0.81, 0), yaw + 25.0))
    cyl("roof", 0.34, 0.22, 0.3, xf(p + Vector3(0.75, 0.15, 0.2)))
    solid(p + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 0.8), yaw)

func _mortar(p: Vector3) -> void:
    cyl("darkwood", 0.3, 0.2, 0.55, xf(p + Vector3(0, 0.27, 0)))
    cyl("black", 0.2, 0.2, 0.02, xf(p + Vector3(0, 0.56, 0)))
    cyl("wood", 0.05, 0.05, 1.5, xf(p + Vector3(0.28, 0.72, 0), 0, Vector3(0, 0, 14)))
    solid(p + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6))

func _dead_tree(p: Vector3) -> void:
    var h := rng.randf_range(3.0, 4.6)
    cyl("bark", 0.07, 0.28, h, xf(p + Vector3(0, h / 2, 0), 0, Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7))))
    for i in 6:
        var a := TAU * i / 6.0 + rng.randf()
        var y := rng.randf_range(h * 0.45, h)
        var reach := rng.randf_range(0.5, 1.2)
        var out := Vector3(cos(a), 0, sin(a))
        cyl("bark", 0.015, 0.07, reach * 1.4, xf(p + out * reach * 0.5 + Vector3(0, y + reach * 0.4, 0), -rad_to_deg(a), Vector3(0, 0, -52)))
        cyl("bark", 0.008, 0.028, 0.7, xf(p + out * reach + Vector3(0, y + reach, 0), rng.randf() * 360.0, Vector3(30, 0, 35)))
    solid(p + Vector3(0, 1.2, 0), Vector3(0.5, 2.4, 0.5))

func _bush(p: Vector3) -> void:
    for i in 4:
        var w := rng.randf_range(0.8, 1.4)
        card("leaves", p + Vector3(rng.randf_range(-0.6, 0.6), -0.1, rng.randf_range(-0.6, 0.6)), w, w * 0.85)
    for i in 3:
        card("tuft", p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), 0.8, rng.randf_range(0.5, 1.0))

func _stump(p: Vector3) -> void:
    cyl("bark", 0.3, 0.42, 0.55, xf(p + Vector3(0, 0.27, 0)))
    cyl("wood", 0.29, 0.29, 0.02, xf(p + Vector3(0, 0.56, 0)))
    for i in 4:
        var a := TAU * i / 4.0 + rng.randf()
        cyl("bark", 0.04, 0.13, 0.8, xf(p + Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), -rad_to_deg(a), Vector3(0, 0, -78)))
    for i in 5:
        var q := p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
        cyl("cloth", 0.02, 0.03, 0.12, xf(q + Vector3(0, 0.06, 0)))
        ball("clay", Vector3(0.14, 0.08, 0.14), q + Vector3(0, 0.13, 0))
    solid(p + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7))

func _boulders(p: Vector3) -> void:
    ball("stone", Vector3(1.3, 0.9, 1.1), p + Vector3(0, 0.25, 0))
    ball("stone", Vector3(0.7, 0.55, 0.8), p + Vector3(0.8, 0.14, 0.3))
    ball("stone", Vector3(0.4, 0.3, 0.4), p + Vector3(-0.7, 0.08, -0.4))
    solid(p + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 1.0))

func _old_grave(p: Vector3) -> void:
    var yaw := rng.randf() * 360.0
    box("stone", Vector3(0.5, rng.randf_range(0.4, 0.8), 0.13), xf(p + Vector3(0, 0.25, 0), yaw, Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-18, 18))))
    ball("dirt", Vector3(0.7, 0.3, 1.4), p + Vector3(0, 0.08, 0.3))
    for i in 6:
        ball("clay" if i % 2 == 0 else "cloth", Vector3.ONE * 0.08, p + Vector3(rng.randf_range(-0.4, 0.4), 0.2, rng.randf_range(0, 0.8)))
    solid(p + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.3))

func _dress(map_id: int, info: Dictionary) -> void:
    var keep: Array = [info["spawn"], info["exit"], info["ghost"]]
    keep.append_array(info["items"])
    for step in Story.get_map(map_id)["steps"]:
        for target in step.get("targets", []):
            keep.append(target["pos"])
    for door in doors:
        keep.append(door["center"])
    var step := 3.6
    for ix in 17:
        for iz in 17:
            var p := Vector3(-29 + ix * step + rng.randf_range(-1.2, 1.2), 0, -29 + iz * step + rng.randf_range(-1.2, 1.2))
            if absf(p.x) > 32.0 or absf(p.z) > 32.0:
                continue
            if indoor.has_point(Vector2(p.x, p.z)):
                continue
            var road := absf(p.x) < 3.4
            if map_id == 0:
                road = road or (absf(p.z + 8.0) < 2.6 and absf(p.x) < 25.0)
            elif map_id == 1:
                road = absf(p.x - sin(p.z * 0.13) * 1.2) < 2.4 or absf(p.z - 10.0) < 2.8
            flat("litter", p + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), rng.randf_range(1.3, 2.4))
            if road or rng.randf() > 0.5 + 0.3 * minf(SaveManager.density, 1.0) or not _free_spot(p, 0.9, keep):
                continue
            var pick := rng.randi_range(0, 7)
            match map_id:
                0:
                    match pick:
                        0: _woodpile(p, rng.randf() * 180.0)
                        1: _barrels(p)
                        2: _crates(p)
                        3: _mortar(p)
                        4: card("banana", p, rng.randf_range(2.4, 3.4), rng.randf_range(2.4, 3.4))
                        5: _dead_tree(p)
                        _: _bush(p)
                1:
                    match pick:
                        0: _stump(p)
                        1: _boulders(p)
                        2: _dead_tree(p)
                        3: card("bamboo", p, 2.6, rng.randf_range(3.5, 5.5))
                        4: card("banana", p, 1.8, 1.4)
                        _: _bush(p)
                3:
                    match pick:
                        0: _dead_tree(p)
                        1: _boulders(p)
                        2: _crates(p)
                        3: _barrels(p)
                        _: _bush(p)
                _:
                    match pick:
                        0, 1: _old_grave(p)
                        2: _dead_tree(p)
                        3: _boulders(p)
                        4: _stump(p)
                        _: _bush(p)

# ---------- navigasi hantu ----------
# Petak 0.5 m: semua benda padat dihindari, pintu dianggap bisa dilewati.
func _build_nav() -> void:
    var cells := int(EDGE * 2.0 / CELL) + 1
    nav.region = Rect2i(0, 0, cells, cells)
    nav.cell_size = Vector2(CELL, CELL)
    nav.offset = Vector2(-EDGE, -EDGE)
    nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    nav.update()
    for b in blocks:
        var pos: Vector3 = b[0]
        var size: Vector3 = b[1]
        var yaw: float = deg_to_rad(b[2])
        if pos.y - size.y * 0.5 > 1.6:
            continue
        var half := Vector2(size.x, size.z) * 0.5 + Vector2(0.2, 0.2)
        var reach := half.length()
        var low := cell_of(pos - Vector3(reach, 0, reach))
        var high := cell_of(pos + Vector3(reach, 0, reach))
        for x in range(low.x, high.x + 1):
            for y in range(low.y, high.y + 1):
                var d := (point_of(Vector2i(x, y)) - pos).rotated(Vector3.UP, -yaw)
                if absf(d.x) <= half.x and absf(d.z) <= half.y:
                    nav.set_point_solid(Vector2i(x, y), true)

func cell_of(p: Vector3) -> Vector2i:
    var last := int(EDGE * 2.0 / CELL)
    return Vector2i(clampi(roundi((p.x + EDGE) / CELL), 0, last), clampi(roundi((p.z + EDGE) / CELL), 0, last))

func point_of(c: Vector2i) -> Vector3:
    return Vector3(c.x * CELL - EDGE, 0, c.y * CELL - EDGE)

func blocked(p: Vector3) -> bool:
    return nav.is_point_solid(cell_of(p))

func free_cell(p: Vector3) -> Vector2i:
    var c := cell_of(p)
    for radius in 14:
        for x in range(-radius, radius + 1):
            for y in range(-radius, radius + 1):
                var n := c + Vector2i(x, y)
                if nav.is_in_boundsv(n) and not nav.is_point_solid(n):
                    return n
    return c

func path(from: Vector3, to: Vector3) -> PackedVector2Array:
    return nav.get_point_path(free_cell(from), free_cell(to))

# Garis lurus bebas halangan?
func clear_line(from: Vector3, to: Vector3) -> bool:
    var count := int(from.distance_to(to) / (CELL * 0.6)) + 1
    for i in count + 1:
        if blocked(from.lerp(to, float(i) / count)):
            return false
    return true

# Hantu mendorong pintu yang menghalanginya.
func push_door(from: Vector3) -> bool:
    var door := door_near(from)
    if door.is_empty() or door["open"]:
        return false
    _swing(door, true)
    return true

# ---------- rumah sakit ----------
const HEIGHT := 3.2

func _sign(text: String, pos: Vector3, yaw: float, color: Color = Color(0.75, 0.95, 0.88)) -> void:
    var label := Label3D.new()
    label.text = text
    label.font_size = 56
    label.pixel_size = 0.0045
    label.outline_size = 10
    label.modulate = color
    label.position = pos
    label.rotation_degrees.y = yaw
    root.add_child(label)

# Dinding lurus searah sumbu; gaps = posisi tengah tiap pintu di sepanjang dinding.
func _hwall(from: Vector2, to: Vector2, gaps: Array = []) -> void:
    var along_x := absf(to.x - from.x) > absf(to.y - from.y)
    var start := from.x if along_x else from.y
    var stop := to.x if along_x else to.y
    var line := from.y if along_x else from.x
    var cuts: Array = gaps.duplicate()
    cuts.sort()
    cuts.append(stop + 0.7)
    var cursor := start
    for cut in cuts:
        var finish := minf(cut - 0.7, stop)
        while finish - cursor > 0.05:
            var length := minf(finish - cursor, 8.0)
            var middle := cursor + length * 0.5
            var size := Vector3(length, HEIGHT, 0.2) if along_x else Vector3(0.2, HEIGHT, length)
            var pos := Vector3(middle, HEIGHT * 0.5, line) if along_x else Vector3(line, HEIGHT * 0.5, middle)
            box("plaster", size, xf(pos))
            var trim := Vector3(length, 0.9, 0.23) if along_x else Vector3(0.23, 0.9, length)
            box("green", trim, xf(Vector3(pos.x, 0.45, pos.z)))
            solid(pos, size, 0.0, true)
            cursor += length
        cursor = cut + 0.7
    for gap in gaps:
        var top := Vector3(gap, 2.65, line) if along_x else Vector3(line, 2.65, gap)
        box("plaster", Vector3(1.4, 1.1, 0.2) if along_x else Vector3(0.2, 1.1, 1.4), xf(top))
        for edge in [-0.72, 0.72]:
            var post := Vector3(gap + edge, 1.08, line) if along_x else Vector3(line, 1.08, gap + edge)
            box("darkwood", Vector3(0.12, 2.16, 0.3) if along_x else Vector3(0.3, 2.16, 0.12), xf(post))
        if along_x:
            _door(xf(Vector3(gap - 0.63, 1.05, line)))
        else:
            _door(xf(Vector3(line, 1.05, gap + 0.63), 90))

func _ceiling_lamp(pos: Vector3, color: Color = Color(0.55, 0.85, 0.72), reach: float = 8.0) -> void:
    box("neon", Vector3(1.2, 0.07, 0.22), xf(Vector3(pos.x, HEIGHT - 0.06, pos.z)))
    lamp(Vector3(pos.x, HEIGHT - 0.5, pos.z), color, reach)

func _bed(p: Vector3, yaw: float, covered: bool = false) -> void:
    var t := xf(p, yaw)
    for x in [-0.42, 0.42]:
        for z in [-0.9, 0.9]:
            cyl("metal", 0.035, 0.035, 0.6, t * xf(Vector3(x, 0.3, z)))
    box("metal", Vector3(0.95, 0.08, 1.95), t * xf(Vector3(0, 0.6, 0)))
    box("cloth", Vector3(0.88, 0.16, 1.88), t * xf(Vector3(0, 0.72, 0)))
    box("metal", Vector3(0.95, 0.6, 0.06), t * xf(Vector3(0, 0.9, -0.98)))
    box("cloth", Vector3(0.55, 0.12, 0.35), t * xf(Vector3(0, 0.86, -0.68)))
    if covered:
        cyl("cloth", 0.2, 0.26, 1.35, t * xf(Vector3(0, 0.9, 0.15), 0, Vector3(90, 0, 0)))
        ball("cloth", Vector3(0.3, 0.3, 0.34), t * Vector3(0, 0.94, -0.68))
        box("red", Vector3(0.22, 0.02, 0.4), t * xf(Vector3(0.05, 1.14, -0.05), 20))
    else:
        box("green", Vector3(0.9, 0.08, 1.1), t * xf(Vector3(0, 0.83, 0.35), rng.randf_range(-7, 7)))
    solid(p + Vector3(0, 0.45, 0), Vector3(0.95, 0.9, 1.95), yaw)

func _iv(p: Vector3) -> void:
    cyl("metal", 0.02, 0.02, 1.8, xf(p + Vector3(0, 0.9, 0)))
    box("metal", Vector3(0.4, 0.03, 0.03), xf(p + Vector3(0, 1.8, 0)))
    box("red", Vector3(0.12, 0.2, 0.06), xf(p + Vector3(0.18, 1.66, 0)))
    box("metal", Vector3(0.4, 0.05, 0.4), xf(p + Vector3(0, 0.03, 0)))

func _wheelchair(p: Vector3, yaw: float) -> void:
    var t := xf(p, yaw)
    box("black", Vector3(0.5, 0.06, 0.5), t * xf(Vector3(0, 0.5, 0)))
    box("black", Vector3(0.5, 0.55, 0.06), t * xf(Vector3(0, 0.82, -0.26)))
    for x in [-0.3, 0.3]:
        cyl("metal", 0.3, 0.3, 0.05, t * xf(Vector3(x, 0.32, -0.05), 0, Vector3(0, 0, 90)))
        cyl("black", 0.22, 0.22, 0.06, t * xf(Vector3(x, 0.32, -0.05), 0, Vector3(0, 0, 90)))
        box("metal", Vector3(0.05, 0.05, 0.5), t * xf(Vector3(x * 0.85, 0.72, 0)))

func _cabinet(p: Vector3, yaw: float) -> void:
    var t := xf(p, yaw)
    box("metal", Vector3(1.4, 2.0, 0.45), t * xf(Vector3(0, 1.0, 0)))
    for y in [0.7, 1.15, 1.6]:
        box("black", Vector3(1.28, 0.36, 0.02), t * xf(Vector3(0, y, 0.23)))
        for i in 6:
            cyl("green" if (i + int(y * 10)) % 3 == 0 else ("red" if i % 3 == 1 else "cloth"), 0.05, 0.06, 0.2, t * xf(Vector3(-0.5 + i * 0.2, y - 0.08, 0.27)))
    solid(p + Vector3(0, 1.0, 0), Vector3(1.4, 2.0, 0.45), yaw)

func _bench(p: Vector3, yaw: float) -> void:
    var t := xf(p, yaw)
    for i in 4:
        box("wood", Vector3(0.55, 0.07, 0.5), t * xf(Vector3(-0.9 + i * 0.6, 0.45, 0)))
        box("wood", Vector3(0.55, 0.4, 0.06), t * xf(Vector3(-0.9 + i * 0.6, 0.8, -0.25)))
    for x in [-1.1, 1.1]:
        box("metal", Vector3(0.07, 0.45, 0.45), t * xf(Vector3(x, 0.22, 0)))
    solid(p + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.6), yaw)

func _table(p: Vector3, yaw: float, w: float = 1.6) -> void:
    var t := xf(p, yaw)
    box("wood", Vector3(w, 0.08, 0.8), t * xf(Vector3(0, 0.8, 0)))
    for x in [-0.45, 0.45]:
        box("darkwood", Vector3(0.1, 0.78, 0.7), t * xf(Vector3(w * x, 0.39, 0)))
    for i in 4:
        box("cloth", Vector3(0.24, 0.01, 0.32), t * xf(Vector3(-w * 0.3 + i * w * 0.2, 0.846 + i * 0.002, rng.randf_range(-0.15, 0.15)), rng.randf_range(-30, 30)))
    solid(p + Vector3(0, 0.42, 0), Vector3(w, 0.84, 0.8), yaw)

func _operating(p: Vector3) -> void:
    cyl("metal", 0.12, 0.3, 0.8, xf(p + Vector3(0, 0.4, 0)))
    box("metal", Vector3(0.8, 0.1, 2.0), xf(p + Vector3(0, 0.85, 0)))
    box("green", Vector3(0.78, 0.06, 1.3), xf(p + Vector3(0, 0.93, 0.3)))
    box("red", Vector3(0.4, 0.015, 0.5), xf(p + Vector3(0.1, 0.97, -0.2), 30))
    cyl("metal", 0.04, 0.04, 0.9, xf(p + Vector3(0, HEIGHT - 0.45, 0)))
    cyl("metal", 0.2, 0.55, 0.25, xf(p + Vector3(0, HEIGHT - 1.0, 0)))
    for i in 5:
        var a := TAU * i / 5.0
        ball("neon", Vector3(0.16, 0.05, 0.16), p + Vector3(cos(a) * 0.28, HEIGHT - 1.14, sin(a) * 0.28))
    lamp(p + Vector3(0, 1.9, 0), Color(1.1, 1.15, 1.0), 4.5)
    _table(p + Vector3(1.8, 0, 0.3), 90, 1.0)
    solid(p + Vector3(0, 0.5, 0), Vector3(0.85, 1.0, 2.0))

func _morgue_wall(p: Vector3) -> void:
    box("metal", Vector3(0.6, 2.4, 5.4), xf(p + Vector3(0, 1.2, 0)))
    for i in 5:
        for j in 3:
            var at := p + Vector3(-0.32, 0.45 + j * 0.72, -2.1 + i * 1.05)
            if i == 2 and j == 1:
                box("black", Vector3(0.05, 0.62, 0.9), xf(at))
                box("metal", Vector3(1.2, 0.07, 0.7), xf(at + Vector3(-0.55, -0.22, 0)))
                cyl("cloth", 0.16, 0.19, 0.95, xf(at + Vector3(-0.55, -0.02, 0), 0, Vector3(0, 0, 90)))
            else:
                box("metal", Vector3(0.05, 0.62, 0.9), xf(at))
                box("black", Vector3(0.05, 0.05, 0.3), xf(at + Vector3(-0.04, 0, 0)))
    solid(p + Vector3(0, 1.2, 0), Vector3(0.6, 2.4, 5.4))

func _ambulance(p: Vector3) -> void:
    box("cloth", Vector3(2.2, 1.7, 3.4), xf(p + Vector3(0, 1.45, -0.4)))
    box("cloth", Vector3(2.1, 1.1, 1.3), xf(p + Vector3(0, 1.15, 1.95)))
    box("black", Vector3(1.9, 0.5, 0.05), xf(p + Vector3(0, 1.45, 2.61)))
    for x in [-1.12, 1.12]:
        box("red", Vector3(0.03, 0.22, 3.4), xf(p + Vector3(x, 1.25, -0.4)))
        box("red", Vector3(0.04, 0.7, 0.22), xf(p + Vector3(x, 1.75, -0.4)))
        box("red", Vector3(0.04, 0.22, 0.7), xf(p + Vector3(x, 1.75, -0.4)))
        for z in [-1.4, 1.7]:
            cyl("black", 0.45, 0.45, 0.3, xf(p + Vector3(x * 0.95, 0.45, z), 0, Vector3(0, 0, 90)))
    box("red", Vector3(0.9, 0.18, 0.3), xf(p + Vector3(0, 2.4, 0.9)))
    lamp(p + Vector3(0, 2.8, 0.9), Color(1.5, 0.15, 0.12), 7.0)
    solid(p + Vector3(0, 1.0, 0.3), Vector3(2.4, 2.0, 4.8))

func _window(pos: Vector3, yaw: float, lit: bool) -> void:
    var t := xf(pos, yaw)
    box("warm" if lit else "black", Vector3(1.3, 1.25, 0.04), t)
    for x in [-0.68, 0.0, 0.68]:
        box("darkwood", Vector3(0.09, 1.34, 0.08), t * xf(Vector3(x, 0, 0.02)))
    for y in [-0.66, 0.0, 0.66]:
        box("darkwood", Vector3(1.45, 0.09, 0.08), t * xf(Vector3(0, y, 0.02)))
    box("stone", Vector3(1.65, 0.12, 0.24), t * xf(Vector3(0, -0.76, 0.08)))

func _hospital_detail() -> void:
    # Atap pelana besar, terlihat dari halaman.
    gable("roof", Vector3(34.6, 4.0, 41.6), xf(Vector3(0, HEIGHT + 2.14, -6)))
    box("darkwood", Vector3(34.8, 0.22, 0.3), xf(Vector3(0, HEIGHT + 0.2, 14.75)))
    for i in 8:
        var x := -14.0 + i * 4.0
        if absf(x) > 3.0:
            _window(Vector3(x, 1.75, 14.13), 0, i % 3 == 0)
            _window(Vector3(x, 1.75, 13.87), 180, false)
    for i in 9:
        var z := -23.0 + i * 4.2
        _window(Vector3(-16.13, 1.75, z), -90, i % 4 == 1)
        _window(Vector3(16.13, 1.75, z), 90, false)
        _window(Vector3(-15.87, 1.75, z), 90, false)
    # Teras masuk
    box("roof", Vector3(6.4, 0.16, 3.0), xf(Vector3(0, 3.05, 15.5), 0, Vector3(9, 0, 0)))
    for x in [-2.9, 2.9]:
        cyl("plaster", 0.17, 0.2, 2.9, xf(Vector3(x, 1.45, 16.7)))
        box("stone", Vector3(0.5, 0.25, 0.5), xf(Vector3(x, 0.12, 16.7)))
        solid(Vector3(x, 1.45, 16.7), Vector3(0.4, 2.9, 0.4))
    # Balok langit-langit
    for i in 10:
        for x in [-9.0, 0.0, 9.0]:
            box("darkwood", Vector3(8.9 if x != 0.0 else 4.0, 0.16, 0.2), xf(Vector3(x * 1.0, HEIGHT - 0.09, -24.0 + i * 4.0)))

func _hospital() -> Dictionary:
    ambient = Color(0.1, 0.15, 0.16)
    moonlight = Color(0.12, 0.18, 0.24)
    indoor = Rect2(-17.5, -27.5, 35.0, 43.0)
    _sky(Color(0.01, 0.015, 0.035), Color(0.06, 0.09, 0.12), Color(0.8, 0.88, 0.9), 0.03)
    _ground("grass")
    # Lantai dan langit-langit dibuat per petak supaya cahayanya akurat.
    for i in 4:
        for j in 5:
            var at := Vector3(-12.0 + i * 8.0, 0, -22.0 + j * 8.0)
            box("tile", Vector3(8.0, 0.04, 8.0), xf(at + Vector3(0, 0.02, 0)))
            box("ceiling", Vector3(8.0, 0.12, 8.0), xf(at + Vector3(0, HEIGHT + 0.06, 0)))
    # Dinding luar
    _hwall(Vector2(-16, -26), Vector2(16, -26))
    _hwall(Vector2(-16, 14), Vector2(16, 14), [-0.7, 0.7])
    _hwall(Vector2(-16, -26), Vector2(-16, 14))
    _hwall(Vector2(16, -26), Vector2(16, 14))
    _hospital_detail()
    # Sekat ruangan
    for z in [6.0, -6.0, -10.0, -18.0]:
        _hwall(Vector2(-16, z), Vector2(-2, z))
        _hwall(Vector2(2, z), Vector2(16, z))
    for x in [-2.0, 2.0]:
        _hwall(Vector2(x, -6), Vector2(x, 6), [0.0])
        _hwall(Vector2(x, -18), Vector2(x, -10), [-14.0])
        _hwall(Vector2(x, -26), Vector2(x, -18), [-22.0])
    for entry in [[Vector3(-1.86, 2.35, 0), 90.0, "APOTEK"], [Vector3(1.86, 2.35, 0), -90.0, "U G D"],
            [Vector3(-1.86, 2.35, -14), 90.0, "BANGSAL"], [Vector3(1.86, 2.35, -14), -90.0, "R. OPERASI"],
            [Vector3(-1.86, 2.35, -22), 90.0, "GENSET"], [Vector3(1.86, 2.35, -22), -90.0, "KAMAR MAYAT"]]:
        _sign(entry[2], entry[0], entry[1])
    _sign("RUMAH SAKIT HARAPAN", Vector3(0, 3.6, 14.3), 0.0, Color(1.0, 0.45, 0.4))
    # Lampu
    for z in [2.0, -8.0, -16.0, -23.0]:
        _ceiling_lamp(Vector3(0, 0, z), Color(0.5, 0.75, 0.66), 7.0)
    for x in [-9.0, 9.0]:
        _ceiling_lamp(Vector3(x, 0, 10))
        _ceiling_lamp(Vector3(x, 0, 0))
        _ceiling_lamp(Vector3(x, 0, -8), Color(0.4, 0.6, 0.55), 7.0)
    _ceiling_lamp(Vector3(-9, 0, -14))
    _ceiling_lamp(Vector3(-9, 0, -22), Color(1.0, 0.7, 0.35))
    _ceiling_lamp(Vector3(9, 0, -22), Color(0.9, 0.18, 0.14), 9.0)
    # Lobi: meja resepsionis, bangku tunggu, kursi roda
    _table(Vector3(-6, 0, 9.6), 0, 3.2)
    box("green", Vector3(3.3, 0.8, 0.1), xf(Vector3(-6, 0.45, 10.02)))
    _cabinet(Vector3(-9.5, 0, 6.4), 0)
    for x in [5.0, 8.5, 12.0]:
        _bench(Vector3(x, 0, 8.2), 0)
        _bench(Vector3(x, 0, 11.4), 180)
    _wheelchair(Vector3(-12, 0, 11), 40)
    _wheelchair(Vector3(3.6, 0, 7.4), -70)
    _bed(Vector3(-14.6, 0, 9), 0)
    # Apotek dan arsip
    for x in [-14.0, -12.2, -10.4, -8.6]:
        _cabinet(Vector3(x, 0, -5.6), 0)
        _cabinet(Vector3(x, 0, 5.6), 180)
    _table(Vector3(-9, 0, 0.5), 90, 2.6)
    for z in [-2.5, 2.5]:
        _cabinet(Vector3(-15.6, 0, z), 90)
    _cabinet(Vector3(-5.0, 0, 5.6), 180)
    # UGD
    for x in [6.0, 10.0, 14.0]:
        _bed(Vector3(x, 0, -4.6), 0)
        _iv(Vector3(x + 0.8, 0, -5.2))
        box("green", Vector3(0.05, 1.7, 2.2), xf(Vector3(x + 1.7, 1.2, -4.6)))
    _bed(Vector3(6.0, 0, 4.6), 180)
    _bed(Vector3(9.5, 0, 4.6), 180, true)
    _wheelchair(Vector3(14.2, 0, 3.5), 200)
    _cabinet(Vector3(15.6, 0, 0.5), -90)
    # Bangsal
    for x in [-14.0, -9.0, -6.0]:
        _bed(Vector3(x, 0, -16.6), 0, x == -9.0)
        _iv(Vector3(x + 0.8, 0, -17.3))
        _bed(Vector3(x, 0, -11.4), 180)
    _wheelchair(Vector3(-4.5, 0, -16.5), 15)
    # Ruang operasi
    _operating(Vector3(8.0, 0, -14))
    _cabinet(Vector3(15.6, 0, -11.5), -90)
    _cabinet(Vector3(5.0, 0, -17.6), 0)
    # Ruang genset
    _barrels(Vector3(-14.2, 0, -24.8))
    _crates(Vector3(-13.6, 0, -19.6))
    _cabinet(Vector3(-5.0, 0, -25.6), 0)
    for i in 5:
        cyl("black", 0.05, 0.05, 6.0, xf(Vector3(-9, 2.6 + i * 0.1, -25.7 + i * 0.05), 0, Vector3(0, 0, 90)))
    # Kamar mayat
    _morgue_wall(Vector3(15.5, 0, -22))
    _bed(Vector3(5.5, 0, -24.2), 0, true)
    _bed(Vector3(8.0, 0, -24.2), 0, true)
    _bed(Vector3(6.5, 0, -19.6), 90, true)
    # Koridor: barang terbengkalai dan bercak darah
    _bed(Vector3(-1.3, 0, -3.5), 0)
    _wheelchair(Vector3(1.3, 0, -18.5), 150)
    _iv(Vector3(-1.5, 0, 4.5))
    _bed(Vector3(-13, 0, -8.0), 90, true)
    _bench(Vector3(11, 0, -6.5), 0)
    for spot in [Vector3(0.3, 0, 3), Vector3(-0.4, 0, -5), Vector3(0.5, 0, -12), Vector3(-0.2, 0, -19), Vector3(5, 0, -14), Vector3(9, 0, -21), Vector3(10, 0, 2), Vector3(-6, 0, -8)]:
        flat("blood", spot, rng.randf_range(1.2, 2.4))
    for n in 46:
        flat("litter", Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-25, 13)), rng.randf_range(0.6, 1.1))
    # Halaman: jalan, ambulans, pagar, lampu taman
    box("stone", Vector3(5.0, 0.04, 19.0), xf(Vector3(0, 0.02, 23.5)))
    _ambulance(Vector3(7.5, 0, 21))
    _bench(Vector3(-6, 0, 16), 0)
    for x in [-3.2, 3.2]:
        _lantern(Vector3(x, 0, 19))
        _lantern(Vector3(x, 0, 28))
    _fence(Vector3(-28, 0, 31), Vector3(-2.5, 0, 31))
    _fence(Vector3(2.5, 0, 31), Vector3(28, 0, 31))
    for x in [-26.0, -20.0, 20.0, 26.0]:
        for z in [-24.0, -12.0, 0.0, 12.0, 24.0]:
            _tree(Vector3(x + rng.randf_range(-2, 2), 0, z + rng.randf_range(-3, 3)))
    _rocks(60)
    _plants(900, "tuft", 0.25, 0.6, 2.8)
    _plants(140, "leaves", 0.6, 1.2, 4.0)
    return {"spawn": Vector3(0, 0.1, 24), "ghost": Vector3(0, 0, -23), "exit": Vector3(0, 0, 30), "kind": 0,
        "items": [Vector3(-6, 0, 11), Vector3(-13, 0, -3), Vector3(12, 0, 2), Vector3(-9, 0, -22), Vector3(12, 0, -22)]}

# ---------- objek misi ----------
func _flat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    if color.a < 1.0:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

func _piece(parent: Node3D, shape: Mesh, pos: Vector3, color: Color, size: Vector3 = Vector3.ONE) -> void:
    var item := MeshInstance3D.new()
    item.mesh = shape
    item.position = pos
    item.scale = size
    item.material_override = _flat(color)
    parent.add_child(item)

# Kejadian horor: pintu di dekat pemain terbuka sendiri.
func open_door(near_to: Vector3) -> void:
    for door in doors:
        if not door["open"] and door["center"].distance_to(near_to) < 14.0:
            _swing(door, true)
            return

# Benda misi. Anak pertama = cahaya penanda yang berdenyut.
func prop(data: Dictionary) -> Node3D:
    var g := Node3D.new()
    g.position = data["pos"]
    root.add_child(g)
    _piece(g, SphereMesh.new(), Vector3(0, 1.35, 0), Color(1.0, 0.8, 0.35, 0.75), Vector3.ONE * 0.12)
    if data["prop"] != "spot":
        _piece(g, BoxMesh.new(), Vector3(0, 0.3, 0), Color(0.1, 0.06, 0.035), Vector3(0.6, 0.6, 0.6))
    item_mesh(g, data)
    return g

func item_mesh(g: Node3D, data: Dictionary) -> void:
    var cube := BoxMesh.new()
    var round_mesh := CylinderMesh.new()
    round_mesh.height = 1.0
    round_mesh.top_radius = 0.5
    round_mesh.bottom_radius = 0.5
    var kind: String = data["prop"]
    match kind:
        "book":
            _piece(g, cube, Vector3(0, 0.66, 0), Color(0.35, 0.05, 0.05), Vector3(0.45, 0.12, 0.34))
            _piece(g, cube, Vector3(0.02, 0.66, 0), Color(0.75, 0.68, 0.5), Vector3(0.44, 0.08, 0.3))
        "paper":
            _piece(g, cube, Vector3(0, 0.62, 0), Color(0.72, 0.65, 0.48), Vector3(0.45, 0.02, 0.55))
        "key":
            _piece(g, round_mesh, Vector3(-0.13, 0.66, 0), Color(0.75, 0.55, 0.15), Vector3(0.2, 0.05, 0.2))
            _piece(g, cube, Vector3(0.1, 0.66, 0), Color(0.75, 0.55, 0.15), Vector3(0.3, 0.05, 0.06))
        "cloth":
            _piece(g, cube, Vector3(0, 0.66, 0), data["color"], Vector3(0.5, 0.1, 0.4))
        "offering":
            _piece(g, round_mesh, Vector3(0, 0.64, 0), Color(0.3, 0.19, 0.07), Vector3(0.8, 0.08, 0.8))
            for i in 7:
                var a := TAU * i / 7.0
                _piece(g, SphereMesh.new(), Vector3(cos(a) * 0.27, 0.73, sin(a) * 0.27), Color(0.8, 0.07, 0.1) if i % 2 == 0 else Color(0.85, 0.8, 0.62), Vector3.ONE * 0.12)
        "bell":
            _piece(g, round_mesh, Vector3(0, 0.78, 0), Color(0.6, 0.42, 0.14), Vector3(0.3, 0.3, 0.3))
            _piece(g, SphereMesh.new(), Vector3(0, 0.96, 0), Color(0.6, 0.42, 0.14), Vector3.ONE * 0.22)
        "fuel":
            _piece(g, cube, Vector3(0, 0.85, 0), Color(0.55, 0.06, 0.04), Vector3(0.36, 0.5, 0.22))
        "generator":
            _piece(g, cube, Vector3(0, 0.82, 0), Color(0.5, 0.35, 0.04), Vector3(0.9, 0.45, 0.55))
            _piece(g, round_mesh, Vector3(0.2, 1.12, 0), Color(0.08, 0.08, 0.09), Vector3(0.16, 0.25, 0.16))
        "ribbon":
            _piece(g, cube, Vector3(0, 0.9, 0), Color(0.12, 0.08, 0.05), Vector3(0.1, 1.2, 0.1))
            _piece(g, cube, Vector3(0.14, 1.05, 0), Color(0.95, 0.04, 0.06), Vector3(0.3, 0.14, 0.04))
        "flower":
            for i in 5:
                var a := TAU * i / 5.0
                _piece(g, SphereMesh.new(), Vector3(cos(a) * 0.1, 0.68, sin(a) * 0.1), Color(0.95, 0.9, 0.7), Vector3(0.14, 0.06, 0.14))
        "relic":
            _piece(g, cube, Vector3(0, 0.66, 0), Color(0.85, 0.65, 0.2), Vector3(0.45, 0.05, 0.06))
            _piece(g, SphereMesh.new(), Vector3(0.24, 0.66, 0), Color(0.8, 0.1, 0.2), Vector3.ONE * 0.13)

func gate(pos: Vector3) -> Node3D:
    var g := Node3D.new()
    g.position = pos
    root.add_child(g)
    for x in [-1.8, 1.8]:
        _piece(g, BoxMesh.new(), Vector3(x, 1.8, 0), Color(0.09, 0.06, 0.055), Vector3(0.7, 3.6, 0.7))
    _piece(g, BoxMesh.new(), Vector3(0, 3.8, 0), Color(0.12, 0.08, 0.07), Vector3(4.6, 0.4, 0.6))
    return g

func open_gate(g: Node3D) -> void:
    _piece(g, QuadMesh.new(), Vector3(0, 1.8, 0), Color(0.15, 1.0, 0.5, 0.45), Vector3(2.9, 3.4, 1))
