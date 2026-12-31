extends CharacterBody3D

signal caught

const Textures := preload("res://scripts/textures.gd")
const Model := preload("res://scripts/ghost_model.gd")
const KINDS := ["kunti", "merangkak", "pocong"]

var active := false
var hunting := false
var aggression := 0.0
var player: CharacterBody3D
var speed := 2.4
var kind := 0
var time := 0.0
var texture: Texture2D
var home := Vector3.ZERO
var stun := 0.0
var jump_timer := 10.0
var model: Node3D
var facing := 0.0
var builder
var route := PackedVector2Array()
var route_timer := 0.0
var stuck := 0.0
var flow := Vector3.ZERO

func setup(target: CharacterBody3D, start: Vector3, difficulty: int, ghost_kind: int, map: RefCounted) -> void:
    player = target
    builder = map
    kind = ghost_kind
    home = start
    speed = [1.9, 2.4, 3.0][difficulty]
    global_position = start
    texture = Textures.get_texture("res://assets/ghosts/%s.png" % KINDS[kind])
    model = Model.new()
    add_child(model)
    model.build(kind)

func wake_up() -> void:
    if not active:
        active = true
        stun = 6.0

func seen() -> bool:
    var forward: Vector3 = -player.camera.global_transform.basis.z
    var to_ghost := global_position - player.global_position
    to_ghost.y = 0.0
    return forward.dot(to_ghost.normalized()) > 0.75 and to_ghost.length() < 22.0 and in_sight()

# Tidak ada dinding atau pintu di antara hantu dan pemain.
func in_sight() -> bool:
    var lift_up := Vector3(0, 1.2, 0)
    var query := PhysicsRayQueryParameters3D.create(global_position + lift_up, player.global_position + lift_up, 2)
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func lit() -> bool:
    return player.flash_on and seen() and global_position.distance_to(player.global_position) < 16.0

func _place(distance: float, angle: float) -> void:
    var forward: Vector3 = -player.global_transform.basis.z
    var p := player.global_position + forward.rotated(Vector3.UP, angle) * distance
    global_position = builder.point_of(builder.free_cell(Vector3(clampf(p.x, -32, 32), 0, clampf(p.z, -32, 32))))
    route = PackedVector2Array()
    route_timer = 0.0

func retreat() -> void:
    _place(17.0, PI)
    stun = 4.0

# Jebakan / jawaban salah: muncul di belakang pemain.
func ambush() -> void:
    active = true
    _place(8.0, PI)
    stun = 0.8

# Arah menuju pemain: lurus kalau bebas, kalau tidak lewat jalur memutar.
func _toward(delta: float, direct: Vector3) -> Vector3:
    if builder.clear_line(global_position, player.global_position):
        route = PackedVector2Array()
        return direct
    route_timer -= delta
    if route_timer <= 0.0 or route.is_empty():
        route_timer = 0.4
        route = builder.path(global_position, player.global_position)
    while route.size() > 1 and Vector2(global_position.x, global_position.z).distance_to(route[0]) < 0.35:
        route.remove_at(0)
    if route.is_empty():
        return direct
    var next := Vector3(route[0].x, 0, route[0].y) - global_position
    next.y = 0.0
    if next.length() < 0.35:
        return direct
    return next.normalized()

# Geser di sepanjang dinding, jangan menembusnya.
func _walk(motion: Vector3) -> bool:
    for option in [motion, Vector3(motion.x, 0, 0), Vector3(0, 0, motion.z)]:
        if option.length() > 0.001 and not builder.blocked(global_position + option):
            global_position += option
            return true
    return false

func _physics_process(delta: float) -> void:
    if player == null:
        return
    time += delta
    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    var direction := to_player.normalized()
    var open_way := true
    if active:
        open_way = builder.clear_line(global_position, player.global_position)
        direction = _toward(delta, direction)
    var move := Vector3.ZERO
    var factor := 0.0
    var frozen := false
    stun = maxf(stun - delta, 0.0)

    if not active:
        # Berkeliaran pelan sebelum memburu.
        var goal := home + Vector3(sin(time * 0.35) * 5.0, 0, cos(time * 0.27) * 3.0)
        move = (goal - global_position).limit_length(1.0) * 0.9
    elif stun <= 0.0:
        factor = 1.0 + aggression * 0.35 + (0.2 if hunting else 0.0)
        jump_timer -= delta
        if kind == 0:
            # Kuntilanak: melayang meliuk, sesekali pindah tempat.
            move = direction.rotated(Vector3.UP, sin(time * 1.3) * 0.7 if open_way else 0.0) * speed * factor
            if jump_timer <= 0.0 and distance > 10.0:
                jump_timer = randf_range(8.0, 15.0) - aggression * 4.0
                _place(randf_range(9.0, 13.0), randf_range(-0.6, 0.6))
                stun = 1.3
        elif kind == 1:
            # Merangkak: mengintai, menerkam saat tidak dilihat.
            var pace := 0.7 if seen() else 1.35
            if distance > 12.0 and not hunting:
                pace *= 0.6
            move = direction * speed * factor * pace * (0.4 + absf(sin(time * 5.0)) * 0.9)
        else:
            # Pocong: diam saat disorot, melompat saat dipunggungi.
            frozen = lit() and distance > 2.5
            var hop := fmod(time * 1.7, 1.0)
            if not frozen and hop < 0.65:
                move = direction * speed * factor * 1.6
            if frozen and hunting:
                move = direction * speed * 0.2
            if jump_timer <= 0.0 and not seen() and distance > 9.0:
                jump_timer = randf_range(9.0, 16.0)
                _place(7.0, PI)
                stun = 1.0
        if lit() and kind != 2:
            move *= 0.5
        if player.crouching and not player.flash_on and distance > 6.0 and not hunting:
            move *= 0.25
    # Kalau terlanjur berada di dalam benda, keluar dulu.
    if builder.blocked(global_position):
        global_position = builder.point_of(builder.free_cell(global_position))
    # Kecepatan berubah bertahap supaya belok dan berhenti tidak patah.
    flow = Vector3.ZERO if frozen or stun > 0.0 else flow.lerp(move, minf(delta * 7.0, 1.0))
    move = flow
    if move.length() > 0.05:
        stuck = 0.0 if _walk(move * delta) else stuck + delta
        if stuck > 2.5 and active:
            stuck = 0.0
            _place(9.0, PI)
    global_position.y = 0.0
    if active:
        builder.push_door(global_position)

    var lift := 0.08 + sin(time * 2.2) * 0.09
    var squash := 1.0
    if kind == 1:
        lift = absf(sin(time * 5.0)) * 0.08
    elif kind == 2:
        var hop := fmod(time * (1.7 if active else 0.8), 1.0)
        var air := sin(minf(hop / 0.65, 1.0) * PI)
        lift = 0.0 if frozen else air * (0.6 if active else 0.3)
        squash = 1.0 if frozen else 0.9 + air * 0.14
    # Saat berjalan menghadap arah jalan, saat diam menatap pemain.
    var look: Vector3 = move if move.length() > 0.15 else direction
    facing = lerp_angle(facing, atan2(-look.x, -look.z), minf(delta * 6.0, 1.0))
    model.rotation.y = facing
    model.position.y = lift if kind == 2 else 0.0
    # Pocong condong ke depan saat melompat.
    model.rotation.x = -lift * 0.3 if kind == 2 else 0.0
    model.scale = Vector3(2.0 - squash, squash, 2.0 - squash)
    model.animate(delta, move.length() * delta, frozen)

    if active and stun <= 0.0 and distance < 1.15 and in_sight():
        stun = 3.0
        caught.emit()
