extends Node
# Suara mic: diperkecil ke 11 kHz, 8 bit (mu-law), diputar di HP teman.

const RATE := 11025.0

var mic_on := true
var running := false
var capture: AudioEffectCapture
var source: AudioStreamPlayer
var speakers := {}  # id -> AudioStreamPlayer
var talking := {}   # id -> detik tersisa

func start() -> void:
    if running or DisplayServer.get_name() == "headless":
        return
    running = true
    if OS.get_name() == "Android":
        OS.request_permission("RECORD_AUDIO")
    var bus := AudioServer.get_bus_index("Mic")
    if bus < 0:
        AudioServer.add_bus()
        bus = AudioServer.bus_count - 1
        AudioServer.set_bus_name(bus, "Mic")
        AudioServer.set_bus_mute(bus, true)
        AudioServer.add_bus_effect(bus, AudioEffectCapture.new())
    capture = AudioServer.get_bus_effect(bus, 0)
    source = AudioStreamPlayer.new()
    source.stream = AudioStreamMicrophone.new()
    source.bus = "Mic"
    add_child(source)
    source.play()
    # Kalau izin baru diberikan, mic perlu dinyalakan ulang.
    if not get_tree().on_request_permissions_result.is_connected(_permission):
        get_tree().on_request_permissions_result.connect(_permission)

func _permission(permission: String, granted: bool) -> void:
    if granted and permission.ends_with("RECORD_AUDIO") and is_instance_valid(source):
        source.stop()
        source.play()

func stop() -> void:
    running = false
    if is_instance_valid(source):
        source.queue_free()
    for node in speakers.values():
        node.queue_free()
    speakers.clear()
    talking.clear()

func forget(id: int) -> void:
    if speakers.has(id):
        speakers[id].queue_free()
        speakers.erase(id)
    talking.erase(id)

func set_volume(id: int, amount: float) -> void:
    if speakers.has(id):
        speakers[id].volume_db = linear_to_db(clampf(amount, 0.05, 1.0))

static func encode(x: float) -> int:
    var y := signf(x) * log(1.0 + 255.0 * minf(absf(x), 1.0)) / log(256.0)
    return clampi(roundi(y * 127.0) + 128, 0, 255)

static func decode(b: int) -> float:
    var y := (b - 128) / 127.0
    return signf(y) * (pow(256.0, absf(y)) - 1.0) / 255.0

func _process(delta: float) -> void:
    for id in talking.keys():
        talking[id] = float(talking[id]) - delta
        if talking[id] <= 0.0:
            talking.erase(id)
    if not running or capture == null:
        return
    var ratio := AudioServer.get_mix_rate() / RATE
    var available := capture.get_frames_available()
    if available < int(AudioServer.get_mix_rate() * 0.06):
        return
    var frames := capture.get_buffer(available)
    if not mic_on:
        return
    var count := mini(int(frames.size() / ratio), 1200)
    var data := PackedByteArray()
    data.resize(count)
    var peak := 0.0
    for i in count:
        var s := frames[int(i * ratio)].x
        peak = maxf(peak, absf(s))
        data[i] = encode(s * 1.6)
    # Diam tidak dikirim.
    if peak > 0.015:
        get_parent().send_voice(data)

func hear(id: int, data: PackedByteArray) -> void:
    if not running or data.size() > 1300:
        return
    if not speakers.has(id):
        var player := AudioStreamPlayer.new()
        var stream := AudioStreamGenerator.new()
        stream.mix_rate = RATE
        stream.buffer_length = 0.4
        player.stream = stream
        add_child(player)
        player.play()
        speakers[id] = player
    var playback: AudioStreamGeneratorPlayback = speakers[id].get_stream_playback()
    var room := mini(data.size(), playback.get_frames_available())
    for i in room:
        var s := decode(data[i])
        playback.push_frame(Vector2(s, s))
    talking[id] = 0.3
