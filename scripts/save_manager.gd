extends Node

const SAVE_PATH := "user://misteri_malam_save.cfg"
const SETTINGS_PATH := "user://misteri_malam_settings.cfg"

func has_save() -> bool:
    return FileAccess.file_exists(SAVE_PATH)

func clear_save() -> void:
    if has_save():
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

func save_position(pos: Vector3) -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("game", "player_x", pos.x)
    cfg.set_value("game", "player_y", pos.y)
    cfg.set_value("game", "player_z", pos.z)
    cfg.save(SAVE_PATH)

func load_position() -> Vector3:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return Vector3(0, 1, 4)
    return Vector3(
        cfg.get_value("game", "player_x", 0.0),
        cfg.get_value("game", "player_y", 1.0),
        cfg.get_value("game", "player_z", 4.0)
    )

func save_volume(value: float) -> void:
    var cfg := ConfigFile.new()
    cfg.load(SETTINGS_PATH)
    cfg.set_value("settings", "volume", value)
    cfg.save(SETTINGS_PATH)

func get_volume() -> float:
    var cfg := ConfigFile.new()
    if cfg.load(SETTINGS_PATH) != OK:
        return 0.8
    return float(cfg.get_value("settings", "volume", 0.8))
