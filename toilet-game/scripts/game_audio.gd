class_name GameAudio
extends Node

const NORMAL_MUSIC := "res://audio/music/normal-background.mp3"
const URGENT_MUSIC := "res://audio/music/When-time-and-stamina-are-running-out.mp3"
const WALK_SOUND := "res://audio/sfx/walk on grass 1.mp3"
const WATER_SOUND := "res://audio/sfx/Swim 2.mp3"
const BUMP_SOUND := "res://audio/sfx/bumping-into-obstacles.mp3"
const LOSS_SOUND := "res://audio/sfx/Game over 3.mp3"
const WIN_SOUND := "res://audio/sfx/win.mp3"
const CLICK_SOUND := "res://audio/sfx/click.mp3"
const DANGER_PULSE_SOUND := "res://audio/sfx/danger-pulse.wav"
const MUSIC_VOLUME_DB := -14.0
const EFFECT_VOLUME_DB := -8.0
const CLICK_VOLUME_DB := -5.0
const DANGER_VOLUME_DB := -9.5
const END_VOLUME_DB := -5.0
const FADE_SECONDS := 0.65
const LOOP_CROSSFADE_SECONDS := 1.2
const URGENT_THRESHOLD := 0.3
const CRITICAL_THRESHOLD := 0.15
const CRITICAL_UNITS := 5

var _normal: AudioStreamPlayer
var _normal_next: AudioStreamPlayer
var _urgent: AudioStreamPlayer
var _urgent_next: AudioStreamPlayer
var _walk: AudioStreamPlayer
var _water: AudioStreamPlayer
var _bump: AudioStreamPlayer
var _win: AudioStreamPlayer
var _loss: AudioStreamPlayer
var _click: AudioStreamPlayer
var _danger: AudioStreamPlayer
var _current_music: AudioStreamPlayer
var _music_tween: Tween
var _danger_active := false
var _danger_urgency := 0.0
var _danger_timer := 0.0


func _ready() -> void:
	GameSettings.ensure_audio_buses()
	_normal = _make_player("NormalMusic", NORMAL_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC)
	_normal_next = _make_player("NormalMusicNext", NORMAL_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC)
	_urgent = _make_player("UrgentMusic", URGENT_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC)
	_urgent_next = _make_player("UrgentMusicNext", URGENT_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC)
	_walk = _make_player("WalkSound", WALK_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_water = _make_player("WaterSound", WATER_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_bump = _make_player("BumpSound", BUMP_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_win = _make_player("WinSound", WIN_SOUND, END_VOLUME_DB, GameSettings.BUS_SFX)
	_loss = _make_player("LossSound", LOSS_SOUND, END_VOLUME_DB, GameSettings.BUS_SFX)
	_click = _make_player("ClickSound", CLICK_SOUND, CLICK_VOLUME_DB, GameSettings.BUS_SFX)
	_danger = _make_wav_player("DangerPulseSound", DANGER_PULSE_SOUND, DANGER_VOLUME_DB, GameSettings.BUS_SFX)


func _process(delta: float) -> void:
	if _danger_active and _danger != null and _danger.stream != null:
		_danger_timer -= delta
		if _danger_timer <= 0.0:
			_danger.pitch_scale = lerpf(0.96, 1.18, _danger_urgency)
			_danger.volume_db = lerpf(DANGER_VOLUME_DB - 2.0, DANGER_VOLUME_DB + 1.5, _danger_urgency)
			_danger.play()
			_danger_timer = lerpf(0.92, 0.56, _danger_urgency)

	if _current_music == null or _current_music.stream == null:
		return
	if not _current_music.playing:
		_crossfade_to(_loop_partner(_current_music), LOOP_CROSSFADE_SECONDS)
		return
	var loop_start := _current_music.stream.get_length() - LOOP_CROSSFADE_SECONDS
	if _current_music.get_playback_position() >= loop_start:
		_crossfade_to(_loop_partner(_current_music), LOOP_CROSSFADE_SECONDS)


func _exit_tree() -> void:
	_stop_music_tween()
	_danger_active = false
	for player in [_normal, _normal_next, _urgent, _urgent_next, _walk, _water, _bump, _win, _loss, _click, _danger]:
		if player != null:
			player.stop()
			player.stream = null


func start_round() -> void:
	_danger_active = false
	_danger_timer = 0.0
	_win.stop()
	_loss.stop()
	_walk.stop()
	_water.stop()
	_bump.stop()
	if _danger != null:
		_danger.stop()
	if _current_music == null or not _current_music.playing:
		_stop_music_tween()
		_stop_all_music()
		_current_music = null
	_switch_music(_normal)


func update_resources(time_left: int, time_max: int, stamina_left: int, stamina_max: int) -> void:
	if time_left <= 0 or stamina_left <= 0 or _win.playing or _loss.playing:
		_danger_active = false
		if _danger != null:
			_danger.stop()
		return
	var time_ratio := float(time_left) / float(maxi(1, time_max))
	var stamina_ratio := float(stamina_left) / float(maxi(1, stamina_max))
	var min_ratio := minf(time_ratio, stamina_ratio)
	_switch_music(_urgent if min_ratio < URGENT_THRESHOLD else _normal)
	var is_crit := min_ratio <= CRITICAL_THRESHOLD or time_left <= CRITICAL_UNITS or stamina_left <= CRITICAL_UNITS
	if is_crit:
		var unit_u := 1.0 - clampf(float(mini(time_left, stamina_left)) / float(CRITICAL_UNITS + 1), 0.0, 1.0)
		var ratio_u := 1.0 - clampf(min_ratio / CRITICAL_THRESHOLD, 0.0, 1.0)
		_danger_urgency = clampf(maxf(unit_u, ratio_u), 0.15, 1.0)
		if not _danger_active:
			_danger_active = true
			_danger_timer = 0.08
	else:
		_danger_active = false
		_danger_urgency = 0.0


func play_click(pitch := 1.0) -> void:
	if _click != null and _click.stream != null:
		_click.pitch_scale = pitch
		_click.play()


func play_walk() -> void:
	_play_if_idle(_walk)


func play_water() -> void:
	_play_if_idle(_water)


func play_bump() -> void:
	_play_if_idle(_bump)


func play_win() -> void:
	_stop_gameplay_audio()
	if _win.stream != null:
		_win.play()


func play_loss() -> void:
	_stop_gameplay_audio()
	if _loss.stream != null:
		_loss.play()


func _make_player(node_name: String, path: String, volume: float, bus_name: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	GameSettings.configure_audio_player(player)
	player.name = node_name
	player.volume_db = volume
	player.bus = bus_name
	add_child(player)
	if not ResourceLoader.exists(path):
		push_warning("Audio file missing: " + path)
		return player
	var stream := load(path) as AudioStreamMP3
	if stream != null:
		stream.loop = false
		player.stream = stream
	return player


func _make_wav_player(node_name: String, path: String, volume: float, bus_name: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	GameSettings.configure_audio_player(player)
	player.name = node_name
	player.volume_db = volume
	player.bus = bus_name
	add_child(player)
	if ResourceLoader.exists(path):
		var imported := load(path) as AudioStream
		if imported != null:
			player.stream = imported
			return player
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		player.stream = AudioStreamWAV.load_from_file(abs_path)
	return player


func _play_if_idle(player: AudioStreamPlayer) -> void:
	if player.stream != null and not player.playing:
		player.play()


func _switch_music(next_music: AudioStreamPlayer) -> void:
	if next_music == null or next_music.stream == null:
		return
	if _current_music != null and _same_track(_current_music, next_music):
		if not _current_music.playing:
			_crossfade_to(_loop_partner(_current_music), LOOP_CROSSFADE_SECONDS)
		return
	_crossfade_to(next_music, FADE_SECONDS)


func _crossfade_to(next_music: AudioStreamPlayer, seconds: float) -> void:
	_stop_music_tween()
	var previous := _current_music
	for player in [_normal, _normal_next, _urgent, _urgent_next]:
		if player != previous:
			player.stop()
	_current_music = next_music
	next_music.volume_linear = 0.0
	next_music.play()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(next_music, "volume_linear", db_to_linear(MUSIC_VOLUME_DB), seconds)
	if previous != null and previous.playing:
		_music_tween.tween_property(previous, "volume_linear", 0.0, seconds)
		_music_tween.chain().tween_callback(previous.stop)


func _same_track(first: AudioStreamPlayer, second: AudioStreamPlayer) -> bool:
	return (first == _normal or first == _normal_next) == (second == _normal or second == _normal_next)


func _loop_partner(player: AudioStreamPlayer) -> AudioStreamPlayer:
	if player == _normal:
		return _normal_next
	if player == _normal_next:
		return _normal
	if player == _urgent:
		return _urgent_next
	return _urgent


func _stop_all_music() -> void:
	for player in [_normal, _normal_next, _urgent, _urgent_next]:
		player.stop()


func _stop_gameplay_audio() -> void:
	_stop_music_tween()
	_stop_all_music()
	_current_music = null
	_danger_active = false
	_walk.stop()
	_water.stop()
	_bump.stop()
	_win.stop()
	_loss.stop()
	if _danger != null:
		_danger.stop()


func _stop_music_tween() -> void:
	if _music_tween != null and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = null
