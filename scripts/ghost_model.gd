extends Node3D
# Model hantu 3D bersendi: benar-benar melangkah, bukan gambar digoyang.
# Menghadap ke -Z. Langkah mengikuti jarak tempuh supaya kaki tidak meluncur.

const Textures := preload("res://scripts/textures.gd")

var kind := 0
var phase := 0.0
var time := 0.0
var body: Node3D
var head: Node3D
var limbs := {}
var cloth: ShaderMaterial
var hair: ShaderMaterial
var rng := RandomNumberGenerator.new()

func _material(color: Color, texture: String = "", sway: float = 0.0, step_amount: float = 0.0) -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = load("res://shaders/ghost_mesh.gdshader")
    m.set_shader_parameter("tint", color)
    if texture != "":
        m.set_shader_parameter("tex", Textures.get_texture("res://assets/tex/%s.png" % texture))
    m.set_shader_parameter("sway", sway)
    m.set_shader_parameter("step_amount", step_amount)
    return m

func _node(parent: Node3D, pos: Vector3) -> Node3D:
    var n := Node3D.new()
    n.position = pos
    parent.add_child(n)
    return n

func _mesh(parent: Node3D, shape: Mesh, pos: Vector3, material: Material, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.mesh = shape
    item.position = pos
    item.scale = size
    item.material_override = material
    item.extra_cull_margin = 1.0
    parent.add_child(item)
    return item

func _ball(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
    var s := SphereMesh.new()
    s.radius = 0.5
    s.height = 1.0
    s.radial_segments = 14
    s.rings = 8
    _mesh(parent, s, pos, material, size)

# Tulang: silinder dari sendi ke arah "to".
func _bone(parent: Node3D, to: Vector3, r0: float, r1: float, material: Material) -> void:
    var c := CylinderMesh.new()
    c.top_radius = r1
    c.bottom_radius = r0
    c.height = to.length()
    c.radial_segments = 9
    var item := _mesh(parent, c, to * 0.5, material)
    var up := to.normalized()
    var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
    item.basis = Basis(side, up, side.cross(up))

# Bentuk putar (kain): profile = [Vector2(jari-jari, tinggi)], ragged = tepi bawah sobek.
func _lathe(parent: Node3D, profile: Array, material: Material, ragged: float = 0.0, depth: float = 0.75) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segments := 22
    var tear: Array = []
    for i in segments:
        tear.append(rng.randf_range(-ragged, ragged))
    for row in profile.size() - 1:
        for i in segments:
            for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
                var ring: Vector2 = profile[row + corner.y]
                var column: int = (i + corner.x) % segments
                var a := TAU * column / segments
                var wrinkle := 1.0 + sin(a * 7.0 + ring.y * 9.0) * 0.06
                var y := ring.y
                if row + corner.y == 0:
                    y += tear[column]
                st.set_uv(Vector2(float(i + corner.x) / segments * 3.0, ring.y * 2.0))
                st.add_vertex(Vector3(cos(a) * ring.x * wrinkle, y, sin(a) * ring.x * wrinkle * depth))
    st.generate_normals()
    _mesh(parent, st.commit(), Vector3.ZERO, material)

# Helai rambut berupa pita yang meruncing.
func _strands(parent: Node3D, count: int, length: float, front_gap: float) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for n in count:
        var a := TAU * n / count + rng.randf_range(-0.05, 0.05)
        var out := Vector3(cos(a), 0, sin(a))
        var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.016, 0.03)
        var long := length * rng.randf_range(0.75, 1.1)
        if out.z < -0.85 and absf(out.x) < front_gap:
            long *= 0.12
        var points: Array = [Vector3(0, 0.17, 0), out * 0.15 + Vector3(0, 0.09, 0),
            out * 0.185 + Vector3(0, -0.12, 0), out * 0.21 + Vector3(0, -long * 0.6, 0),
            out * rng.randf_range(0.17, 0.27) + Vector3(0, -long, 0)]
        for i in points.size() - 1:
            var w0 := 1.0 - i * 0.18
            var w1 := 1.0 - (i + 1) * 0.18
            var quad := [points[i] - side * w0, points[i] + side * w0, points[i + 1] + side * w1, points[i + 1] - side * w1]
            var v0 := i / 4.0
            var v1 := (i + 1) / 4.0
            var vs := [v0, v0, v1, v1]
            for k in [0, 1, 2, 0, 2, 3]:
                st.set_uv(Vector2(0, vs[k]))
                st.set_normal(out)
                st.add_vertex(quad[k])
    _mesh(parent, st.commit(), Vector3.ZERO, hair)

func build(ghost_kind: int) -> void:
    kind = ghost_kind
    rng.seed = 7 + kind
    body = _node(self, Vector3.ZERO)
    hair = _material(Color(0.02, 0.015, 0.025), "", 1.0)
    var skin := _material(Color(0.5, 0.56, 0.55))
    var black := _material(Color(0.004, 0.003, 0.004))
    var red := _material(Color(0.5, 0.01, 0.02))
    var eye := _material(Color(1.0, 0.1, 0.05))
    eye.set_shader_parameter("glow", 1.0)
    match kind:
        0:
            _build_woman(skin, red)
        1:
            _build_crawler(skin, black)
        _:
            _build_pocong(black, eye)

func _build_woman(skin: Material, red: Material) -> void:
    cloth = _material(Color(0.86, 0.87, 0.85), "cloth", 0.0, 0.2)
    var sleeve := _material(Color(0.82, 0.83, 0.82), "cloth")
    _lathe(body, [Vector2(0.36, 0.34), Vector2(0.3, 0.6), Vector2(0.22, 0.95), Vector2(0.18, 1.12), Vector2(0.23, 1.38), Vector2(0.22, 1.48), Vector2(0.07, 1.56)], cloth, 0.09)
    for side in [-1.0, 1.0]:
        var hip := _node(body, Vector3(0.11 * side, 0.9, 0))
        _bone(hip, Vector3(0, -0.42, 0), 0.085, 0.06, skin)
        var knee := _node(hip, Vector3(0, -0.42, 0))
        _bone(knee, Vector3(0, -0.43, 0), 0.06, 0.04, skin)
        _ball(knee, Vector3(0, -0.45, -0.06), Vector3(0.11, 0.08, 0.24), skin)
        var shoulder := _node(body, Vector3(0.24 * side, 1.43, 0))
        _bone(shoulder, Vector3(0.05 * side, -0.34, 0), 0.085, 0.075, sleeve)
        var elbow := _node(shoulder, Vector3(0.05 * side, -0.34, 0))
        _bone(elbow, Vector3(0, -0.32, 0), 0.08, 0.095, sleeve)
        _ball(elbow, Vector3(0, -0.37, 0), Vector3(0.08, 0.12, 0.05), skin)
        for f in 4:
            var finger := _node(elbow, Vector3((f - 1.5) * 0.022, -0.41, 0))
            _bone(finger, Vector3((f - 1.5) * 0.008, -0.11, -0.02), 0.011, 0.004, skin)
        var key := "l" if side < 0 else "r"
        limbs["hip_" + key] = hip
        limbs["knee_" + key] = knee
        limbs["arm_" + key] = shoulder
        limbs["elbow_" + key] = elbow
    head = _node(body, Vector3(0, 1.7, -0.02))
    _ball(head, Vector3.ZERO, Vector3(0.27, 0.33, 0.27), skin)
    _ball(head, Vector3(0, -0.09, -0.125), Vector3(0.09, 0.022, 0.03), red)
    _ball(head, Vector3(0, 0.05, 0.02), Vector3(0.34, 0.28, 0.33), hair)
    _strands(head, 90, 0.85, 0.22)

func _build_crawler(skin: Material, black: Material) -> void:
    cloth = _material(Color(0.6, 0.72, 0.9), "cloth")
    var torso := _node(body, Vector3(0, 0.62, 0))
    torso.rotation.x = -1.35
    _lathe(torso, [Vector2(0.14, -0.45), Vector2(0.16, -0.1), Vector2(0.25, 0.22), Vector2(0.2, 0.38), Vector2(0.06, 0.46)], cloth, 0.03)
    for side in [-1.0, 1.0]:
        var key := "l" if side < 0 else "r"
        var shoulder := _node(body, Vector3(0.22 * side, 0.7, -0.3))
        _bone(shoulder, Vector3(0.36 * side, -0.14, -0.02), 0.09, 0.07, cloth)
        var elbow := _node(shoulder, Vector3(0.36 * side, -0.14, -0.02))
        _bone(elbow, Vector3(0.05 * side, -0.52, -0.2), 0.05, 0.03, skin)
        for f in 4:
            var finger := _node(elbow, Vector3(0.05 * side, -0.52, -0.2))
            _bone(finger, Vector3((f - 1.5) * 0.05, -0.02, -0.13), 0.018, 0.004, skin)
        var hip := _node(body, Vector3(0.14 * side, 0.55, 0.38))
        _bone(hip, Vector3(0.25 * side, 0.08, 0.2), 0.09, 0.06, black)
        var knee := _node(hip, Vector3(0.25 * side, 0.08, 0.2))
        _bone(knee, Vector3(0.05 * side, -0.6, 0.16), 0.05, 0.035, skin)
        limbs["arm_" + key] = shoulder
        limbs["elbow_" + key] = elbow
        limbs["hip_" + key] = hip
        limbs["knee_" + key] = knee
    head = _node(body, Vector3(0, 0.82, -0.5))
    _ball(head, Vector3.ZERO, Vector3(0.27, 0.3, 0.27), skin)
    _ball(head, Vector3(0, 0.04, 0.01), Vector3(0.34, 0.3, 0.33), hair)
    _strands(head, 130, 0.8, 0.0)

func _build_pocong(black: Material, eye: Material) -> void:
    cloth = _material(Color(0.56, 0.54, 0.48), "cloth")
    var rope := _material(Color(0.36, 0.33, 0.27), "cloth")
    _lathe(body, [Vector2(0.05, 0.02), Vector2(0.14, 0.12), Vector2(0.17, 0.45), Vector2(0.22, 0.85), Vector2(0.23, 1.0), Vector2(0.31, 1.35), Vector2(0.28, 1.5), Vector2(0.12, 1.6)], cloth, 0.0, 0.78)
    for band in [Vector2(0.15, 0.16), Vector2(0.235, 0.92), Vector2(0.13, 1.6)]:
        var ring := TorusMesh.new()
        ring.inner_radius = band.x - 0.025
        ring.outer_radius = band.x + 0.02
        _mesh(body, ring, Vector3(0, band.y, 0), rope, Vector3(1, 1, 0.8))
    head = _node(body, Vector3(0, 1.76, 0))
    _ball(head, Vector3.ZERO, Vector3(0.36, 0.42, 0.34), cloth)
    _ball(head, Vector3(0, -0.01, -0.13), Vector3(0.21, 0.29, 0.1), black)
    for x in [-0.045, 0.045]:
        _ball(head, Vector3(x, 0.03, -0.185), Vector3(0.022, 0.014, 0.01), eye)
    var hood := TorusMesh.new()
    hood.inner_radius = 0.105
    hood.outer_radius = 0.15
    _mesh(head, hood, Vector3(0, -0.005, -0.15), cloth, Vector3(0.9, 1, 1.25)).rotation.x = PI / 2
    var neck := _node(head, Vector3(0, 0.2, 0))
    _ball(neck, Vector3.ZERO, Vector3(0.13, 0.09, 0.13), rope)
    _lathe(neck, [Vector2(0.04, 0.02), Vector2(0.2, 0.2), Vector2(0.23, 0.26)], cloth, 0.05, 0.6)

func _rot(key: String, value: Vector3, weight: float) -> void:
    var node: Node3D = limbs[key]
    node.rotation = node.rotation.lerp(value, weight)

# travelled = meter yang ditempuh frame ini.
func animate(delta: float, travelled: float, frozen: bool = false) -> void:
    if frozen:
        return
    time += delta
    var moving := clampf(travelled / maxf(delta, 0.001) / 1.5, 0.0, 1.0)
    phase += travelled / (0.9 if kind == 1 else 1.15) * TAU
    var blend := minf(delta * 14.0, 1.0)
    var twitch := sin(time * 41.0) * 0.1 if sin(time * 1.7) > 0.9 else 0.0
    cloth.set_shader_parameter("phase", phase)
    cloth.set_shader_parameter("walk", moving)
    head.rotation.z = sin(time * 0.9) * 0.18 + twitch
    if kind == 0:
        for side in [-1.0, 1.0]:
            var key := "l" if side < 0 else "r"
            var p := phase + (0.0 if side < 0 else PI)
            _rot("hip_" + key, Vector3(sin(p) * 0.55 * moving, 0, 0), blend)
            # Lutut menekuk saat kaki diayun ke depan.
            _rot("knee_" + key, Vector3(-maxf(cos(p), 0.0) * 0.9 * moving, 0, 0), blend)
            _rot("arm_" + key, Vector3(-sin(p) * 0.35 * moving + 0.06 * sin(time * 1.6), 0, 0.08 * side), blend)
            _rot("elbow_" + key, Vector3(0.15 + maxf(-sin(p), 0.0) * 0.4 * moving, 0, 0), blend)
        body.position.y = absf(cos(phase)) * 0.05 * moving + sin(time * 1.8) * 0.008
        body.rotation = Vector3(-0.09 * moving, sin(phase) * 0.07 * moving, sin(phase) * 0.04 * moving)
    elif kind == 1:
        for side in [-1.0, 1.0]:
            var key := "l" if side < 0 else "r"
            var p := phase + (0.0 if side < 0 else PI)
            # Gaya merangkak: tangan kiri bersama kaki kanan.
            var lift := maxf(cos(p), 0.0) * moving
            _rot("arm_" + key, Vector3(sin(p) * 0.55 * moving, 0, lift * 0.45 * side), blend)
            _rot("elbow_" + key, Vector3(-lift * 0.3, 0, -lift * 0.3 * side), blend)
            _rot("hip_" + key, Vector3(-sin(p) * 0.45 * moving, 0, maxf(-cos(p), 0.0) * 0.3 * side * moving), blend)
            _rot("knee_" + key, Vector3(maxf(-cos(p), 0.0) * 0.5 * moving, 0, 0), blend)
        body.position.y = absf(sin(phase)) * 0.06 * moving + sin(time * 2.4) * 0.012
        body.rotation = Vector3(0, sin(phase) * 0.14 * moving, sin(phase) * 0.09 * moving)
    else:
        body.rotation = Vector3(-0.12 * moving, 0, sin(time * 2.6) * 0.07)
