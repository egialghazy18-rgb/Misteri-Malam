extends RefCounted
# Membuat tiga map dari bentuk dasar + tekstur noise.

var root: Node3D
var rng := RandomNumberGenerator.new()
var mats := {}

func build(parent: Node3D, map_id: int) -> Dictionary:
    root = parent
    rng.seed = 1941 + map_id
    match map_id:
        1:
            return _forest()
        2:
            return _cemetery()
        _:
            return _village()

# ---------- material & bentuk ----------
func mat(color: Color, rough: bool = true, glow: float = 0.0) -> StandardMaterial3D:
    var key := "%s_%s_%s" % [color, rough, glow]
    if mats.has(key):
        return mats[key]
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.95
    if rough:
        var noise := FastNoiseLite.new()
        noise.frequency = 0.06
        noise.fractal_octaves = 4
        var tex := NoiseTexture2D.new()
        tex.width = 256
        tex.height = 256
        tex.seamless = true
        tex.noise = noise
        var ramp := Gradient.new()
        ramp.set_color(0, Color(0.45, 0.45, 0.45))
        ramp.set_color(1, Color(1.25, 1.25, 1.25))
        tex.color_ramp = ramp
        m.albedo_texture = tex
        m.uv1_triplanar = true
        m.uv1_scale = Vector3.ONE * 0.35
    if glow > 0.0:
        m.emission_enabled = true
        m.emission = color
        m.emission_energy_multiplier = glow
    mats[key] = m
    return m

func mesh(parent: Node3D, shape: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.mesh = shape
    item.position = pos
    item.rotation_degrees = rot
    item.material_override = material
    parent.add_child(item)
    return item

func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var shape := BoxMesh.new()
    shape.size = size
    return mesh(parent, shape, pos, mat(color), rot)

func cyl(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var shape := CylinderMesh.new()
    shape.top_radius = top
    shape.bottom_radius = bottom
    shape.height = height
    shape.radial_segments = 8
    shape.rings = 1
    return mesh(parent, shape, pos, mat(color), rot)

func ball(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
    var shape := SphereMesh.new()
    shape.radius = radius
    shape.height = radius * 1.7
    shape.radial_segments = 10
    shape.rings = 6
    return mesh(parent, shape, pos, material)

func solid(pos: Vector3, size: Vector3, yaw: float = 0.0) -> void:
    var body := StaticBody3D.new()
    var col := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    col.shape = shape
    body.add_child(col)
    body.position = pos
    body.rotation_degrees.y = yaw
    root.add_child(body)

func light(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
    var l := OmniLight3D.new()
    l.position = pos
    l.light_color = color
    l.light_energy = energy
    l.omni_range = reach
    parent.add_child(l)
    return l

func group(pos: Vector3, yaw: float = 0.0) -> Node3D:
    var g := Node3D.new()
    g.position = pos
    g.rotation_degrees.y = yaw
    root.add_child(g)
    return g

# ---------- dasar ----------
func _base(ground: Color, sky: Color, fog: Color, density: float) -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.34, 0.38, 0.55)
    env.ambient_light_energy = 0.6
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.fog_enabled = true
    env.fog_light_color = fog
    env.fog_density = density
    env.fog_sky_affect = 0.25
    var world := WorldEnvironment.new()
    world.environment = env
    root.add_child(world)
    var moon := DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-35, -25, 0)
    moon.light_color = Color(0.5, 0.6, 0.9)
    moon.light_energy = 0.55
    root.add_child(moon)
    var disc := StandardMaterial3D.new()
    disc.albedo_color = Color(0.9, 0.9, 0.82)
    disc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    disc.disable_fog = true
    ball(root, 3.0, Vector3(-18, 32, -75), disc)
    # Tanah dipotong per petak supaya lampu tidak hilang di HP.
    var tile := PlaneMesh.new()
    tile.size = Vector2(12, 12)
    for x in 6:
        for z in 6:
            mesh(root, tile, Vector3(-30 + x * 12, 0, -30 + z * 12), mat(ground))
    solid(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
    for side in [-1.0, 1.0]:
        solid(Vector3(34.0 * side, 2, 0), Vector3(1, 4, 70))
        solid(Vector3(0, 2, 34.0 * side), Vector3(70, 4, 1))
    for i in 90:
        var a := TAU * i / 90.0
        _tree(Vector3(cos(a) * rng.randf_range(35, 40), 0, sin(a) * rng.randf_range(35, 40)), false)

func _grass(amount: int, color: Color) -> void:
    var blade := PrismMesh.new()
    blade.size = Vector3(0.1, 0.45, 0.02)
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.mesh = blade
    multi.instance_count = amount
    for i in amount:
        var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.5))
        multi.set_instance_transform(i, Transform3D(basis, Vector3(rng.randf_range(-32, 32), 0.2, rng.randf_range(-32, 32))))
    var inst := MultiMeshInstance3D.new()
    inst.multimesh = multi
    inst.material_override = mat(color, false)
    root.add_child(inst)

func _tree(pos: Vector3, collide: bool = true) -> void:
    var g := group(pos, rng.randf() * 360.0)
    var h := rng.randf_range(3.5, 6.0)
    cyl(g, 0.16, 0.38, h, Vector3(0, h / 2, 0), Color(0.16, 0.1, 0.07))
    for i in 3:
        ball(g, rng.randf_range(0.9, 1.6), Vector3(rng.randf_range(-0.8, 0.8), h + rng.randf_range(-0.4, 0.8), rng.randf_range(-0.8, 0.8)), mat(Color(0.05, 0.13, 0.08)))
    if collide:
        solid(pos + Vector3(0, 1.5, 0), Vector3(0.7, 3, 0.7))

func _dead_tree(pos: Vector3) -> void:
    var g := group(pos, rng.randf() * 360.0)
    cyl(g, 0.12, 0.34, 3.6, Vector3(0, 1.8, 0), Color(0.2, 0.17, 0.15))
    for i in 4:
        var side := -1.0 if i % 2 == 0 else 1.0
        cyl(g, 0.02, 0.09, 1.7, Vector3(0.55 * side, 2.2 + i * 0.4, 0), Color(0.2, 0.17, 0.15), Vector3(0, 0, -50.0 * side))
    solid(pos + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6))

func _lantern(pos: Vector3, lit: bool = true) -> void:
    var g := group(pos)
    cyl(g, 0.05, 0.07, 1.9, Vector3(0, 0.95, 0), Color(0.18, 0.12, 0.07))
    mesh(g, BoxMesh.new(), Vector3(0, 2.0, 0), mat(Color(1.0, 0.55, 0.18), false, 2.0)).scale = Vector3(0.22, 0.3, 0.22)
    if lit:
        light(g, Vector3(0, 2.1, 0), Color(1.0, 0.55, 0.22), 1.3, 7.0)

func _house(pos: Vector3, yaw: float, warm: bool) -> void:
    var g := group(pos, yaw)
    var wood := Color(0.27, 0.17, 0.1)
    var dark := Color(0.09, 0.06, 0.04)
    for x in [-2.3, 0.0, 2.3]:
        for z in [-1.7, 1.7]:
            box(g, Vector3(0.25, 0.6, 0.25), Vector3(x, 0.3, z), dark)
    box(g, Vector3(5.4, 0.2, 4.6), Vector3(0, 0.65, 0), dark)
    box(g, Vector3(5, 2.4, 3.8), Vector3(0, 1.95, 0), wood)
    for i in 11:
        box(g, Vector3(0.06, 2.4, 0.04), Vector3(-2.4 + i * 0.48, 1.95, 1.92), dark)
    var roof := PrismMesh.new()
    roof.size = Vector3(5.0, 1.7, 6.0)
    mesh(g, roof, Vector3(0, 3.95, 0), mat(Color(0.14, 0.08, 0.06)), Vector3(0, 90, 0))
    box(g, Vector3(1.1, 1.8, 0.1), Vector3(0.5, 1.65, 1.95), dark)
    for x in [-1.4, 1.8]:
        var glass: Material = mat(Color(1.0, 0.55, 0.16), false, 1.6) if warm else mat(Color(0.02, 0.02, 0.03), false)
        mesh(g, BoxMesh.new(), Vector3(x, 2.1, 1.96), glass).scale = Vector3(0.8, 0.75, 0.06)
        box(g, Vector3(0.05, 0.8, 0.04), Vector3(x, 2.1, 2.01), dark)
        box(g, Vector3(0.85, 0.05, 0.04), Vector3(x, 2.1, 2.01), dark)
    if warm:
        light(g, Vector3(0, 2.0, 2.8), Color(1.0, 0.5, 0.2), 0.9, 6.0)
    solid(pos + Vector3(0, 1.9, 0), Vector3(5.2, 3.8, 4.0), yaw)

func _fence(from: Vector3, to: Vector3) -> void:
    var dir := to - from
    var count := int(dir.length() / 0.8)
    var yaw := rad_to_deg(atan2(-dir.z, dir.x))
    for i in count + 1:
        box(root, Vector3(0.12, rng.randf_range(0.8, 1.15), 0.12), from + dir * (float(i) / maxi(count, 1)) + Vector3(0, 0.5, 0), Color(0.22, 0.15, 0.09))
    box(root, Vector3(dir.length(), 0.1, 0.07), from + dir * 0.5 + Vector3(0, 0.7, 0), Color(0.18, 0.12, 0.08), Vector3(0, yaw, 0))
    solid(from + dir * 0.5 + Vector3(0, 0.6, 0), Vector3(dir.length(), 1.2, 0.2), yaw)

func _well(pos: Vector3) -> void:
    var g := group(pos)
    cyl(g, 1.0, 1.1, 0.9, Vector3(0, 0.45, 0), Color(0.3, 0.3, 0.29))
    cyl(g, 0.75, 0.75, 0.05, Vector3(0, 0.92, 0), Color(0.01, 0.01, 0.015))
    for x in [-0.9, 0.9]:
        box(g, Vector3(0.14, 2.2, 0.14), Vector3(x, 1.1, 0), Color(0.2, 0.13, 0.08))
    box(g, Vector3(2.2, 0.14, 0.9), Vector3(0, 2.25, 0), Color(0.12, 0.07, 0.05))
    solid(pos + Vector3(0, 0.5, 0), Vector3(2, 1, 2))

# ---------- map ----------
func _village() -> Dictionary:
    _base(Color(0.14, 0.16, 0.11), Color(0.02, 0.028, 0.06), Color(0.09, 0.12, 0.2), 0.022)
    _grass(2200, Color(0.14, 0.2, 0.11))
    box(root, Vector3(4.5, 0.04, 60), Vector3(0, 0.02, 0), Color(0.28, 0.22, 0.16))
    box(root, Vector3(44, 0.04, 3.5), Vector3(0, 0.025, -8), Color(0.27, 0.21, 0.15))
    var i := 0
    for z in [14.0, 3.0, -17.0]:
        _house(Vector3(-9, 0, z), 90, i % 2 == 0)
        _house(Vector3(9, 0, z - 2), -90, i % 2 == 1)
        i += 1
    _house(Vector3(-20, 0, -12), 0, true)
    _house(Vector3(20, 0, -12), 0, false)
    for z in [20.0, 8.0, -4.0, -20.0]:
        _lantern(Vector3(2.8 if int(z) % 8 == 4 else -2.8, 0, z))
    _fence(Vector3(-4, 0, 24), Vector3(-4, 0, 18))
    _fence(Vector3(4, 0, 24), Vector3(4, 0, 18))
    _fence(Vector3(-24, 0, 6), Vector3(-15, 0, 6))
    _well(Vector3(15, 0, 8))
    for n in 40:
        var p := Vector3(rng.randf_range(15, 30) * (-1.0 if n % 2 == 0 else 1.0), 0, rng.randf_range(-30, 30))
        if p.distance_to(Vector3(15, 0, 8)) > 3.0 and absf(p.z + 8.0) > 5.0 and absf(p.z + 12.0) > 4.0:
            _tree(p)
    return {"spawn": Vector3(0, 0.1, 24), "ghost": Vector3(0, 0, -22), "exit": Vector3(0, 0, -30),
        "items": [Vector3(15, 0, 11), Vector3(-19, 0, -6), Vector3(20, 0, -5), Vector3(0, 0, -15), Vector3(-17, 0, 14)]}

func _forest() -> Dictionary:
    _base(Color(0.09, 0.13, 0.08), Color(0.015, 0.03, 0.028), Color(0.08, 0.14, 0.12), 0.05)
    _grass(3500, Color(0.1, 0.22, 0.12))
    var items := [Vector3(-22, 0, 14), Vector3(21, 0, 18), Vector3(-18, 0, -16), Vector3(23, 0, -12), Vector3(2, 0, -5)]
    var clear := items.duplicate()
    clear.append_array([Vector3(0, 0, 26), Vector3(0, 0, -29)])
    for x in range(-30, 31, 6):
        for z in range(-30, 31, 6):
            var p := Vector3(x + rng.randf_range(-2.2, 2.2), 0, z + rng.randf_range(-2.2, 2.2))
            var open_spot := absf(p.x) > 2.5
            for c in clear:
                if p.distance_to(c) < 3.5:
                    open_spot = false
            if open_spot:
                if rng.randf() < 0.2:
                    _dead_tree(p)
                else:
                    _tree(p)
    box(root, Vector3(2.4, 0.04, 58), Vector3(0, 0.02, -2), Color(0.2, 0.17, 0.12))
    for i in 25:
        var p := Vector3(rng.randf_range(-28, 28), 0.25, rng.randf_range(-28, 28))
        ball(root, rng.randf_range(0.3, 0.9), p, mat(Color(0.2, 0.23, 0.2)))
    _house(Vector3(-11, 0, 2), 90, true)
    for p in items:
        _lantern(p + Vector3(1.4, 0, 0))
    return {"spawn": Vector3(0, 0.1, 26), "ghost": Vector3(8, 0, -22), "exit": Vector3(0, 0, -29), "items": items}

func _grave(pos: Vector3) -> void:
    var g := group(pos, rng.randf_range(-12, 12))
    var stone := Color(0.34, 0.35, 0.34)
    box(g, Vector3(0.8, 0.2, 1.9), Vector3(0, 0.1, 0), Color(0.16, 0.11, 0.08))
    box(g, Vector3(0.6, rng.randf_range(0.6, 1.0), 0.14), Vector3(0, 0.45, -0.9), stone, Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-8, 8)))
    box(g, Vector3(0.25, 0.4, 0.12), Vector3(0, 0.25, 0.9), stone)
    solid(pos + Vector3(0, 0.4, -0.9), Vector3(0.7, 0.8, 0.3))

func _cemetery() -> Dictionary:
    _base(Color(0.15, 0.13, 0.11), Color(0.045, 0.012, 0.025), Color(0.17, 0.07, 0.1), 0.032)
    _grass(1400, Color(0.2, 0.19, 0.12))
    box(root, Vector3(4, 0.04, 60), Vector3(0, 0.02, 0), Color(0.24, 0.21, 0.19))
    for x in [-20, -15, -10, -5, 5, 10, 15, 20]:
        for z in [-20, -13, -6, 8, 15]:
            if rng.randf() < 0.85:
                _grave(Vector3(x + rng.randf_range(-0.8, 0.8), 0, z + rng.randf_range(-0.8, 0.8)))
    for i in 22:
        var side := -1.0 if i % 2 == 0 else 1.0
        _dead_tree(Vector3(side * rng.randf_range(23, 30), 0, rng.randf_range(-30, 30)))
    for side in [-1.0, 1.0]:
        _fence(Vector3(3.0 * side, 0, 22), Vector3(26.0 * side, 0, 22))
    # Cungkup keramat di tengah
    var g := group(Vector3(0, 0, 0))
    for x in [-3.0, 3.0]:
        for z in [-2.5, 2.5]:
            box(g, Vector3(0.3, 3.0, 0.3), Vector3(x, 1.5, z), Color(0.2, 0.12, 0.08))
            solid(Vector3(x, 1.5, z), Vector3(0.4, 3, 0.4))
    var roof := PrismMesh.new()
    roof.size = Vector3(7.2, 1.8, 6.2)
    mesh(g, roof, Vector3(0, 3.9, 0), mat(Color(0.1, 0.06, 0.05)))
    for z in [18.0, -10.0, -24.0]:
        _lantern(Vector3(2.6, 0, z))
    _well(Vector3(-24, 0, 2))
    return {"spawn": Vector3(0, 0.1, 28), "ghost": Vector3(0, 0, -24), "exit": Vector3(0, 0, -30),
        "items": [Vector3(0, 0, 0), Vector3(-17.5, 0, -17), Vector3(17.5, 0, -17), Vector3(-17.5, 0, 12), Vector3(17.5, 0, 2)]}

# ---------- objek misi ----------
func offering(pos: Vector3) -> Node3D:
    var g := group(pos)
    cyl(g, 0.45, 0.3, 0.12, Vector3(0, 0.45, 0), Color(0.45, 0.3, 0.12))
    cyl(g, 0.2, 0.28, 0.4, Vector3(0, 0.2, 0), Color(0.2, 0.13, 0.08))
    for i in 7:
        var a := TAU * i / 7.0
        var color := Color(0.9, 0.12, 0.15) if i % 2 == 0 else Color(0.95, 0.9, 0.75)
        ball(g, 0.08, Vector3(cos(a) * 0.3, 0.55, sin(a) * 0.3), mat(color, false, 0.7))
    cyl(g, 0.03, 0.03, 0.25, Vector3(0, 0.65, 0), Color(0.9, 0.85, 0.7))
    mesh(g, SphereMesh.new(), Vector3(0, 0.83, 0), mat(Color(1.0, 0.6, 0.1), false, 3.0)).scale = Vector3(0.08, 0.14, 0.08)
    light(g, Vector3(0, 1.1, 0), Color(1.0, 0.6, 0.2), 1.2, 4.5)
    return g

func gate(pos: Vector3) -> Node3D:
    var g := group(pos)
    for x in [-1.8, 1.8]:
        box(g, Vector3(0.7, 3.6, 0.7), Vector3(x, 1.8, 0), Color(0.3, 0.2, 0.17))
        box(g, Vector3(0.9, 0.3, 0.9), Vector3(x, 3.7, 0), Color(0.2, 0.13, 0.11))
    box(g, Vector3(4.6, 0.35, 0.5), Vector3(0, 4.0, 0), Color(0.2, 0.13, 0.11))
    return g
