extends RefCounted
# Semua suara dibuat lewat kode, jadi tidak perlu file audio.

const RATE := 22050

static func make(kind: String) -> AudioStreamWAV:
    var seconds: float = {"drone": 6.0, "beat": 0.45, "chime": 0.8, "scream": 1.1, "step": 0.12}[kind]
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
    node.stream = make(kind)
    node.volume_db = db
    parent.add_child(node)
    return node
