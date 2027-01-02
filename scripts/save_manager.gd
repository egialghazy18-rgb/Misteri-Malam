extends Node
var third_person := true  # kamera belakang: tangan POV disembunyikan

const SAVE_PATH := "user://misteri_malam_save.cfg"
const SETTINGS_PATH := "user://misteri_malam_settings.cfg"

const MAPS := [
    {"name": "DESA TERBENGKALAI", "desc": "Sesajen Terakhir. Cari jejak Pak Karto."},
    {"name": "HUTAN LARANGAN", "desc": "Jangan Menengok. Cari penjaga hutan."},
    {"name": "KUBURAN TUA", "desc": "Nama yang Belum Mati. Bongkar rahasia makam."},
    {"name": "RUMAH SAKIT", "desc": "Pasien Kamar Tujuh. Suster itu masih berjaga."},
]
const DIFFICULTIES := ["MUDAH", "NORMAL", "SERAM"]

var map_id := 0
var difficulty := 1
var resume := false
var splash_shown := false
var volume := 0.8
var sensitivity := 1.0
var unlocked := 0
var quality := 1
var fps := 60
var show_fps := false
var res_scale := 0.8
var density := 1.0
var view := 1
var film := true
var hands := true
var vibrate := true
var brightness := 1.0
var player_name := "Pemain"
var gender := 0
var tutorial_done := false

const EXTRA := ["quality", "fps", "show_fps", "res_scale", "density", "view", "film", "hands", "vibrate", "brightness", "player_name", "gender", "tutorial_done"]

func _ready() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SETTINGS_PATH) == OK:
        volume = float(cfg.get_value("settings", "volume", 0.8))
        sensitivity = float(cfg.get_value("settings", "sensitivity", 1.0))
        unlocked = int(cfg.get_value("settings", "unlocked", 0))
        for key in EXTRA:
            set(key, cfg.get_value("settings", key, get(key)))
    apply_volume()
    apply_graphics(get_viewport())

func apply_volume() -> void:
    AudioServer.set_bus_volume_db(0, linear_to_db(volume))

func apply_graphics(viewport: Viewport) -> void:
    Engine.max_fps = fps
    viewport.scaling_3d_scale = res_scale
    RenderingServer.global_shader_parameter_set("exposure", brightness)

func buzz(ms: int) -> void:
    if vibrate:
        Input.vibrate_handheld(ms)

func save_settings() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("settings", "volume", volume)
    cfg.set_value("settings", "sensitivity", sensitivity)
    cfg.set_value("settings", "unlocked", unlocked)
    for key in EXTRA:
        cfg.set_value("settings", key, get(key))
    cfg.save(SETTINGS_PATH)

func unlock(map: int) -> void:
    if map > unlocked and map < MAPS.size():
        unlocked = map
        save_settings()

func has_save() -> bool:
    return not load_game().is_empty()

func clear_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func save_game(data: Dictionary) -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game", "data", data)
    cfg.save(SAVE_PATH)

func load_game() -> Dictionary:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return {}
    var data = cfg.get_value("game", "data", {})
    return data if data is Dictionary else {}
