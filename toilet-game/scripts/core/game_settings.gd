class_name GameSettings
extends RefCounted

enum Difficulty {
	EASY = 0,
	MEDIUM = 1,
	HARD = 2,
}

const SETTINGS_PATH := "user://lobby_settings.cfg"
const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"

static var _cached: ConfigFile

var master_volume := 100.0
var music_volume := 85.0
var sfx_volume := 100.0
var muted := false
var rotate_lobby_map := true
var difficulty: Difficulty = Difficulty.MEDIUM
var code_font_size := 16


static func load_or_default() -> GameSettings:
	ensure_audio_buses()
	var settings := GameSettings.new()
	var cfg := _get_config()
	settings.master_volume = clampf(float(cfg.get_value("audio", "master_volume", 100.0)), 0.0, 100.0)
	settings.music_volume = clampf(float(cfg.get_value("audio", "music_volume", 85.0)), 0.0, 100.0)
	settings.sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 100.0)), 0.0, 100.0)
	settings.muted = bool(cfg.get_value("audio", "muted", false))
	settings.rotate_lobby_map = bool(cfg.get_value("lobby", "rotate_map", true))
	var diff_val := clampi(int(cfg.get_value("gameplay", "difficulty", 1)), 0, 2)
	settings.difficulty = difficulty_from_int(diff_val)
	settings.code_font_size = clampi(int(cfg.get_value("gameplay", "code_font_size", 16)), 13, 22)
	settings.apply_audio()
	return settings


static func difficulty_from_int(val: int) -> Difficulty:
	match val:
		0:
			return Difficulty.EASY
		2:
			return Difficulty.HARD
		_:
			return Difficulty.MEDIUM


static func difficulty_label(diff: Difficulty) -> String:
	match diff:
		Difficulty.EASY:
			return "Easy"
		Difficulty.HARD:
			return "Hard"
		_:
			return "Medium"


func save() -> void:
	var cfg := _get_config()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("lobby", "rotate_map", rotate_lobby_map)
	cfg.set_value("gameplay", "difficulty", int(difficulty))
	cfg.set_value("gameplay", "code_font_size", code_font_size)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Could not save settings: %s" % error_string(err))


func apply_audio() -> void:
	ensure_audio_buses()
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted or master_volume <= 0.0)
		AudioServer.set_bus_volume_linear(master_idx, maxf(master_volume / 100.0, 0.0001))

	var music_idx := AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, music_volume <= 0.0)
		AudioServer.set_bus_volume_linear(music_idx, maxf(music_volume / 100.0, 0.0001))

	var sfx_idx := AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.0)
		AudioServer.set_bus_volume_linear(sfx_idx, maxf(sfx_volume / 100.0, 0.0001))


func get_time_range() -> Vector2i:
	match difficulty:
		Difficulty.EASY:
			return Vector2i(45, 53)
		Difficulty.HARD:
			return Vector2i(22, 25)
		_:
			return Vector2i(31, 37)


func get_stamina_range() -> Vector2i:
	match difficulty:
		Difficulty.EASY:
			return Vector2i(42, 50)
		Difficulty.HARD:
			return Vector2i(21, 24)
		_:
			return Vector2i(29, 35)


func get_difficulty_summary() -> String:
	match difficulty:
		Difficulty.EASY:
			return "45–53s · 42–50 Stamina"
		Difficulty.HARD:
			return "22–25s · 21–24 Stamina"
		_:
			return "31–37s · 29–35 Stamina"


func get_difficulty_name() -> String:
	return difficulty_label(difficulty)


static func ensure_audio_buses() -> void:
	# Web sample playback can lose its Master output when add_bus() appends buses.
	# Growing bus_count keeps the JavaScript and engine bus order in sync.
	if AudioServer.get_bus_index(BUS_MUSIC) == -1:
		var idx := AudioServer.bus_count
		AudioServer.bus_count = idx + 1
		AudioServer.set_bus_name(idx, BUS_MUSIC)
		AudioServer.set_bus_send(idx, BUS_MASTER)
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		var idx := AudioServer.bus_count
		AudioServer.bus_count = idx + 1
		AudioServer.set_bus_name(idx, BUS_SFX)
		AudioServer.set_bus_send(idx, BUS_MASTER)


static func configure_audio_player(player: AudioStreamPlayer) -> void:
	# Godot's Web Sample path can go silent with multiple buses on iPadOS.
	# Keep low-latency Sample playback on desktop Web; use the engine mixer on touch Web.
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM


static func _get_config() -> ConfigFile:
	if _cached == null:
		_cached = ConfigFile.new()
		_cached.load(SETTINGS_PATH)
	return _cached
