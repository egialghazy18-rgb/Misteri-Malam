extends Node3D

const MapBuilder := preload("res://scripts/map_builder.gd")
const Audio := preload("res://scripts/audio.gd")
const Hud := preload("res://scripts/mobile_hud.gd")
const UI := preload("res://scripts/ui.gd")

var player: CharacterBody3D
var ghost: CharacterBody3D
var hud: Control
var builder = MapBuilder.new()
var info: Dictionary
var offerings := {}
var exit_gate: Node3D
var collected: Array = []
var total := 5
var finished := false
var health := 1.0
var save_timer := 0.0
var beat_timer := 0.0
var overlay: CanvasLayer
var beat: AudioStreamPlayer
var chime: AudioStreamPlayer
var scream: AudioStreamPlayer

func _ready() -> void:
    get_tree().paused = false
    var data: Dictionary = SaveManager.load_game() if SaveManager.resume else {}
    if not data.is_empty():
        SaveManager.map_id = int(data.get("map", 0))
        SaveManager.difficulty = int(data.get("difficulty", 1))
        collected = data.get("collected", [])
        health = float(data.get("health", 1.0))
    info = builder.build(self, SaveManager.map_id)
    player = $Player
    ghost = $Ghost
    player.global_position = data.get("pos", info["spawn"])
    player.set_yaw(float(data.get("yaw", 0.0)))
    ghost.setup(player, info["ghost"], SaveManager.difficulty, info["kind"])
    Engine.max_fps = 60

    var items: Array = info["items"]
    total = items.size()
    for i in total:
        if not collected.has(i):
            offerings[i] = builder.offering(items[i])
    exit_gate = builder.gate(info["exit"])

    var layer := CanvasLayer.new()
    add_child(layer)
    var film := ColorRect.new()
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
    hud.interact_pressed.connect(interact)
    hud.pause_pressed.connect(pause_game)
    hud.crouch_pressed.connect(player.toggle_crouch)
    hud.bag_pressed.connect(open_bag)
    ghost.caught.connect(_hurt)

    Audio.player(self, "drone", -8.0).play()
    beat = Audio.player(self, "beat", 0.0)
    chime = Audio.player(self, "chime", -4.0)
    scream = Audio.player(self, "scream", -2.0)

    if not collected.is_empty():
        ghost.wake_up()
    if collected.size() >= total:
        _open_gate()
    hud.show_message("%s\nCari %d sesajen, lalu keluar lewat gerbang." % [SaveManager.MAPS[SaveManager.map_id]["name"], total])
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _nearest_item() -> int:
    for i in offerings:
        var node: Node3D = offerings[i]
        if player.global_position.distance_to(node.position) < 2.4:
            return i
    return -1

func interact() -> void:
    var i := _nearest_item()
    if finished or i < 0:
        return
    offerings[i].queue_free()
    offerings.erase(i)
    collected.append(i)
    chime.play()
    ghost.wake_up()
    if collected.size() >= total:
        _open_gate()
        hud.show_message("SEMUA SESAJEN TERKUMPUL!\nLARI KE GERBANG!")
    else:
        ghost.speed_up()
        hud.show_message("Sesajen %d/%d... dia makin marah." % [collected.size(), total])
    _save()

func _open_gate() -> void:
    builder.open_gate(exit_gate)

func _objective() -> Vector3:
    if offerings.is_empty():
        return info["exit"]
    var best := Vector3.ZERO
    var best_distance := INF
    for i in offerings:
        var node: Node3D = offerings[i]
        var d := player.global_position.distance_to(node.position)
        if d < best_distance:
            best_distance = d
            best = node.position
    return best

func _process(delta: float) -> void:
    if finished:
        return
    var target := _objective()
    var local := player.to_local(target)
    hud.collected = collected.size()
    hud.total = total
    hud.stamina = player.stamina
    hud.battery = player.battery
    hud.health = health
    hud.crouching = player.crouching
    hud.flash_on = player.flash_on
    hud.bob = player.walk_cycle
    hud.distance = player.global_position.distance_to(target)
    hud.direction = atan2(local.x, -local.z)
    hud.can_take = _nearest_item() >= 0
    var ghost_distance: float = ghost.global_position.distance_to(player.global_position)
    hud.danger = clampf(1.0 - ghost_distance / 14.0, 0.0, 1.0) if ghost.active else 0.0
    beat_timer -= delta
    if hud.danger > 0.05 and beat_timer <= 0.0:
        beat.play()
        beat_timer = lerpf(1.3, 0.45, hud.danger)

    if Input.is_action_just_pressed("interact"):
        interact()
    if offerings.is_empty() and player.global_position.distance_to(info["exit"]) < 2.2:
        _win()
        return
    save_timer += delta
    if save_timer >= 3.0:
        save_timer = 0.0
        _save()

func _save() -> void:
    if not finished:
        SaveManager.save_game({"map": SaveManager.map_id, "difficulty": SaveManager.difficulty,
            "collected": collected, "health": health, "pos": player.global_position, "yaw": player.yaw})

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        pause_game()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        if is_node_ready():
            pause_game()

func _show_overlay(title: String, text: String, buttons: Array) -> void:
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    hud.visible = false
    hud.release_all()
    overlay = CanvasLayer.new()
    overlay.layer = 30
    overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(overlay)
    var box := UI.modal(overlay, title)
    if text != "":
        box.add_child(UI.label(text, 18, UI.WHITE))
    for entry in buttons:
        var button := UI.button(entry[0])
        button.pressed.connect(entry[1])
        box.add_child(button)

func pause_game() -> void:
    if finished or get_tree().paused:
        return
    _save()
    _show_overlay("JEDA", "Sesajen %d/%d" % [collected.size(), total],
        [["LANJUT", resume_game], ["ULANGI MAP", _restart], ["KE MENU", _to_menu]])

func resume_game() -> void:
    overlay.queue_free()
    hud.visible = true
    get_tree().paused = false
    if not OS.has_feature("mobile"):
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _hurt() -> void:
    if finished:
        return
    health -= 0.34
    if health <= 0.05:
        health = 0.0
        _lose()
        return
    scream.play()
    ghost.retreat()
    hud.show_message("KAMU DICAKAR! Menjauh!")
    var flash_layer := CanvasLayer.new()
    add_child(flash_layer)
    var red := ColorRect.new()
    red.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    red.mouse_filter = Control.MOUSE_FILTER_IGNORE
    red.color = Color(0.7, 0.0, 0.0, 0.7)
    flash_layer.add_child(red)
    var tween := flash_layer.create_tween()
    tween.tween_property(red, "color:a", 0.0, 0.8)
    tween.tween_callback(flash_layer.queue_free)

func open_bag() -> void:
    if finished or get_tree().paused:
        return
    _show_overlay("TAS", "Sesajen terkumpul: %d dari %d\nNyawa: %d%%\nBaterai senter: %d%%\n\nTips: jongkok dan matikan senter supaya dia kehilangan jejakmu." % [collected.size(), total, int(health * 100), int(player.battery * 100)],
        [["TUTUP", resume_game]])

func _lose() -> void:
    if finished:
        return
    finished = true
    scream.process_mode = Node.PROCESS_MODE_ALWAYS
    scream.play()
    SaveManager.clear_save()
    _jumpscare()
    await get_tree().create_timer(1.1).timeout
    _show_overlay("KAMU TERTANGKAP", "Jangan pernah berjalan sendirian...", [["COBA LAGI", _restart], ["KE MENU", _to_menu]])

func _jumpscare() -> void:
    get_tree().paused = true
    hud.visible = false
    var layer := CanvasLayer.new()
    layer.layer = 25
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(layer)
    var black := ColorRect.new()
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    black.color = Color(0.03, 0, 0)
    layer.add_child(black)
    var face := TextureRect.new()
    face.texture = ghost.texture
    face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(face)
    face.pivot_offset = get_viewport().get_visible_rect().size * Vector2(0.5, 0.25)
    var tween := layer.create_tween()
    tween.tween_property(face, "scale", Vector2(3.2, 3.2), 0.35).from(Vector2(0.8, 0.8))
    for i in 6:
        tween.tween_property(face, "position", Vector2(30 if i % 2 == 0 else -30, 0), 0.05)

func _win() -> void:
    finished = true
    SaveManager.clear_save()
    _show_overlay("SELAMAT!", "Kamu lolos dari malam ini.", [["MAIN LAGI", _restart], ["KE MENU", _to_menu]])

func _restart() -> void:
    SaveManager.resume = false
    SaveManager.clear_save()
    get_tree().paused = false
    get_tree().reload_current_scene()

func _to_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/main.tscn")
