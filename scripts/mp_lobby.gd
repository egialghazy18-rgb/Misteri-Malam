extends Control
# Halaman "Main Bersama": nama, karakter, buat/cari ruang, ruang tunggu.

signal closed

const UI := preload("res://scripts/ui.gd")
const Avatar := preload("res://scripts/avatar.gd")
const GENDERS := ["REMY", "CEWEK", "ELY"]

var mode := "start"
var body: VBoxContainer
var preview: Node3D
var stage: Node3D
var connect_time := 0.0
var draft := ""

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var back := ColorRect.new()
    back.color = Color(0.028, 0.027, 0.03)
    back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(back)
    var art := TextureRect.new()
    art.texture = load("res://assets/menu_background.png")
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    art.modulate = Color(0.75, 0.72, 0.7)
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(art)
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var veil := ColorRect.new()
    veil.color = Color(0, 0, 0, 0.35)
    veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(veil)
    veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 36)
    add_child(margin)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 40)
    margin.add_child(row)
    body = VBoxContainer.new()
    body.custom_minimum_size = Vector2(620, 0)
    body.add_theme_constant_override("separation", 10)
    row.add_child(body)
    _build_preview(row)
    Net.players_changed.connect(_refresh)
    Net.rooms_changed.connect(_refresh)
    Net.left.connect(_on_left)
    if Net.active:
        mode = "room"
    _refresh()

func _build_preview(row: HBoxContainer) -> void:
    var frame := SubViewportContainer.new()
    frame.stretch = true
    frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(frame)
    var view := SubViewport.new()
    view.own_world_3d = true
    view.transparent_bg = true
    frame.add_child(view)
    stage = Node3D.new()
    view.add_child(stage)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 1.05, -3.1)
    camera.rotation.y = PI
    camera.fov = 40.0
    stage.add_child(camera)
    camera.current = true
    RenderingServer.global_shader_parameter_set("flash_pos", camera.position + Vector3(0.6, 0.6, 0))
    RenderingServer.global_shader_parameter_set("flash_dir", Vector3(0, -0.2, 1))
    RenderingServer.global_shader_parameter_set("flash_on", 1.0)
    _show_character()

func _show_character() -> void:
    if is_instance_valid(preview):
        preview.queue_free()
    preview = Avatar.new()
    stage.add_child(preview)
    preview.build(SaveManager.gender, "")
    preview.material.set_shader_parameter("studio", 1.0)

func _process(delta: float) -> void:
    if is_instance_valid(preview):
        preview.rotation.y += delta * 0.6
    if mode == "joining":
        connect_time -= delta
        if connect_time <= 0.0:
            Net.leave()
            Net.reason = "Host tidak menjawab. Pastikan satu WiFi atau hotspot."
            mode = "start"
            _refresh()

func _button(text: String, action: Callable, highlighted: bool = false, parent: Node = null) -> Button:
    var b := UI.button(text, highlighted)
    b.custom_minimum_size = Vector2(300, 56)
    b.pressed.connect(action)
    (parent if parent != null else body).add_child(b)
    return b

func _text(text: String, font_size: int, color: Color) -> Label:
    var l := UI.label(text, font_size, color)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    body.add_child(l)
    return l

func _on_left(text: String) -> void:
    Net.reason = text
    mode = "start"
    _refresh()

func _refresh() -> void:
    for child in body.get_children():
        body.remove_child(child)
        child.queue_free()
    if mode == "joining" and Net.players.has(Net.me()):
        mode = "room"
    body.add_child(UI.heading("RUANG TUNGGU" if mode == "room" else "MAIN BERSAMA", 40))
    if Net.reason != "":
        _text(Net.reason, 17, UI.RED)
    match mode:
        "start":
            _start_page()
        "search":
            _search_page()
        "joining":
            _text("Menghubungkan...", 22, UI.WHITE)
            _button("BATAL", _reset)
        "room":
            _room_page()

func _start_page() -> void:
    _text("Semua HP harus di WiFi yang sama, atau satu HP menyalakan hotspot. Maksimal 4 orang.", 16, UI.MUTED)
    var nick := LineEdit.new()
    nick.text = SaveManager.player_name
    nick.placeholder_text = "Nama kamu"
    nick.max_length = 14
    nick.custom_minimum_size = Vector2(0, 52)
    nick.text_changed.connect(func(value: String) -> void:
        SaveManager.player_name = value
        SaveManager.save_settings())
    body.add_child(nick)
    _button("KARAKTER: " + GENDERS[SaveManager.gender], _toggle_gender)
    _button("BUAT RUANG", _create, true)
    _button("CARI RUANG", _find)
    _button("KEMBALI", _close)

func _toggle_gender() -> void:
    SaveManager.gender = (SaveManager.gender + 1) % 3
    SaveManager.save_settings()
    _show_character()
    _refresh()

func _create() -> void:
    if Net.host():
        mode = "room"
    _refresh()

func _find() -> void:
    Net.search()
    mode = "search"
    _refresh()

func _next_place() -> void:
    Net.set_room((Net.map_id + 1) % SaveManager.MAPS.size(), Net.difficulty)

func _next_level() -> void:
    Net.set_room(Net.map_id, (Net.difficulty + 1) % 3)

func _search_page() -> void:
    if Net.rooms.is_empty():
        _text("Mencari ruang di jaringan ini...", 20, UI.WHITE)
    for ip in Net.rooms:
        var room: Dictionary = Net.rooms[ip]
        _button("GABUNG: %s  (%d/4)" % [room["name"], room["count"]], _join.bind(ip), true)
    _text("Tidak muncul? Ketik alamat yang tertera di HP host.", 16, UI.MUTED)
    var address := LineEdit.new()
    address.placeholder_text = "contoh 192.168.43.1"
    address.custom_minimum_size = Vector2(0, 52)
    body.add_child(address)
    _button("GABUNG PAKAI ALAMAT", func() -> void:
        if address.text.is_valid_ip_address():
            _join(address.text))
    _button("KEMBALI", _reset)

func _join(ip: String) -> void:
    if Net.join(ip):
        mode = "joining"
        connect_time = 8.0
    _refresh()

func _card(text: String, parent: Node, action: Callable, on: bool, size: Vector2) -> void:
    var b := UI.button(text, on)
    b.custom_minimum_size = size
    b.clip_text = true
    b.disabled = not action.is_valid()
    if action.is_valid():
        b.pressed.connect(action)
    parent.add_child(b)

func _row(parent: Node = null) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    (parent if parent != null else body).add_child(row)
    return row

func _room_page() -> void:
    var host := Net.is_host
    var ips: Array = Net.local_ips()
    var code: String = ips[0] if host and not ips.is_empty() else ""
    var top := _row()
    _card("Map\n" + SaveManager.MAPS[Net.map_id]["name"], top, _next_place if host else Callable(), false, Vector2(270, 76))
    _card("Level\n" + SaveManager.DIFFICULTIES[Net.difficulty], top, _next_level if host else Callable(), false, Vector2(270, 76))
    var slots := _row()
    var ids: Array = Net.players.keys()
    for i in Net.MAX_PLAYERS:
        if i < ids.size():
            var p: Dictionary = Net.players[ids[i]]
            var ok: bool = ids[i] == 1 or p.get("ready", false)
            var state := "Host" if ids[i] == 1 else ("Siap" if ok else "Belum siap")
            _card("%s\n%s\n%s" % [p["name"], GENDERS[p["gender"]], state], slots, Callable(), ok, Vector2(132, 112))
        else:
            _card("+\nAjak", slots, _share.bind(code) if host else Callable(), false, Vector2(132, 112))
    var mine: bool = Net.players.get(Net.me(), {}).get("ready", false)
    var first := _row()
    if host:
        _card("MULAI" if Net.all_ready() else "Menunggu siap", first, Net.start_game if Net.all_ready() else Callable(), true, Vector2(270, 60))
    else:
        _card("BATAL SIAP" if mine else "SIAP", first, Net.set_player.bind(SaveManager.gender, not mine), true, Vector2(270, 60))
    _card("Mic mati" if Net.muted else "Mic nyala", first, _mic, false, Vector2(270, 60))
    var second := _row()
    _card("Bagikan kode", second, _share.bind(code) if host else Callable(), false, Vector2(270, 56))
    _card("Ganti karakter", second, _swap.bind(mine), false, Vector2(270, 56))
    if code != "":
        _text("Kode ruang: " + code, 16, UI.MUTED)
    _text("\n".join(PackedStringArray(Net.chat.slice(-4))), 16, UI.WHITE)
    var send := _row()
    var input := LineEdit.new()
    input.placeholder_text = "Tulis pesan"
    input.max_length = 80
    input.text = draft
    input.custom_minimum_size = Vector2(420, 50)
    input.text_changed.connect(func(v: String) -> void: draft = v)
    send.add_child(input)
    _card("Kirim", send, _send, false, Vector2(120, 50))
    _button("KELUAR RUANG", _reset)

func _send() -> void:
    var text := draft
    draft = ""
    Net.say(text)

func _share(code: String) -> void:
    DisplayServer.clipboard_set(code)

func _mic() -> void:
    Net.muted = not Net.muted
    _refresh()

func _swap(ready: bool) -> void:
    SaveManager.gender = (SaveManager.gender + 1) % 3
    SaveManager.save_settings()
    _show_character()
    Net.set_player(SaveManager.gender, ready)

func _reset() -> void:
    Net.leave()
    mode = "start"
    _refresh()

func _close() -> void:
    Net.leave()
    closed.emit()
