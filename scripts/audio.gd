extends RefCounted
# Semua suara dibuat lewat kode, jadi tidak perlu file audio.

const RATE := 22050

static func make(kind: String) -> AudioStreamWAV:
    var seconds: float = {"drone": 6.0, "beat": 0.45, "chime": 0.8, "scream": 1.1, "step": 0.12, "cry": 2.6, "static": 0.7, "knock": 0.9, "whisper": 1.4, "bell0": 1.2, "bell1": 1.2, "bell2": 1.2, "sting": 1.5}[kind]
    var count := int(RATE * seconds)
    var data := PackedByteArray()
    data.resize(count * 2)
    var noise := 0.0
    for i in count:
        var t := float(i) / RATE
        var v := 0.0
        match kind:
            "drone":
                noise = lerpf(noise, randf_range(-1.0, 1.0), 0.02)
                v = sin(TAU * 55.0 * t) * 0.22 + sin(TAU * 58.5 * t) * 0.18 + noise * 0.5 * (0.6 + 0.4 * sin(TAU * t / 6.0))
            "beat":
                var a := exp(-t * 28.0)
                var b := exp(-maxf(t - 0.18, 0.0) * 28.0) if t > 0.18 else 0.0
                v = sin(TAU * 52.0 * t) * (a + b * 0.7) * 0.9
            "chime":
                v = (sin(TAU * 660.0 * t) + sin(TAU * 990.0 * t) * 0.5) * exp(-t * 5.0) * 0.4
            "scream":
                var f := 700.0 + 500.0 * sin(TAU * 7.0 * t) - 300.0 * t
                v = (sin(TAU * f * t) * 0.5 + randf_range(-0.5, 0.5)) * (1.0 - t / seconds)
            "step":
                noise = lerpf(noise, randf_range(-1.0, 1.0), 0.15)
                v = noise * exp(-t * 35.0)
        if kind == "cry":
            var f := 520.0 - 70.0 * fmod(t, 0.65) + sin(TAU * 6.0 * t) * 18.0
            v = sin(TAU * f * t) * absf(sin(PI * t / 0.65)) * (1.0 - t / seconds) * 0.3
        elif kind == "static":
            v = randf_range(-0.18, 0.18) * (1.0 if fmod(t, 0.11) < 0.07 else 0.3)
        elif kind == "sting":
            # Jeritan sumbang + dentuman rendah untuk jumpscare.
            var bend := 1.0 + 0.04 * sin(TAU * 13.0 * t) - 0.12 * t
            var shriek := 0.0
            for f in [830.0, 881.0, 1245.0, 1661.0]:
                shriek += signf(sin(TAU * f * bend * t)) * 0.17
            var boom := sin(TAU * (48.0 - 12.0 * t) * t) * exp(-t * 3.0)
            v = (shriek + randf_range(-0.45, 0.45)) * minf(t * 60.0, 1.0) * (1.0 - t / seconds) + boom
        elif kind == "knock":
            v = sin(TAU * 90.0 * t) * exp(-fmod(t, 0.3) * 30.0) * 0.7
        elif kind == "whisper":
            noise = lerpf(noise, randf_range(-1.0, 1.0), 0.5)
            v = noise * absf(sin(TAU * 2.6 * t)) * sin(PI * t / seconds) * 0.35
        elif kind.begins_with("bell"):
            var pitch: float = [330.0, 494.0, 740.0][int(kind.right(1))]
            v = (sin(TAU * pitch * t) + sin(TAU * pitch * 2.76 * t) * 0.4) * exp(-t * 3.0) * 0.45
        data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = RATE
    wav.data = data
    if kind == "drone":
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_end = count
    return wav

static func player(parent: Node, kind: String, db: float = 0.0) -> AudioStreamPlayer:
    var node := AudioStreamPlayer.new()
    node.stream = _file(kind)
    if node.stream == null:
        node.stream = make(kind)
    node.volume_db = db
    parent.add_child(node)
    return node

# File di assets/sfx (mp3, ogg, atau wav) menggantikan suara sintetis bawaan.
static func _file(kind: String) -> AudioStream:
    for ext in ["mp3", "ogg", "wav"]:
        var path := "res://assets/sfx/%s.%s" % [kind, ext]
        if not ResourceLoader.exists(path):
            continue
        var stream: AudioStream = load(path)
        if kind == "drone":
            if stream is AudioStreamWAV:
                stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
                stream.loop_end = int(stream.get_length() * stream.mix_rate)
            else:
                stream.set("loop", true)
        return stream
    return null
