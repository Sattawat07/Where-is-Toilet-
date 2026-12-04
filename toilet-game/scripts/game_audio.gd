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
const MUSIC_VOLUME_DB := -14.0
const EFFECT_VOLUME_DB := -8.0
const CLICK_VOLUME_DB := -5.0
const END_VOLUME_DB := -5.0
const FADE_SECONDS := 0.65
const URGENT_THRESHOLD := 0.3

var _normal: AudioStreamPlayer
var _urgent: AudioStreamPlayer
var _walk: AudioStreamPlayer
var _water: AudioStreamPlayer
var _bump: AudioStreamPlayer
var _win: AudioStreamPlayer
var _loss: AudioStreamPlayer
var _click: AudioStreamPlayer
var _current_music: AudioStreamPlayer
var _music_tween: Tween


func _ready() -> void:
	GameSettings.ensure_audio_buses()
	_normal = _make_player("NormalMusic", NORMAL_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC, true)
	_urgent = _make_player("UrgentMusic", URGENT_MUSIC, MUSIC_VOLUME_DB, GameSettings.BUS_MUSIC, true)
	_walk = _make_player("WalkSound", WALK_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_water = _make_player("WaterSound", WATER_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_bump = _make_player("BumpSound", BUMP_SOUND, EFFECT_VOLUME_DB, GameSettings.BUS_SFX)
	_win = _make_player("WinSound", WIN_SOUND, END_VOLUME_DB, GameSettings.BUS_SFX)
	_loss = _make_player("LossSound", LOSS_SOUND, END_VOLUME_DB, GameSettings.BUS_SFX)
	_click = _make_player("ClickSound", CLICK_SOUND, CLICK_VOLUME_DB, GameSettings.BUS_SFX)


func _exit_tree() -> void:
	_stop_music_tween()
	for player in [_normal, _urgent, _walk, _water, _bump, _win, _loss, _click]:
		if player != null:
			player.stop()
			player.stream = null


func start_round() -> void:
	_stop_music_tween()
	_win.stop()
	_loss.stop()
	_walk.stop()
	_water.stop()
	_bump.stop()
	_urgent.stop()
	_normal.stop()
	_current_music = null
	_switch_music(_normal)


func update_resources(time_left: int, time_max: int, stamina_left: int, stamina_max: int) -> void:
	if time_left <= 0 or stamina_left <= 0 or _win.playing or _loss.playing:
		return
	var time_ratio := float(time_left) / float(maxi(1, time_max))
	var stamina_ratio := float(stamina_left) / float(maxi(1, stamina_max))
	_switch_music(_urgent if minf(time_ratio, stamina_ratio) < URGENT_THRESHOLD else _normal)


func play_click() -> void:
	if _click != null and _click.stream != null:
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


func _make_player(node_name: String, path: String, volume: float, bus_name: StringName, looped := false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.volume_db = volume
	player.bus = bus_name
	add_child(player)
	if not ResourceLoader.exists(path):
		push_warning("Audio file missing: " + path)
		return player
	var stream := load(path) as AudioStreamMP3
	if stream != null:
		stream.loop = looped
		player.stream = stream
	return player


func _play_if_idle(player: AudioStreamPlayer) -> void:
	if player.stream != null and not player.playing:
		player.play()


func _switch_music(next_music: AudioStreamPlayer) -> void:
	if next_music == null or next_music.stream == null:
		return
	if _current_music == next_music:
		if not next_music.playing:
			next_music.volume_db = MUSIC_VOLUME_DB
			next_music.play()
		return
	_stop_music_tween()
	var previous := _current_music
	_current_music = next_music
	next_music.volume_db = -50.0
	next_music.play()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(next_music, "volume_db", MUSIC_VOLUME_DB, FADE_SECONDS)
	if previous != null and previous.playing:
		_music_tween.tween_property(previous, "volume_db", -50.0, FADE_SECONDS)
		_music_tween.chain().tween_callback(previous.stop)


func _stop_gameplay_audio() -> void:
	_stop_music_tween()
	_normal.stop()
	_urgent.stop()
	_current_music = null
	_walk.stop()
	_water.stop()
	_bump.stop()
	_win.stop()
	_loss.stop()


func _stop_music_tween() -> void:
	if _music_tween != null and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = null
