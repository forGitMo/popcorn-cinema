extends Node
## Spieler-Einstellungen (Autoload "Settings"), gespeichert in user://settings.cfg.

## Per preload statt über den globalen Klassennamen: Autoloads laden vor allem anderen,
## und ein veralteter Klassen-Cache im .godot-Ordner darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")

signal changed

const PATH := "user://settings.cfg"

var mouse_sensitivity := 1.0
var master_volume := 0.8
var fullscreen := false
var vsync := true
## Steuerungs-Übersicht im HUD (H schaltet um).
var show_help := true
## Aussehen der eigenen Figur (siehe Appearance). Leer = noch nie gestaltet.
var appearance := {}


func _ready() -> void:
	load_settings()
	apply()


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(0, master_volume <= 0.001)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("ui", "show_help", show_help)
	if not appearance.is_empty():
		cfg.set_value("character", "appearance", appearance)
	cfg.save(PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	mouse_sensitivity = clampf(cfg.get_value("input", "mouse_sensitivity", 1.0), 0.2, 3.0)
	master_volume = clampf(cfg.get_value("audio", "master_volume", 0.8), 0.0, 1.0)
	fullscreen = cfg.get_value("video", "fullscreen", false)
	vsync = cfg.get_value("video", "vsync", true)
	show_help = cfg.get_value("ui", "show_help", true)
	var saved = cfg.get_value("character", "appearance", {})
	appearance = _Appearance.sanitize(saved) if saved is Dictionary and not saved.is_empty() else {}
