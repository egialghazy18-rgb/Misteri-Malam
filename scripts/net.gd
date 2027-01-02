extends Node
# Main bersama lewat WiFi/hotspot yang sama. Host memegang misi dan hantu.

signal players_changed
signal rooms_changed
signal left(text: String)

const PORT := 8910
const BEACON := 8911
const MAX_PLAYERS := 4
const Voice := preload("res://scripts/voice.gd")

var active := false
var is_host := false
var started := false
var players := {}  # id -> {name, gender}
var rooms := {}    # ip -> {name, count, map, seen}
var map_id := 0
var difficulty := 1
var reason := ""
var muted := false
var chat: Array = []
var game: Node = null
var voice: Node
var udp: PacketPeerUDP
var beacon_timer := 0.0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    voice = Voice.new()
    add_child(voice)
    multiplayer.peer_disconnected.connect(_peer_left)
    multiplayer.connected_to_server.connect(_connected)
    multiplayer.connection_failed.connect(_drop.bind("Gagal terhubung. Cek WiFi dan alamat host."))
    multiplayer.server_disconnected.connect(_drop.bind("Koneksi ke host terputus."))

func me() -> int:
    return multiplayer.get_unique_id() if active else 1

func local_ips() -> Array:
    var out: Array = []
    for ip in IP.get_local_addresses():
        if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
            out.append(ip)
    return out

func _profile() -> Dictionary:
    return {"name": SaveManager.player_name, "gender": SaveManager.gender}

func host() -> bool:
    leave()
    var peer := ENetMultiplayerPeer.new()
    if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
        reason = "Tidak bisa membuat ruang. Tutup game lalu coba lagi."
        return false
    multiplayer.multiplayer_peer = peer
    active = true
    is_host = true
    players = {1: _profile()}
    map_id = SaveManager.map_id
    difficulty = SaveManager.difficulty
    udp = PacketPeerUDP.new()
    udp.set_broadcast_enabled(true)
    voice.start()
    players_changed.emit()
    return true

func join(ip: String) -> bool:
    leave()
    var peer := ENetMultiplayerPeer.new()
    if peer.create_client(ip.strip_edges(), PORT) != OK:
        reason = "Alamat host tidak valid."
        return false
    multiplayer.multiplayer_peer = peer
    active = true
    return true

func search() -> void:
    leave()
    rooms.clear()
    udp = PacketPeerUDP.new()
    if udp.bind(BEACON) != OK:
        udp = null
        return
    # Di Android ini sekaligus mengaktifkan penerimaan siaran WiFi.
    udp.set_broadcast_enabled(true)

func leave() -> void:
    voice.stop()
    if active and multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    if udp != null:
        udp.close()
        udp = null
    active = false
    is_host = false
    started = false
    players = {}
    chat = []
    reason = ""

func _drop(text: String) -> void:
    leave()
    reason = text
    left.emit(text)

func _connected() -> void:
    voice.start()
    _register.rpc_id(1, SaveManager.player_name, SaveManager.gender)

func _peer_left(id: int) -> void:
    voice.forget(id)
    if is_host and players.has(id):
        players.erase(id)
        _roster.rpc(players, map_id, difficulty)
        players_changed.emit()

func _process(delta: float) -> void:
    if udp == null:
        return
    beacon_timer -= delta
    if is_host:
        if beacon_timer <= 0.0:
            beacon_timer = 1.0
            var data := JSON.stringify({"g": "misteri-malam", "name": SaveManager.player_name, "count": players.size(), "map": map_id}).to_utf8_buffer()
            var targets: Array = ["255.255.255.255"]
            for ip in local_ips():
                targets.append(ip.substr(0, ip.rfind(".")) + ".255")
            for target in targets:
                udp.set_dest_address(target, BEACON)
                udp.put_packet(data)
        return
    while udp.get_available_packet_count() > 0:
        var packet := udp.get_packet()
        var ip := udp.get_packet_ip()
        var info = JSON.parse_string(packet.get_string_from_utf8())
        if info is Dictionary and info.get("g", "") == "misteri-malam":
            var fresh := not rooms.has(ip) or int(rooms[ip]["count"]) != int(info["count"])
            rooms[ip] = {"name": str(info["name"]).left(14), "count": int(info["count"]), "map": int(info["map"]), "seen": Time.get_ticks_msec()}
            if fresh:
                rooms_changed.emit()
    for ip in rooms.keys():
        if Time.get_ticks_msec() - int(rooms[ip]["seen"]) > 5000:
            rooms.erase(ip)
            rooms_changed.emit()

# ---------- ruang tunggu ----------
@rpc("any_peer", "call_remote", "reliable")
func _register(nick: String, gender: int) -> void:
    if not is_host:
        return
    var id := multiplayer.get_remote_sender_id()
    players[id] = {"name": nick.left(14), "gender": clampi(gender, 0, 1)}
    _roster.rpc(players, map_id, difficulty)
    players_changed.emit()
    # Masuk lagi saat permainan sudah berjalan.
    if started:
        _begin.rpc_id(id, map_id, difficulty, players)

@rpc("authority", "call_remote", "reliable")
func _roster(list: Dictionary, map: int, level: int) -> void:
    players = list
    map_id = map
    difficulty = level
    players_changed.emit()

func set_room(map: int, level: int) -> void:
    map_id = map
    difficulty = level
    _roster.rpc(players, map_id, difficulty)
    players_changed.emit()

func start_game() -> void:
    if is_host:
        _begin.rpc(map_id, difficulty, players)

@rpc("authority", "call_local", "reliable")
func _begin(map: int, level: int, list: Dictionary) -> void:
    map_id = map
    difficulty = level
    players = list
    started = true
    SaveManager.map_id = map
    SaveManager.difficulty = level
    SaveManager.resume = false
    get_tree().paused = false
    get_tree().change_scene_to_file.call_deferred("res://scenes/gameplay.tscn")

@rpc("any_peer", "call_local", "reliable")
func _say(text: String) -> void:
    var id := multiplayer.get_remote_sender_id()
    if players.has(id):
        chat.append("%s: %s" % [players[id]["name"], text.left(80)])
        chat = chat.slice(-9)
        players_changed.emit()

func say(text: String) -> void:
    if active and text.strip_edges() != "":
        _say.rpc(text.strip_edges())

@rpc("any_peer", "call_local", "reliable")
func _set_player(gender: int, ready: bool) -> void:
    var id := multiplayer.get_remote_sender_id()
    if is_host and players.has(id):
        players[id]["gender"] = clampi(gender, 0, 1)
        players[id]["ready"] = ready
        _roster.rpc(players, map_id, difficulty)
        players_changed.emit()

func set_player(gender: int, ready: bool) -> void:
    _set_player.rpc_id(1, gender, ready)

func all_ready() -> bool:
    for id in players:
        if id != 1 and not players[id].get("ready", false):
            return false
    return true

# ---------- saat bermain ----------
func _in_game() -> bool:
    return is_instance_valid(game)

# Klien -> host.
func act(kind: String, data: Variant = null) -> void:
    if active and not is_host:
        _act.rpc_id(1, kind, data)

@rpc("any_peer", "call_remote", "reliable")
func _act(kind: String, data: Variant) -> void:
    if is_host and _in_game():
        game.net_act(multiplayer.get_remote_sender_id(), kind, data)

# Host -> satu pemain (to > 0) atau semua.
func event(kind: String, data: Variant = null, to: int = 0) -> void:
    if not (active and is_host):
        return
    if to == 0:
        _event.rpc(kind, data)
    elif multiplayer.get_peers().has(to):
        _event.rpc_id(to, kind, data)

@rpc("authority", "call_remote", "reliable")
func _event(kind: String, data: Variant) -> void:
    if _in_game():
        game.net_event(kind, data)

func send_state(pos: Vector3, yaw: float, pitch: float, flags: int) -> void:
    if active and not multiplayer.get_peers().is_empty():
        _state.rpc(pos, yaw, pitch, flags)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _state(pos: Vector3, yaw: float, pitch: float, flags: int) -> void:
    if _in_game():
        game.net_state(multiplayer.get_remote_sender_id(), pos, yaw, pitch, flags)

func send_ghost(data: Array) -> void:
    if active and is_host and not multiplayer.get_peers().is_empty():
        _ghost.rpc(data)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _ghost(data: Array) -> void:
    if _in_game():
        game.net_ghost(data)

func send_voice(data: PackedByteArray) -> void:
    if active and not muted and not multiplayer.get_peers().is_empty():
        _voice.rpc(data)

@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func _voice(data: PackedByteArray) -> void:
    voice.hear(multiplayer.get_remote_sender_id(), data)
