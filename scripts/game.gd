extends Node3D

const MapBuilder := preload("res://scripts/map_builder.gd")
const Audio := preload("res://scripts/audio.gd")
const Hud := preload("res://scripts/mobile_hud.gd")
const UI := preload("res://scripts/ui.gd")
const Story := preload("res://scripts/story.gd")
const SettingsUI := preload("res://scripts/settings_ui.gd")
const Reader := preload("res://scripts/reader_ui.gd")
const PREVIEWS := ["desa", "hutan", "kuburan"]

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

func _ready() -> void:
    get_tree().paused = false
    SaveManager.apply_graphics(get_viewport())
    var data: Dictionary = SaveManager.load_game() if SaveManager.resume else {}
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
    ghost.setup(player, info["ghost"], SaveManager.difficulty, info["kind"])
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
    for kind in ["beat", "chime", "scream", "cry", "static", "knock", "whisper", "bell0", "bell1", "bell2"]:
        sounds[kind] = Audio.player(self, kind, -5.0)
        sounds[kind].process_mode = Node.PROCESS_MODE_ALWAYS

    apply_settings()
    _enter_step()
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    if data.is_empty():
        _checkpoint()
        show_dialog(story["intro"])

func apply_settings() -> void:
    film.visible = SaveManager.film
    player.camera.far = [45.0, 70.0, 120.0][SaveManager.view]
    ghost.apply_style()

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

func _near_target() -> Dictionary:
    for target in _active_targets():
        if player.global_position.distance_to(target["pos"]) < 2.6:
            return target
    return {}

func interact() -> void:
    var target := _near_target()
    if finished:
        return
    if target.is_empty():
        if builder.toggle_door(player.global_position):
            sounds["knock"].play()
            hud.reach()
        return
    hud.reach()
    SaveManager.buzz(40)
    if current()["type"] == "puzzle":
        _puzzle([])
        return
    var id: String = target["id"]
    used.append(id)
    if props.has(id):
        props[id].queue_free()
        props.erase(id)
    if target.get("wrong", false):
        sounds["scream"].play()
        flicker = 2.5
        ghost.ambush()
        hud.show_message("ITU JEBAKAN! Dia datang!")
        return
    if target.has("note") or target.has("pages"):
        var item := {"name": target["name"], "note": target.get("note", ""), "prop": target["prop"]}
        for key in ["pages", "color"]:
            if target.has(key):
                item[key] = target[key]
        inventory.append(item)
    if target.has("sound"):
        sounds[target["sound"]].play()
    var after := _after_take.bind(target)
    var line: Array = target.get("line", [])
    # Buka dulu bukunya / putar rekamannya, baru misi lanjut.
    if target.has("pages") or target.has("note"):
        _open_item(inventory.back(), after)
    elif not line.is_empty() and (line[0].begins_with("REKAMAN") or line[0].begins_with("RADIO")):
        dialog_done = after
        Reader.tape(_freeze(), line[0], line[1], _play_voice.bind(line[1]), finish_dialog)
    elif not line.is_empty():
        show_dialog([line], after)
    else:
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
    else:
        solve_puzzle(next)

func solve_puzzle(answer: Array) -> void:
    if answer == current()["puzzle"]["answer"]:
        advance()
    else:
        sounds["scream"].play()
        ghost.ambush()
        hud.show_message("SALAH! Dia mendengarmu...")

func _checkpoint() -> void:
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
        if timer <= 0.0:
            complete_timer()
            return
    elif kind == "stare":
        if ghost.lit():
            timer -= delta
        text += " (%d dtk)" % ceili(timer)
        if timer <= 0.0:
            complete_timer()
            return
    elif kind == "exit":
        if data.has("limit"):
            timer -= delta
            text += " (%d dtk)" % ceili(timer)
            if timer <= 0.0:
                _lose("FAJAR TIBA", "Kamu terlambat keluar.")
                return
        if player.global_position.distance_to(info["exit"]) < 2.4:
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
    hud.danger = clampf(1.0 - ghost_distance / 14.0, 0.0, 1.0) if ghost.active else 0.0

    # Senter berkedip saat hantu dekat.
    flicker = maxf(flicker - delta, 0.0)
    player.flicker = (ghost.active and ghost_distance < 7.0) or flicker > 0.0

    beat_timer -= delta
    if hud.danger > 0.05 and beat_timer <= 0.0:
        sounds["beat"].play()
        beat_timer = lerpf(1.3, 0.45, hud.danger)
    event_timer -= delta
    if event_timer <= 0.0:
        event_timer = randf_range(9.0, 20.0)
        _horror_event()
    for node in props.values():
        node.get_child(0).scale = Vector3.ONE * (0.12 + 0.05 * sin(Time.get_ticks_msec() * 0.006))
    if Input.is_action_just_pressed("interact"):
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
            builder.open_door(player.global_position - player.global_transform.basis.z * 7.0)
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
    get_tree().paused = true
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
    box.add_child(UI.label(line[0], 22, UI.RED))
    var words := UI.label(line[1], 24, UI.WHITE)
    words.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(words)
    words.visible_ratio = 0.0
    words.create_tween().tween_property(words, "visible_ratio", 1.0, line[1].length() * 0.03)
    var next := UI.button("LANJUT ▶", true)
    next.size_flags_horizontal = Control.SIZE_SHRINK_END
    box.add_child(next)
    next.pressed.connect(func() -> void:
        if index + 1 < lines.size():
            show_dialog(lines, done, index + 1)
        else:
            finish_dialog())
    if line[0] != "KAMU":
        sounds["static"].play()
    _speak(line[1])

func _speak(text: String) -> void:
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        var voices := DisplayServer.tts_get_voices_for_language("id")
        DisplayServer.tts_stop()
        if not voices.is_empty():
            DisplayServer.tts_speak(text, voices[0], 60, 0.8, 0.9)

func finish_dialog() -> void:
    if not is_instance_valid(overlay):
        return
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        DisplayServer.tts_stop()
    var done := dialog_done
    dialog_done = Callable()
    resume_game()
    if done.is_valid():
        done.call()

func open_bag() -> void:
    if finished or get_tree().paused:
        return
    var buttons: Array = []
    for item in inventory:
        buttons.append([item["name"], _examine.bind(item)])
    buttons.append(["TUTUP", resume_game])
    _show_overlay("TAS", "Ketuk barang untuk memeriksanya." if not inventory.is_empty() else "Tas masih kosong.", buttons, 2)

func _examine(item: Dictionary) -> void:
    _open_item(item, open_bag)

func pause_game() -> void:
    if finished or get_tree().paused:
        return
    _show_overlay("JEDA", "%s\n%s" % [story["title"], current()["text"]],
        [["LANJUT", resume_game], ["PENGATURAN", _settings], ["DARI CHECKPOINT", _reload], ["KE MENU", _to_menu]])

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
    get_tree().paused = false
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _hurt() -> void:
    if finished:
        return
    health -= 0.34
    SaveManager.buzz(350)
    if health <= 0.05:
        health = 0.0
        _lose("KAMU TERTANGKAP", "Jangan pernah berjalan sendirian...")
        return
    sounds["scream"].play()
    ghost.retreat()
    hud.show_message("KAMU DICAKAR! Menjauh!")
    _jumpscare(0.35 + randf() * 0.3, false)

func _jumpscare(duration: float, keep: bool) -> void:
    var layer := CanvasLayer.new()
    layer.layer = 25
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(layer)
    var black := ColorRect.new()
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    black.mouse_filter = Control.MOUSE_FILTER_IGNORE
    black.color = Color(0.12, 0, 0, 0.85)
    layer.add_child(black)
    var face := TextureRect.new()
    face.texture = ghost.texture
    face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    face.mouse_filter = Control.MOUSE_FILTER_IGNORE
    face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(face)
    face.pivot_offset = get_viewport().get_visible_rect().size * Vector2(0.5, 0.25)
    var tween := layer.create_tween()
    tween.tween_property(face, "scale", Vector2(3.0, 3.0), duration).from(Vector2(0.8, 0.8))
    for i in 4:
        tween.tween_property(face, "position", Vector2(34 if i % 2 == 0 else -34, 0), 0.05)
    if not keep:
        tween.tween_callback(layer.queue_free)

func _lose(title: String, text: String) -> void:
    if finished:
        return
    finished = true
    sounds["scream"].play()
    get_tree().paused = true
    hud.visible = false
    _jumpscare(0.35, true)
    await get_tree().create_timer(1.1).timeout
    _show_overlay(title, text, [["DARI CHECKPOINT", _reload], ["KE MENU", _to_menu]])

func _win() -> void:
    if finished:
        return
    finished = true
    won = true
    SaveManager.clear_save()
    SaveManager.unlock(SaveManager.map_id + 1)
    show_dialog(story["ending"], _complete)

func _complete() -> void:
    var buttons: Array = []
    var reward := "Rahasia besar terbongkar. Semua cerita tamat!"
    if SaveManager.map_id < 2:
        reward = "Map baru terbuka: %s" % SaveManager.MAPS[SaveManager.map_id + 1]["name"]
        buttons.append(["MAP BERIKUTNYA", _next_map])
    buttons.append(["KE MENU", _to_menu])
    _show_overlay("MISI SELESAI", reward, buttons)

func _next_map() -> void:
    SaveManager.map_id += 1
    SaveManager.resume = false
    get_tree().paused = false
    get_tree().reload_current_scene()

func _reload() -> void:
    SaveManager.resume = true
    get_tree().paused = false
    get_tree().reload_current_scene()

func _to_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/main.tscn")
