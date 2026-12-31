extends Node3D
# Hantu buatan sendiri (tools/make_ghosts.py). Bersendi, jadi benar-benar melangkah.
# Menghadap ke -Z. Langkah mengikuti jarak tempuh supaya kaki tidak meluncur.

const FILES := ["kunti", "merangkak", "pocong"]
static var cache := {}

var kind := 0
var phase := 0.0
var time := 0.0
var body: Node3D
var head: Node3D
var limbs := {}
var cloth: ShaderMaterial
var hair: ShaderMaterial
var skin: ShaderMaterial
var gait := 0.0

static func _text(f: FileAccess) -> String:
    return f.get_buffer(f.get_32()).get_string_from_utf8()

static func _vectors(f: FileAccess, count: int) -> PackedVector3Array:
    var raw := f.get_buffer(count * 12).to_float32_array()
    var out := PackedVector3Array()
    out.resize(count)
    for i in count:
        out[i] = Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
    return out

static func _load(file: String) -> Array:
    if cache.has(file):
        return cache[file]
    var f := FileAccess.open("res://assets/models/%s.ghost" % file, FileAccess.READ)
    assert(f != null)
    var list: Array = []
    for part in f.get_32():
        var label := _text(f)
        var parent := _text(f)
        var pivot := Vector3(f.get_float(), f.get_float(), f.get_float())
        var count := f.get_32()
        var index_count := f.get_32()
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = _vectors(f, count)
        arrays[Mesh.ARRAY_NORMAL] = _vectors(f, count)
        var raw := f.get_buffer(count * 16).to_float32_array()
        var colors := PackedColorArray()
        colors.resize(count)
        for i in count:
            colors[i] = Color(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3])
        arrays[Mesh.ARRAY_COLOR] = colors
        arrays[Mesh.ARRAY_INDEX] = f.get_buffer(index_count * 4).to_int32_array()
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        list.append([label, parent, pivot, mesh])
    cache[file] = list
    return list

func _material(sway: float, step_amount: float) -> ShaderMaterial:
    var m := ShaderMaterial.new()
    m.shader = load("res://shaders/ghost_mesh.gdshader")
    m.set_shader_parameter("sway", sway)
    m.set_shader_parameter("step_amount", step_amount)
    return m

func build(ghost_kind: int) -> void:
    kind = ghost_kind
    # Goyang gaun HANYA untuk badan; tangan dan kaki tidak boleh ikut ditarik.
    cloth = _material(0.0, 0.22 if kind == 0 else 0.0)
    skin = _material(0.0, 0.0)
    hair = _material(1.0, 0.0)
    var nodes := {}
    for part in _load(FILES[kind]):
        var node := Node3D.new()
        node.position = part[2]
        var parent: Node3D = nodes[part[1]] if part[1] != "" else self
        parent.add_child(node)
        var item := MeshInstance3D.new()
        item.mesh = part[3]
        item.material_override = hair if part[0] == "head" else (cloth if part[0] == "body" else skin)
        item.extra_cull_margin = 1.0
        node.add_child(item)
        nodes[part[0]] = node
    body = nodes["body"]
    head = nodes["head"]
    nodes.erase("body")
    nodes.erase("head")
    limbs = nodes

func _rot(key: String, value: Vector3, weight: float) -> void:
    var node: Node3D = limbs[key]
    node.rotation = node.rotation.lerp(value, weight)

# travelled = meter yang ditempuh frame ini.
func animate(delta: float, travelled: float, frozen: bool = false) -> void:
    if frozen:
        return
    time += delta
    var target := clampf(travelled / maxf(delta, 0.001) / 1.6, 0.0, 1.0)
    # Mulai dan berhenti melangkah secara halus.
    gait = lerpf(gait, target, minf(delta * 5.0, 1.0))
    var stride_length: float = [1.7, 1.15, 1.15][kind]
    phase = fmod(phase + travelled / stride_length * TAU, TAU * 64.0)
    var blend := minf(delta * 12.0, 1.0)
    cloth.set_shader_parameter("phase", phase)
    cloth.set_shader_parameter("walk", gait)
    var jerk := 0.0
    if sin(time * 1.7) > 0.93:
        jerk = sin(time * 26.0) * 0.14
    head.rotation.z = lerp_angle(head.rotation.z, 0.2 + sin(time * 0.7) * 0.18 - sin(phase - 0.8) * 0.09 * gait + jerk, blend)
    head.rotation.y = lerp_angle(head.rotation.y, -sin(phase) * 0.12 * gait + jerk * 0.5, blend)
    head.rotation.x = lerp_angle(head.rotation.x, -cos(phase * 2.0 - 0.7) * 0.06 * gait + 0.1 * gait, blend)
    if kind == 0:
        for side in [-1.0, 1.0]:
            var key := "l" if side < 0 else "r"
            var p := phase + (0.0 if side < 0 else PI)
            var swing := maxf(cos(p), 0.0)
            _rot("hip_" + key, Vector3(sin(p) * 0.42 * gait + 0.05 * gait, 0, 0), blend)
            # Lutut menekuk saat kaki diayun, lurus saat menapak.
            _rot("knee_" + key, Vector3(-(swing * swing * 0.85 + 0.06) * gait, 0, 0), blend)
            # Lengan terulur, mengayun berlawanan dengan kaki; siku menyusul belakangan.
            var breath := sin(time * 1.6 + side) * 0.05
            _rot("arm_" + key, Vector3((0.7 if side > 0 else 0.45) * gait - sin(p) * 0.22 * gait + breath, 0, (0.09 + sin(time * 1.1) * 0.03) * side), blend)
            _rot("elbow_" + key, Vector3(0.12 + 0.3 * gait - sin(p - 0.9) * 0.2 * gait + breath, 0, 0), blend)
        body.position.y = (cos(phase * 2.0) * 0.022 - 0.01) * gait + sin(time * 1.8) * 0.008
        body.position.x = sin(phase) * 0.035 * gait
        body.rotation = Vector3(-0.13 * gait + sin(phase * 2.0) * 0.025 * gait, sin(phase) * 0.11 * gait, -sin(phase) * 0.05 * gait + sin(time * 0.9) * 0.02)
    elif kind == 1:
        for side in [-1.0, 1.0]:
            var key := "l" if side < 0 else "r"
            var p := phase + (0.0 if side < 0 else PI)
            # Gaya merangkak: tangan kiri bersama kaki kanan.
            var lift := maxf(cos(p), 0.0)
            var reach := sin(p)
            _rot("arm_" + key, Vector3(reach * 0.45 * gait, 0, lift * lift * 0.35 * side * gait), blend)
            _rot("elbow_" + key, Vector3((-lift * 0.35 + sin(p - 0.7) * 0.12) * gait, 0, -lift * 0.25 * side * gait), blend)
            var back := maxf(-cos(p), 0.0)
            _rot("hip_" + key, Vector3(-reach * 0.4 * gait, 0, back * back * 0.3 * side * gait), blend)
            _rot("knee_" + key, Vector3((back * 0.45 - sin(p - 0.7) * 0.1) * gait, 0, 0), blend)
        head.rotation.z += sin(time * 0.43) * 0.04
        body.position.y = cos(phase * 2.0) * 0.035 * gait + sin(time * 2.4) * 0.012
        body.position.x = sin(phase) * 0.05 * gait
        body.rotation = Vector3(sin(phase * 2.0) * 0.04 * gait, sin(phase) * 0.17 * gait, -sin(phase) * 0.08 * gait)
    else:
        body.rotation = Vector3(0, sin(time * 1.3) * 0.05, sin(time * 2.6) * 0.05)
