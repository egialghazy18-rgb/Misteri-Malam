extends Control
# Halaman "Main Bersama": nama, karakter, buat/cari ruang, ruang tunggu.

signal closed

const UI := preload("res://scripts/ui.gd")
const Avatar := preload("res://scripts/avatar.gd")
const GENDERS := ["COWOK", "CEWEK"]

var mode := "start"
var body: VBoxContainer
var preview: Node3D
var stage: Node3D
var connect_time := 0.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var back := ColorRect.new()
    back.color = Color(0.028, 0.027, 0.03)
    back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(back)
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
    SaveManager.gender = 1 - SaveManager.gender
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

func _room_page() -> void:
    if Net.is_host:
        var ips: Array = Net.local_ips()
        _text("Alamat ruang: %s" % (", ".join(PackedStringArray(ips)) if not ips.is_empty() else "WiFi belum tersambung"), 18, UI.MUTED)
    for id in Net.players:
        var p: Dictionary = Net.players[id]
        _text("%s  /  %s%s%s" % [p["name"], GENDERS[p["gender"]], "  (host)" if id == 1 else "", "  (kamu)" if id == Net.me() else ""], 22, UI.WHITE)
    var place: String = SaveManager.MAPS[Net.map_id]["name"]
    var level: String = SaveManager.DIFFICULTIES[Net.difficulty]
    if Net.is_host:
        var row := HBoxContainer.new()
        body.add_child(row)
        _button(place, _next_place, false, row)
        _button("KESULITAN: " + level, _next_level, false, row)
        _button("MULAI", Net.start_game, true)
    else:
        _text("%s  /  %s\nMenunggu host memulai..." % [place, level], 19, UI.MUTED)
    _button("KELUAR RUANG", _reset)

func _reset() -> void:
    Net.leave()
    mode = "start"
    _refresh()

func _close() -> void:
    Net.leave()
    closed.emit()
