extends Node

const SAVE_PATH := "user://misteri_malam_save.cfg"
const SETTINGS_PATH := "user://misteri_malam_settings.cfg"

const MAPS := [
    {"name": "DESA TERBENGKALAI", "desc": "Rumah kosong, sumur tua, dan lentera yang masih menyala."},
    {"name": "HUTAN LARANGAN", "desc": "Pohon rapat dan kabut tebal. Gampang tersesat."},
    {"name": "KUBURAN TUA", "desc": "Nisan, kamboja mati, dan cungkup keramat."},
]
const DIFFICULTIES := ["MUDAH", "NORMAL", "SERAM"]

var map_id := 0
var difficulty := 1
var resume := false
var splash_shown := false
var volume := 0.8
var sensitivity := 1.0

func _ready() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SETTINGS_PATH) == OK:
        volume = float(cfg.get_value("settings", "volume", 0.8))
        sensitivity = float(cfg.get_value("settings", "sensitivity", 1.0))
    apply_volume()

func apply_volume() -> void:
    AudioServer.set_bus_volume_db(0, linear_to_db(volume))

func save_settings() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("settings", "volume", volume)
    cfg.set_value("settings", "sensitivity", sensitivity)
    cfg.save(SETTINGS_PATH)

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
