extends Node3D

const MapBuilder := preload("res://scripts/map_builder.gd")
const Audio := preload("res://scripts/audio.gd")
const Hud := preload("res://scripts/mobile_hud.gd")
const UI := preload("res://scripts/ui.gd")
const Story := preload("res://scripts/story.gd")
const SettingsUI := preload("res://scripts/settings_ui.gd")
const Reader := preload("res://scripts/reader_ui.gd")
const PREVIEWS := ["desa", "hutan", "kuburan", "rumahsakit"]
const Jumpscare := preload("res://scripts/jumpscare.gd")
const Avatar := preload("res://scripts/avatar.gd")

var player: CharacterBody3D
var ghost: CharacterBody3D
var hud: Control
var builder = MapBuilder.new()
var info: Dictionary
var story: Dictionary
var step := 0
var used: Array = []
var inventory: Array = []
var props := {}
var exit_gate: Node3D
var finished := false
var won := false
var health := 1.0
var timer := 0.0
var beat_timer := 0.0
var event_timer := 12.0
var flicker := 0.0
var overlay: CanvasLayer
var film: ColorRect
var dialog_done := Callable()
var sounds := {}
# Main bersama
var online := false
var authority := true
var busy := false
var downed := false
var remotes := {}  # id -> Avatar
var send_timer := 0.0
var world_timer := 0.0
var target_timer := 0.0
var ghost_sync: Array = []

func _ready() -> void:
    preload("res://scripts/ui.gd").fade_in(self, 1.6)
    get_tree().paused = false
    SaveManager.apply_graphics(get_viewport())
    online = Net.active
    authority = not online or Net.is_host
    var data: Dictionary = SaveManager.load_game() if SaveManager.resume and not online else {}
    if not data.has("step"):
        data = {}
    if not data.is_empty():
        SaveManager.map_id = int(data["map"])
        SaveManager.difficulty = int(data["difficulty"])
        step = int(data["step"])
        used = data["used"].duplicate()
        inventory = data["inventory"].duplicate()
    story = Story.get_map(SaveManager.map_id)
    info = builder.build(self, SaveManager.map_id)
    player = $Player
    ghost = $Ghost
    player.global_position = data.get("pos", info["spawn"])
    player.set_yaw(float(data.get("yaw", 0.0)))
    ghost.setup(player, info["ghost"], SaveManager.difficulty, info["kind"], builder)
    exit_gate = builder.gate(info["exit"])

    var layer := CanvasLayer.new()
    add_child(layer)
    film = ColorRect.new()
    film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    film.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var film_material := ShaderMaterial.new()
    film_material.shader = load("res://shaders/film.gdshader")
    film.material = film_material
    layer.add_child(film)
    hud = Hud.new()
    layer.add_child(hud)
    hud.move_changed.connect(player.set_move)
    hud.run_changed.connect(player.set_run)
    hud.look_changed.connect(player.look)
    hud.flashlight_pressed.connect(player.toggle_flashlight)
    hud.crouch_pressed.connect(player.toggle_crouch)
    hud.interact_pressed.connect(interact)
    hud.pause_pressed.connect(pause_game)
    hud.bag_pressed.connect(open_bag)
    ghost.caught.connect(_hurt)

    Audio.player(self, "drone", -8.0).play()
    for kind in ["beat", "chime", "scream", "cry", "static", "knock", "whisper", "bell0", "bell1", "bell2", "sting"]:
        sounds[kind] = Audio.player(self, kind, -5.0)
        sounds[kind].process_mode = Node.PROCESS_MODE_ALWAYS

    apply_settings()
    if online:
        _setup_online()
    _enter_step()
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if data.is_empty():
        _checkpoint()
        show_dialog(story["intro"])
    if online and not authority:
        Net.act("hello")

func apply_settings() -> void:
    film.visible = SaveManager.film
    player.camera.far = [45.0, 70.0, 120.0][SaveManager.view]

# ---------- misi ----------
func current() -> Dictionary:
    return story["steps"][step]

func _active_targets() -> Array:
    var list: Array = []
    for target in current().get("targets", []):
        if used.has(target["id"]):
            continue
        list.append(target)
        if current().get("order", false):
            break
    return list

func _enter_step() -> void:
    for node in props.values():
        node.queue_free()
    props.clear()
    for target in _active_targets():
        props[target["id"]] = builder.prop(target)
    var data := current()
    timer = float(data.get("seconds", data.get("limit", 0.0)))
    ghost.aggression = float(step) / story["steps"].size()
    ghost.hunting = data["type"] == "survive" or data["type"] == "stare"
    if step >= 1:
        ghost.wake_up()
    if data["type"] == "exit":
        builder.open_gate(exit_gate)
    hud.show_message(data["text"])
    # Kabut makin tebal di hutan.
    if SaveManager.map_id == 1:
        RenderingServer.global_shader_parameter_set("fog_density", 0.045 + step * 0.003)

func advance() -> void:
    if step >= story["steps"].size() - 1:
        _win()
        return
    step += 1
    sounds["chime"].play()
    _enter_step()
    _checkpoint()
    _broadcast()

func _near_target() -> Dictionary:
    for target in _active_targets():
        if player.global_position.distance_to(target["pos"]) < 2.6 and _reachable(target["pos"]):
            return target
    return {}

# Benda tidak bisa diambil menembus dinding.
func _reachable(pos: Vector3) -> bool:
    var from := player.global_position + Vector3(0, 1.2, 0)
    var query := PhysicsRayQueryParameters3D.create(from, pos + Vector3(0, 0.9, 0), 2)
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func interact() -> void:
    var target := _near_target()
    if finished or downed:
        return
    var friend := _downed_friend()
    if friend != 0:
        hud.reach()
        if authority:
            Net.event("revive", null, friend)
        else:
            Net.act("revive", friend)
        hud.show_message("Kamu menolong temanmu.")
        return
    if target.is_empty():
        if _use_door(player.global_position):
            sounds["knock"].play()
            hud.reach()
        return
    hud.reach()
    SaveManager.buzz(40)
    if current()["type"] == "puzzle":
        _puzzle([])
        return
    var id: String = target["id"]
    if online:
        # Misi langsung maju untuk semua; membaca hanya di HP sendiri.
        # Buka bacaan dulu supaya cutscene tamat tidak tertimpa.
        if not target.get("wrong", false):
            _present(target, _item_of(target), Callable())
        if authority:
            _host_take(id, 1)
        else:
            Net.act("take", id)
        return
    used.append(id)
    if props.has(id):
        props[id].queue_free()
        props.erase(id)
    if target.get("wrong", false):
        _trap()
        return
    var item := _item_of(target)
    if not item.is_empty():
        inventory.append(item)
    _present(target, item, _after_take.bind(target))

func _trap() -> void:
    sounds["scream"].play()
    flicker = 2.5
    ghost.ambush()
    hud.show_message("ITU JEBAKAN! Dia datang!")

func _item_of(target: Dictionary) -> Dictionary:
    if not (target.has("note") or target.has("pages")):
        return {}
    var item := {"name": target["name"], "note": target.get("note", ""), "prop": target["prop"]}
    for key in ["pages", "color"]:
        if target.has(key):
            item[key] = target[key]
    return item

func _present(target: Dictionary, item: Dictionary, after: Callable) -> void:
    if target.has("sound"):
        sounds[target["sound"]].play()
    var line: Array = target.get("line", [])
    # Buka dulu bukunya / putar rekamannya, baru misi lanjut.
    if not item.is_empty():
        _open_item(item, after)
    elif not line.is_empty() and (line[0].begins_with("REKAMAN") or line[0].begins_with("RADIO")):
        dialog_done = after
        Reader.tape(_freeze(), line[0], line[1], _play_voice.bind(line[1]), finish_dialog)
    elif not line.is_empty():
        show_dialog([line], after)
    elif after.is_valid():
        after.call()

func _after_take(target: Dictionary) -> void:
    var remaining := 0
    for other in current()["targets"]:
        if not other.get("wrong", false) and not used.has(other["id"]):
            remaining += 1
    if remaining == 0:
        advance()
    elif current().get("order", false):
        _enter_step()

func _play_voice(text: String) -> void:
    sounds["static"].play()
    _speak(text)

func _open_item(item: Dictionary, done: Callable) -> void:
    dialog_done = done
    var layer := _freeze()
    if item.has("pages"):
        Reader.book(layer, item["name"], item["pages"], finish_dialog)
    elif item.get("prop", "paper") == "paper":
        Reader.note(layer, item["name"], item["note"], finish_dialog)
    else:
        var model := Node3D.new()
        model.position.y = -0.66
        builder.item_mesh(model, item)
        Reader.inspect(layer, item["name"], item["note"], model, finish_dialog)

func _puzzle(picked: Array) -> void:
    var puzzle: Dictionary = current()["puzzle"]
    var chosen := PackedStringArray()
    for i in picked:
        chosen.append(puzzle["options"][i])
    var buttons: Array = []
    for i in puzzle["options"].size():
        buttons.append([puzzle["options"][i], _pick.bind(picked, i)])
    buttons.append(["TUTUP", resume_game])
    _show_overlay("TEKA-TEKI", "%s\n\nPilihanmu (%d/%d): %s" % [puzzle["question"], picked.size(), puzzle["answer"].size(), " - ".join(chosen)], buttons, 2)

func _pick(picked: Array, index: int) -> void:
    var puzzle: Dictionary = current()["puzzle"]
    if puzzle.has("sounds"):
        sounds[puzzle["sounds"][index]].play()
    var next := picked.duplicate()
    next.append(index)
    resume_game()
    if next.size() < puzzle["answer"].size():
        _puzzle(next)
    elif authority:
        solve_puzzle(next)
    else:
        Net.act("solve", next)

func solve_puzzle(answer: Array) -> void:
    if answer == current()["puzzle"]["answer"]:
        advance()
    else:
        sounds["scream"].play()
        ghost.ambush()
        hud.show_message("SALAH! Dia mendengarmu...")
        Net.event("msg", "SALAH! Dia mendengar kalian...")

func _checkpoint() -> void:
    if online:
        return
    SaveManager.save_game({"map": SaveManager.map_id, "difficulty": SaveManager.difficulty, "step": step,
        "used": used.duplicate(), "inventory": inventory.duplicate(), "pos": player.global_position, "yaw": player.yaw})

# ---------- tiap frame ----------
func _objective() -> Vector3:
    var best: Vector3 = info["exit"]
    var kind: String = current()["type"]
    if kind == "survive" or kind == "stare":
        return ghost.global_position
    var best_distance := INF
    for target in _active_targets():
        var d := player.global_position.distance_to(target["pos"])
        # Penunjuk tidak membocorkan jawaban jebakan.
        if d < best_distance and not target.get("wrong", false):
            best_distance = d
            best = target["pos"]
    return best

func _process(delta: float) -> void:
    if finished:
        return
    if online:
        _online_tick(delta)
    var data := current()
    var kind: String = data["type"]
    var goal := _objective()
    var local := player.to_local(goal)
    var ghost_distance: float = ghost.global_position.distance_to(player.global_position)
    var near := _near_target()

    var text: String = data["text"]
    if kind == "survive":
        timer -= delta
        text += " (%d dtk)" % ceili(timer)
        if timer <= 0.0 and authority:
            complete_timer()
            return
    elif kind == "stare":
        if _any_lit():
            timer -= delta
        text += " (%d dtk)" % ceili(timer)
        if timer <= 0.0 and authority:
            complete_timer()
            return
    elif kind == "exit":
        if data.has("limit"):
            timer -= delta
            text += " (%d dtk)" % ceili(timer)
            if timer <= 0.0 and authority:
                _lose("FAJAR TIBA", "Kamu terlambat keluar.")
                return
        if authority and _at_exit():
            _win()
            return
    elif current()["targets"].size() > 1:
        var total := 0
        var done := 0
        for target in data["targets"]:
            if not target.get("wrong", false):
                total += 1
                done += 1 if used.has(target["id"]) else 0
        if total > 1:
            text += " (%d/%d)" % [done, total]

    hud.objective = text
    hud.stamina = player.stamina
    hud.battery = player.battery
    hud.health = health
    hud.crouching = player.crouching
    hud.flash_on = player.flash_on
    hud.speed = Vector2(player.velocity.x, player.velocity.z).length()
    hud.yaw = player.yaw
    hud.pitch = player.pitch
    hud.distance = player.global_position.distance_to(goal)
    hud.direction = atan2(local.x, -local.z)
    var door: Dictionary = builder.door_near(player.global_position)
    hud.can_take = not near.is_empty() or not door.is_empty()
    if not near.is_empty():
        hud.take_label = "Periksa" if near.get("prop", "") == "spot" else "Ambil"
    elif not door.is_empty():
        hud.take_label = "Tutup" if door["open"] else "Buka"
    if _downed_friend() != 0:
        hud.can_take = true
        hud.take_label = "Tolong"
    if downed:
        hud.can_take = false
    hud.danger = clampf(1.0 - ghost_distance / 14.0, 0.0, 1.0) if ghost.active else 0.0

    # Senter berkedip saat hantu dekat.
    flicker = maxf(flicker - delta, 0.0)
    player.flicker = (ghost.active and ghost_distance < 7.0) or flicker > 0.0

    beat_timer -= delta
    _feel(delta)
    if hud.danger > 0.05 and beat_timer <= 0.0:
        sounds["beat"].pitch_scale = lerpf(0.95, 1.2, hud.danger)
        sounds["beat"].volume_db = lerpf(-6.0, 5.0, hud.danger)
        sounds["beat"].play()
        if hud.danger > 0.6 and SaveManager.vibrate:
            Input.vibrate_handheld(45)
        beat_timer = lerpf(1.3, 0.45, hud.danger)
    event_timer -= delta
    if event_timer <= 0.0:
        event_timer = randf_range(9.0, 20.0)
        _horror_event()
    for node in props.values():
        node.get_child(0).scale = Vector3.ONE * (0.12 + 0.05 * sin(Time.get_ticks_msec() * 0.006))
    if Input.is_action_just_pressed("interact") and not busy:
        interact()

func complete_timer() -> void:
    advance()

func _horror_event() -> void:
    match randi() % 4:
        0:
            sounds["cry"].pitch_scale = randf_range(0.85, 1.1)
            sounds["cry"].play()
        1:
            sounds["knock"].play()
            hud.show_message("Ada langkah di belakangmu...")
        2:
            flicker = 1.2
            sounds["whisper"].play()
        _:
            if authority:
                var spot: Vector3 = player.global_position - player.global_transform.basis.z * 7.0
                builder.open_door(spot)
                Net.event("open", spot)
            sounds["knock"].play()

# ---------- layar ----------
func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        pause_game()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        if is_node_ready():
            pause_game()

func _freeze() -> CanvasLayer:
    busy = true
    # Main bersama tidak bisa dijeda: dunia terus berjalan.
    player.locked = true
    get_tree().paused = not online
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    hud.visible = false
    hud.release_all()
    if is_instance_valid(overlay):
        overlay.queue_free()
    overlay = CanvasLayer.new()
    overlay.layer = 30
    overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(overlay)
    return overlay

func _show_overlay(title: String, text: String, buttons: Array, columns: int = 1) -> void:
    var box := UI.modal(_freeze(), title)
    if text != "":
        var body := UI.label(text, 18, UI.WHITE)
        body.custom_minimum_size = Vector2(640, 0)
        box.add_child(body)
    var grid := GridContainer.new()
    grid.columns = columns
    grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    box.add_child(grid)
    for entry in buttons:
        var button := UI.button(entry[0])
        button.pressed.connect(entry[1])
        grid.add_child(button)

# Cutscene: gambar bergerak pelan + dialog bergantian.
func show_dialog(lines: Array, done: Callable = Callable(), index: int = 0) -> void:
    dialog_done = done
    var layer := _freeze()
    var picture := TextureRect.new()
    picture.texture = load("res://assets/maps/%s.png" % PREVIEWS[SaveManager.map_id])
    picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    picture.modulate = Color(0.6, 0.55, 0.6)
    layer.add_child(picture)
    picture.pivot_offset = get_viewport().get_visible_rect().size * 0.5
    picture.create_tween().tween_property(picture, "scale", Vector2(1.18, 1.18), 9.0)
    var frame := UI.panel()
    frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    frame.offset_top = -250.0
    frame.offset_left = 60.0
    frame.offset_right = -60.0
    frame.offset_bottom = -30.0
    layer.add_child(frame)
    var box := VBoxContainer.new()
    frame.add_child(box)
    var line: Array = lines[index]
    var colors := {"KAMU": Color(0.55, 0.8, 1.0), "KUNTILANAK": Color(1.0, 0.3, 0.3), "PENJAGA HUTAN": Color(0.6, 0.85, 0.55)}
    box.add_child(UI.label(line[0], 24, colors.get(line[0], Color(0.92, 0.76, 0.45))))
    var words := UI.label(line[1], 24, UI.WHITE)
    words.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(words)
    words.visible_ratio = 0.0
    var typing := words.create_tween()
    typing.tween_property(words, "visible_ratio", 1.0, line[1].length() * 0.055)
    frame.gui_input.connect(func(event: InputEvent) -> void:
        if event is InputEventMouseButton and event.pressed:
            typing.kill()
            words.visible_ratio = 1.0)
    var next := UI.button("LANJUT ▶", true)
    next.size_flags_horizontal = Control.SIZE_SHRINK_END
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_END
    box.add_child(row)
    var skip := UI.button("LEWATI SEMUA")
    skip.custom_minimum_size = Vector2(220, 56)
    skip.pressed.connect(finish_dialog)
    row.add_child(skip)
    row.add_child(next)
    next.pressed.connect(func() -> void:
        if index + 1 < lines.size():
            show_dialog(lines, done, index + 1)
        else:
            finish_dialog())
    if line[0] != "KAMU":
        sounds["static"].play()
    _speak(line[1])

var voice_player: AudioStreamPlayer

func _stop_voice() -> void:
    if is_instance_valid(voice_player):
        voice_player.stop()

func _speak(text: String) -> void:
    _stop_voice()
    var file := "res://assets/voice/%s.mp3" % text.md5_text()
    if ResourceLoader.exists(file):
        if not is_instance_valid(voice_player):
            voice_player = AudioStreamPlayer.new()
            voice_player.process_mode = Node.PROCESS_MODE_ALWAYS
            add_child(voice_player)
        voice_player.stream = load(file)
        voice_player.play()
        return
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        var voices := DisplayServer.tts_get_voices_for_language("id")
        DisplayServer.tts_stop()
        if not voices.is_empty():
            DisplayServer.tts_speak(text, voices[0], 60, 0.8, 0.9)

func finish_dialog() -> void:
    if not is_instance_valid(overlay):
        return
    _stop_voice()
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        DisplayServer.tts_stop()
    var done := dialog_done
    dialog_done = Callable()
    resume_game()
    if done.is_valid():
        done.call()

func open_bag() -> void:
    if finished or busy or get_tree().paused:
        return
    var box := UI.modal(_freeze(), "TAS")
    box.add_child(UI.label("%d barang. Ketuk untuk memeriksa." % inventory.size(), 17, UI.MUTED))
    var grid := GridContainer.new()
    grid.columns = 4
    grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    box.add_child(grid)
    for i in maxi(8, ceili(inventory.size() / 4.0) * 4):
        var filled := i < inventory.size()
        var slot := UI.button(str(inventory[i]["name"]) if filled else "")
        slot.custom_minimum_size = Vector2(180, 175)
        slot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        slot.add_theme_font_size_override("font_size", 18)
        var frame := UI.style(Color(0.13, 0.11, 0.09, 0.95) if filled else Color(1, 1, 1, 0.03), Color(0.85, 0.72, 0.42) if filled else UI.LINE)
        for state in ["normal", "hover", "pressed", "disabled"]:
            slot.add_theme_stylebox_override(state, frame)
        if filled:
            var kind: String = "book" if inventory[i].has("pages") else str(inventory[i].get("prop", "paper"))
            var path := "res://assets/items/%s.png" % kind
            slot.icon = load(path if ResourceLoader.exists(path) else "res://assets/items/paper.png")
            slot.expand_icon = true
            slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
            slot.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
        slot.disabled = not filled
        if filled:
            slot.pressed.connect(_examine.bind(inventory[i]))
        grid.add_child(slot)
    var close := UI.button("TUTUP", true)
    close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    close.pressed.connect(resume_game)
    box.add_child(close)

func _examine(item: Dictionary) -> void:
    _open_item(item, open_bag)

func pause_game() -> void:
    if finished or busy or get_tree().paused:
        return
    var buttons: Array = [["LANJUT", resume_game], ["PENGATURAN", _settings]]
    if not online:
        buttons.append(["DARI CHECKPOINT", _reload])
    buttons.append(["KE MENU", _to_menu])
    _show_overlay("MENU" if online else "JEDA", "%s\n%s" % [story["title"], current()["text"]], buttons)

func _settings() -> void:
    var box := UI.modal(_freeze(), "PENGATURAN")
    SettingsUI.fill(box, apply_settings, _settings)
    var back := UI.button("KEMBALI", true)
    back.pressed.connect(func() -> void:
        resume_game()
        pause_game())
    box.add_child(back)

func resume_game() -> void:
    if is_instance_valid(overlay):
        overlay.queue_free()
    hud.visible = true
    busy = false
    player.locked = false
    get_tree().paused = false
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _hurt() -> void:
    if finished:
        return
    if online:
        var victim: CharacterBody3D = ghost.player
        if victim == player:
            _damage()
        else:
            for id in remotes:
                if remotes[id] == victim:
                    Net.event("hurt", null, id)
        ghost.retreat()
        return
    health -= 0.34
    SaveManager.buzz(350)
    if health <= 0.05:
        health = 0.0
        _lose("KAMU TERTANGKAP", "Jangan pernah berjalan sendirian...")
        return
    ghost.retreat()
    hud.show_message("KAMU DICAKAR! Menjauh!")
    _jumpscare(false)

var slow_time := 0.0
var tutor_time := 0.0
var tutor_step := 0

# Getar layar saat hantu dekat, penghemat FPS otomatis, dan tutorial singkat.
func _feel(delta: float) -> void:
    var cam := get_viewport().get_camera_3d()
    if cam != null:
        var shake: float = maxf(hud.danger - 0.55, 0.0) * 0.05
        cam.h_offset = randf_range(-shake, shake)
        cam.v_offset = randf_range(-shake, shake)
    if Engine.get_frames_per_second() < 27:
        slow_time += delta
        if slow_time > 8.0 and SaveManager.res_scale > 0.65:
            SaveManager.res_scale = 0.65
            SaveManager.film = false
            apply_settings()
            hud.show_message("Grafik diturunkan agar lancar")
    if SaveManager.tutorial_done:
        return
    tutor_time -= delta
    if tutor_time > 0.0:
        return
    var tips := ["Geser kiri untuk jalan, kanan untuk melihat", "Senter menguras baterai. Matikan bila perlu", "Detak jantung makin keras: hantu dekat", "Tombol POV mengganti sudut pandang"]
    hud.show_message(tips[tutor_step])
    tutor_time = 6.0
    tutor_step += 1
    if tutor_step >= tips.size():
        SaveManager.tutorial_done = true
        SaveManager.save_settings()

func _jumpscare(keep: bool) -> void:
    if SaveManager.vibrate:
        Input.vibrate_handheld(450)
    var scare := Jumpscare.new()
    add_child(scare)
    scare.start(["kunti", "merangkak", "pocong"][ghost.kind], keep, sounds["sting"])

func _lose(title: String, text: String) -> void:
    if finished:
        return
    finished = true
    if authority:
        Net.event("lose", [title, text])
    get_tree().paused = not online
    hud.visible = false
    _jumpscare(true)
    await get_tree().create_timer(1.6).timeout
    var buttons: Array = []
    if not online:
        buttons.append(["DARI CHECKPOINT", _reload])
    elif authority:
        buttons.append(["ULANGI BERSAMA", Net.start_game])
    else:
        text += "\nMenunggu host mengulang..."
    buttons.append(["KE MENU", _to_menu])
    _show_overlay(title, text, buttons)

func _win() -> void:
    if finished:
        return
    finished = true
    won = true
    if online:
        Net.event("win")
    else:
        SaveManager.clear_save()
    SaveManager.unlock(SaveManager.map_id + 1)
    show_dialog(story["ending"], _complete)

func _complete() -> void:
    var buttons: Array = []
    var reward := "Rahasia besar terbongkar. Semua cerita tamat!"
    if SaveManager.map_id < SaveManager.MAPS.size() - 1:
        reward = "Map baru terbuka: %s" % SaveManager.MAPS[SaveManager.map_id + 1]["name"]
        if authority:
            buttons.append(["MAP BERIKUTNYA", _next_map])
    buttons.append(["KE MENU", _to_menu])
    _show_overlay("MISI SELESAI", reward, buttons)

func _next_map() -> void:
    if online:
        Net.map_id += 1
        Net.start_game()
        return
    SaveManager.map_id += 1
    SaveManager.resume = false
    get_tree().paused = false
    get_tree().reload_current_scene()

func _reload() -> void:
    SaveManager.resume = true
    get_tree().paused = false
    get_tree().reload_current_scene()

func _to_menu() -> void:
    Net.leave()
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/main.tscn")

# ---------- main bersama ----------
func _setup_online() -> void:
    Net.game = self
    Net.players_changed.connect(_sync_avatars)
    Net.left.connect(_net_left)
    hud.online = true
    hud.mic_on = Net.voice.mic_on
    hud.mic_pressed.connect(func() -> void:
        Net.voice.mic_on = not Net.voice.mic_on
        hud.mic_on = Net.voice.mic_on)
    if not authority:
        ghost.set_physics_process(false)
    var ids: Array = Net.players.keys()
    ids.sort()
    var index := maxi(ids.find(Net.me()), 0)
    var spot: Vector3 = info["spawn"] + Vector3(index % 2, 0, index / 2) * 0.9
    player.global_position = builder.point_of(builder.free_cell(spot))
    _sync_avatars()

func _exit_tree() -> void:
    if Net.game == self:
        Net.game = null

func _sync_avatars() -> void:
    for id in remotes.keys():
        if not Net.players.has(id):
            if ghost.player == remotes[id]:
                ghost.player = player
            remotes[id].queue_free()
            remotes.erase(id)
    for id in Net.players:
        if id == Net.me() or remotes.has(id):
            continue
        var data: Dictionary = Net.players[id]
        var other := Avatar.new()
        add_child(other)
        other.build(int(data["gender"]), str(data["name"]))
        other.plain()
        other.position = info["spawn"]
        other.target = info["spawn"]
        remotes[id] = other

func _net_left(text: String) -> void:
    online = false
    finished = true
    _show_overlay("TERPUTUS", text, [["KE MENU", _to_menu]])

func _online_tick(delta: float) -> void:
    send_timer -= delta
    if send_timer <= 0.0:
        send_timer = 0.05
        var flags := (1 if player.flash_on else 0) + (2 if player.crouching else 0) + (4 if downed else 0)
        Net.send_state(player.global_position, player.yaw, player.pitch, flags)
        if authority:
            var model: Node3D = ghost.model
            Net.send_ghost([ghost.global_position, model.rotation.y, model.rotation.x, model.position.y, model.scale, ghost.active])
    var lines: Array = []
    for id in Net.players:
        var nick: String = Net.players[id]["name"]
        var color := Color(0.85, 0.85, 0.82)
        if id != Net.me() and remotes.has(id):
            var other: CharacterBody3D = remotes[id]
            var far := player.global_position.distance_to(other.global_position)
            # Suara teman mengecil kalau jauh.
            Net.voice.set_volume(id, clampf(1.2 - far / 30.0, 0.3, 1.0))
            nick += "  %d m" % int(far)
            if other.get("downed"):
                color = Color(1.0, 0.35, 0.3)
        if Net.voice.talking.has(id):
            nick += "  (bicara)"
            color = Color(0.5, 1.0, 0.6)
        lines.append([nick, color])
    hud.team = lines
    hud.downed = downed
    if authority:
        world_timer -= delta
        if world_timer <= 0.0:
            world_timer = 1.0
            _broadcast()
        target_timer -= delta
        if target_timer <= 0.0:
            target_timer = 0.5
            _pick_target()
        if downed and _alive().is_empty():
            _lose("SEMUA TERTANGKAP", "Tidak ada lagi yang bisa menolong.")
    elif not ghost_sync.is_empty():
        _follow_ghost(delta)

func _snapshot() -> Dictionary:
    return {"step": step, "used": used, "inventory": inventory, "timer": timer}

func _broadcast() -> void:
    if online and authority:
        Net.event("world", _snapshot())

# Pemain yang masih berdiri.
func _alive() -> Array:
    var list: Array = []
    if not downed:
        list.append(player)
    for other in remotes.values():
        if not other.downed:
            list.append(other)
    return list

# Hantu mengejar yang paling dekat; lari terdengar, jongkok tersamar.
func _pick_target() -> void:
    var best: CharacterBody3D = null
    var best_score := INF
    for who in _alive():
        var score: float = ghost.global_position.distance_to(who.global_position)
        var pace: float = Vector2(player.velocity.x, player.velocity.z).length() if who == player else float(who.pace)
        if pace > 4.5:
            score *= 0.6
        if who.crouching:
            score *= 1.5
        if score < best_score:
            best_score = score
            best = who
    if best != null:
        ghost.player = best

func _any_lit() -> bool:
    if not online:
        return ghost.lit()
    var chosen: CharacterBody3D = ghost.player
    var result := false
    for who in _alive():
        ghost.player = who
        if ghost.lit():
            result = true
            break
    ghost.player = chosen
    return result

func _at_exit() -> bool:
    var goal: Vector3 = info["exit"]
    if not online:
        return player.global_position.distance_to(goal) < 2.4
    for who in _alive():
        if who.global_position.distance_to(goal) < 2.4:
            return true
    return false

func _downed_friend() -> int:
    for id in remotes:
        var other: CharacterBody3D = remotes[id]
        if other.get("downed") and player.global_position.distance_to(other.global_position) < 2.2:
            return id
    return 0

func _damage() -> void:
    if downed or finished:
        return
    health = maxf(health - 0.34, 0.0)
    SaveManager.buzz(350)
    if health <= 0.05:
        health = 0.0
        downed = true
        player.downed = true
        hud.show_message("KAMU JATUH!")
    else:
        hud.show_message("KAMU DICAKAR! Menjauh!")
    _jumpscare(false)

func _revive() -> void:
    if not downed:
        return
    downed = false
    player.downed = false
    health = 0.66
    hud.downed = false
    hud.show_message("Kamu ditolong. Hati-hati.")

func _use_door(from: Vector3) -> bool:
    var door: Dictionary = builder.door_near(from)
    if door.is_empty():
        return false
    if online and not authority:
        Net.act("door", from)
        return true
    builder.toggle_door(from)
    Net.event("door", [from, door["open"]])
    return true

func _host_take(id: String, who: int) -> void:
    for target in _active_targets():
        if target["id"] != id:
            continue
        used.append(id)
        if props.has(id):
            props[id].queue_free()
            props.erase(id)
        if target.get("wrong", false):
            if who != 1 and remotes.has(who):
                ghost.player = remotes[who]
                target_timer = 3.0
            _trap()
            Net.event("msg", "ITU JEBAKAN! Dia datang!")
        else:
            var item := _item_of(target)
            if not item.is_empty():
                inventory.append(item)
            _after_take(target)
        _broadcast()
        return

# Permintaan dari teman (hanya di host).
func net_act(from: int, kind: String, value: Variant) -> void:
    if finished:
        return
    match kind:
        "hello":
            Net.event("world", _snapshot(), from)
        "take":
            _host_take(str(value), from)
        "solve":
            if current()["type"] == "puzzle" and value is Array:
                solve_puzzle(value)
        "door":
            if value is Vector3:
                _use_door(value)
        "revive":
            if int(value) == 1:
                _revive()
            else:
                Net.event("revive", null, int(value))

# Kabar dari host.
func net_event(kind: String, value: Variant) -> void:
    match kind:
        "world":
            _apply_world(value)
        "msg":
            sounds["scream"].play()
            hud.show_message(str(value))
        "hurt":
            _damage()
        "revive":
            _revive()
        "door":
            var door: Dictionary = builder.door_near(value[0])
            if not door.is_empty() and door["open"] != value[1]:
                builder.toggle_door(value[0])
                sounds["knock"].play()
        "open":
            builder.open_door(value)
        "win":
            _win()
        "lose":
            _lose(str(value[0]), str(value[1]))

func _apply_world(world: Dictionary) -> void:
    if finished:
        return
    var next := int(world["step"])
    used = world["used"].duplicate()
    inventory = world["inventory"].duplicate()
    if next != step:
        step = next
        sounds["chime"].play()
        _enter_step()
    else:
        for id in props.keys():
            if used.has(id):
                props[id].queue_free()
                props.erase(id)
        for target in _active_targets():
            if not props.has(target["id"]):
                _enter_step()
                break
    timer = float(world["timer"])

func net_state(from: int, pos: Vector3, yaw: float, pitch: float, flags: int) -> void:
    if remotes.has(from):
        remotes[from].update_state(pos, yaw, pitch, flags)

func net_ghost(value: Array) -> void:
    ghost_sync = value

func _follow_ghost(delta: float) -> void:
    var before: Vector3 = ghost.global_position
    var goal: Vector3 = ghost_sync[0]
    var blend := minf(delta * 14.0, 1.0)
    ghost.global_position = goal if before.distance_to(goal) > 4.0 else before.lerp(goal, blend)
    var model: Node3D = ghost.model
    model.rotation.y = lerp_angle(model.rotation.y, ghost_sync[1], blend)
    model.rotation.x = ghost_sync[2]
    model.position.y = lerpf(model.position.y, ghost_sync[3], blend)
    model.scale = ghost_sync[4]
    ghost.active = ghost_sync[5]
    var moved: Vector3 = ghost.global_position - before
    ghost.model.animate(delta, minf(Vector2(moved.x, moved.z).length(), 0.3))
    if ghost.active:
        builder.push_door(ghost.global_position)
