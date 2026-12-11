# Stage 7 audio manager: real sounds.
#
# SOURCES:
# - Build-32 (his verdict on build-31: «اصوات السيارات لا تعجبني»):
#   EVERY vehicle now has its own idle + drive sound pair, crossfaded
#   by engine load (standing = idle character, gassing/rolling =
#   drive character, pitch follows throttle+speed, per-press rev
#   kept from build-29).
#   - Lorry: the user's own two files, used as-is («هذان صوتا
#     اللوري») — truck_idle_loop (تقسيمة) + truck_rev_turbo, copied
#     into audio/lorry_idle.wav / lorry_drive.wav with only a
#     loop-point crossfade (0.30 s / 0.40 s) so they loop cleanly.
#   - Other eight: ORIGINAL synthesis (tools/gen_vehicle_sounds.py),
#     character researched from car games, nothing copied from any
#     game: أمجاد small petrol buzz, Hilux 81/82/83/80 old petrol
#     growl (each slightly different), Hilux 2005 smoother/newer,
#     كريز diesel-van knock, روزا bus-diesel rumble.
# - Event sounds (coin/click/crash/fuel/rock_hit/...) are synthesized
#   from scratch in tools/gen_audio.py. The old vinish.dev CC BY
#   engine loops (engine_*.wav / engine_arcade_*.wav) are no longer
#   used by the engine system.
#
# Design:
# - Mute + volume live on the Master bus (linear_to_db); muted silences
#   everything, volume scales it. Both persist in save.cfg ("audio"
#   section) — this manager only HOLDS them and emits settings_changed;
#   the scene that owns the SaveManager writes them to disk.
# - Headless / no-audio-server safety: every play call guards on
#   _audio_ok (false when the AudioServer has no buses, or a stream
#   failed to load). Nothing here can crash the game if audio is
#   unavailable — the dummy driver in headless runs just plays silently.
class_name AudioManager
extends Node

signal settings_changed(muted: bool, volume: float)

# Build-32: one voice per vehicle. pitch_lo/pitch_hi = drive-loop
# pitch range from idle-load to full rev (small petrol climbs high,
# big diesel stays deep; the lorry's own rev recording is capped so
# it never chipmunks). idle_vol/drive_vol in dB at full presence.
const ENGINE_VOICES := {
	"bluevan": {"pitch_lo": 0.90, "pitch_hi": 2.10},
	"hilux": {"pitch_lo": 0.85, "pitch_hi": 1.95},
	"hilux80": {"pitch_lo": 0.84, "pitch_hi": 1.92},
	"hilux82": {"pitch_lo": 0.86, "pitch_hi": 1.97},
	"hilux83": {"pitch_lo": 0.83, "pitch_hi": 1.90},
	"hilux84": {"pitch_lo": 0.88, "pitch_hi": 2.05},
	"hyundai": {"pitch_lo": 0.82, "pitch_hi": 1.80},
	"rosa": {"pitch_lo": 0.80, "pitch_hi": 1.65},
	"lorry": {"pitch_lo": 0.85, "pitch_hi": 1.50},
}
const COIN_STREAM := "res://audio/coin.wav"
const FUEL_STREAM := "res://audio/fuel.wav"
const CLICK_STREAM := "res://audio/click.wav"
const CRASH_STREAM := "res://audio/crash.wav"
const ROCK_HIT_STREAM := "res://audio/rock_hit.wav" # build-28 synthesized stone thud/clank
const GAMEOVER_STREAM := "res://audio/gameover.wav"
const LOWFUEL_STREAM := "res://audio/lowfuel.wav"

# FIXES4: coin -6 dB -> -20 dB (WAV also softened 0.55 -> 0.40, so the
# coin is ~17 dB quieter overall); click -10 dB -> -6 dB with a much
# sharper WAV so the tap reads instantly.
const COIN_VOLUME_DB := -20.0
const CLICK_VOLUME_DB := -6.0

var muted := false
var volume := 1.0 # 0.0 .. 1.0, Master-bus scale (not per-sound)

var _audio_ok := false
var _idle_player: AudioStreamPlayer # build-32 idle character loop
var _drive_player: AudioStreamPlayer # build-32 drive character loop
var _coin_players: Array[AudioStreamPlayer] = []
var _coin_next := 0
var _fuel_player: AudioStreamPlayer
var _click_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _land_player: AudioStreamPlayer # soft landing thud (crash stream, quiet)
var _rock_hit_player: AudioStreamPlayer # build-28 rock collision
var _gameover_player: AudioStreamPlayer
var _lowfuel_player: AudioStreamPlayer

var _engine_vehicle := ""
var _engine_wanted := false
var _throttle_env := 0.0 # build-29: fast throttle envelope (rev layer)
var _throttle_blip := 0.0 # build-29: extra transient on each fresh press
var _prev_gas := false
var _engine_load := 0.0 # build-32: 0 = idle sound, 1 = full drive sound
var _drive_on := false # build-32: crossfade state, for the log line
# Play counts, for the --test-audio hook (verification, not gameplay).
var plays := {"coin": 0, "fuel": 0, "click": 0, "crash": 0,
	"gameover": 0, "lowfuel": 0, "land": 0, "rock_hit": 0}


func _ready() -> void:
	# No audio server at all (no buses) means no audio, not a crash.
	_audio_ok = AudioServer.get_bus_count() > 0
	if not _audio_ok:
		print("[AUDIO] no audio server buses — sounds disabled (game unaffected)")
		return
	_idle_player = _make_player("res://audio/hilux_idle.wav", -30.0)
	_set_engine_loop(_idle_player, "res://audio/hilux_idle.wav")
	_drive_player = _make_player("res://audio/hilux_drive.wav", -30.0)
	_set_engine_loop(_drive_player, "res://audio/hilux_drive.wav")
	for i in 3:
		var p := _make_player(COIN_STREAM, COIN_VOLUME_DB)
		if p != null:
			_coin_players.append(p)
	_fuel_player = _make_player(FUEL_STREAM, -6.0)
	_click_player = _make_player(CLICK_STREAM, CLICK_VOLUME_DB)
	_crash_player = _make_player(CRASH_STREAM, -4.0)
	_land_player = _make_player(CRASH_STREAM, -18.0)
	_rock_hit_player = _make_player(ROCK_HIT_STREAM, -10.0)
	_gameover_player = _make_player(GAMEOVER_STREAM, -6.0)
	_lowfuel_player = _make_player(LOWFUEL_STREAM, -10.0)
	_apply_bus_volume()
	print("[AUDIO] ready muted=%s volume=%.2f" % [str(muted), volume])


func _make_player(stream_path: String, vol_db: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(stream_path):
		print("[AUDIO] WARNING missing stream %s" % stream_path)
		return null
	var player := AudioStreamPlayer.new()
	player.stream = load(stream_path)
	player.volume_db = vol_db
	player.bus = "Master"
	add_child(player)
	return player


# Point an engine player at a loop WAV and make it loop seamlessly.
# Synthesized loops are 3.0 s, the lorry pair is 2.31 s / 4.60 s —
# loop_end comes from the stream's real length either way.
func _set_engine_loop(player: AudioStreamPlayer, stream_path: String) -> void:
	if player == null or not ResourceLoader.exists(stream_path):
		print("[AUDIO] WARNING missing engine stream %s" % stream_path)
		return
	var wav: AudioStreamWAV = load(stream_path)
	if wav == null:
		print("[AUDIO] WARNING could not load engine stream %s" % stream_path)
		return
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	player.stream = wav


func _apply_bus_volume() -> void:
	if not _audio_ok:
		return
	var db: float = -80.0 if muted else linear_to_db(maxf(volume, 0.001))
	AudioServer.set_bus_volume_db(0, db)


func set_muted(value: bool) -> void:
	if value == muted:
		return
	muted = value
	if muted:
		_stop_engine_player()
	_apply_bus_volume()
	settings_changed.emit(muted, volume)
	print("[AUDIO] muted=%s" % str(muted))


func toggle_muted() -> void:
	set_muted(not muted)


func set_volume(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, volume):
		return
	volume = value
	_apply_bus_volume()
	settings_changed.emit(muted, volume)
	print("[AUDIO] volume=%.2f" % volume)


# --- engine ---------------------------------------------------------------
# Build-32: every vehicle has its own idle + drive pair
# (audio/<vehicle>_idle.wav / <vehicle>_drive.wav). Switching vehicle
# swaps both loops. Unknown ids fall back to the Hilux voice.
func set_engine_vehicle(vehicle_id: String) -> void:
	_engine_vehicle = vehicle_id if ENGINE_VOICES.has(vehicle_id) else "hilux"
	_engine_wanted = false
	_engine_load = 0.0
	_drive_on = false
	_stop_engine_player()
	_set_engine_loop(_idle_player, "res://audio/%s_idle.wav" % _engine_vehicle)
	_set_engine_loop(_drive_player, "res://audio/%s_drive.wav" % _engine_vehicle)
	print("[AUDIO] engine vehicle=%s idle=%s_idle.wav drive=%s_drive.wav" % [
		_engine_vehicle, _engine_vehicle, _engine_vehicle])


# Called every frame by main while driving. speed_frac 0..1 (0 = stopped,
# 1 = this vehicle's top speed), gas = throttle held, enabled = false when
# the tank is empty / the run is over / the game is paused.
func update_engine(speed_frac: float, gas: bool, enabled: bool, delta: float) -> void:
	if not _audio_ok:
		return
	if muted:
		return
	if not enabled:
		_engine_wanted = false
		_stop_engine_player()
		return
	_engine_wanted = true
	if _idle_player == null or _drive_player == null:
		return
	# Build-29 (his complaint: repeated gas presses sounded identical):
	# a dedicated throttle layer on top of the speed pitch. The envelope
	# attacks in ~0.15 s on press and falls on release; every fresh press
	# also fires a short blip, so feathering/tapping the pedal audibly
	# revs the engine each time — even at speed.
	if gas and not _prev_gas:
		_throttle_blip = 1.0
	_prev_gas = gas
	var env_rate: float = 16.0 if gas else 7.0
	_throttle_env = move_toward(_throttle_env, 1.0 if gas else 0.0, env_rate * delta)
	_throttle_blip = move_toward(_throttle_blip, 0.0, 4.5 * delta)
	_update_engine_pair(speed_frac, delta)


# Build-32: idle/drive crossfade for every vehicle (generalizes the
# build-31 lorry pair). Standing / barely moving, the idle character
# is what you hear; pressing gas or rolling fades the drive sound in
# over it (load = throttle + speed + the per-press blip, so
# feathering the pedal still revs audibly). Both loops keep playing
# through the crossfade (the quiet side sits at -30 dB) so there is
# never a gap or a restart click. Idle pitch rises a touch on a
# blip; drive pitch follows rev inside the vehicle's own range.
func _update_engine_pair(speed_frac: float, delta: float) -> void:
	var voice: Dictionary = ENGINE_VOICES.get(_engine_vehicle, ENGINE_VOICES["hilux"])
	var load_target: float = clampf(0.62 * _throttle_env \
		+ 0.55 * speed_frac + 0.35 * _throttle_blip, 0.0, 1.0)
	var rate: float = 2.4 if load_target > _engine_load else 1.5
	_engine_load = move_toward(_engine_load, load_target, rate * delta)
	var blend: float = 1.0 - exp(-14.0 * delta)
	var idle_vol: float = lerpf(-13.0, -30.0, _engine_load)
	var drive_vol: float = lerpf(-30.0, -7.5, _engine_load) \
		+ 2.5 * _throttle_env + 1.5 * _throttle_blip
	_idle_player.volume_db = lerpf(_idle_player.volume_db, idle_vol, blend)
	_drive_player.volume_db = lerpf(_drive_player.volume_db,
		minf(drive_vol, -3.0), blend)
	_idle_player.pitch_scale = lerpf(_idle_player.pitch_scale,
		0.96 + 0.10 * _throttle_env + 0.06 * _throttle_blip, blend)
	var rev: float = clampf(speed_frac + 0.18 * _throttle_env, 0.0, 1.0)
	var drive_pitch: float = clampf(lerpf(float(voice["pitch_lo"]),
		float(voice["pitch_hi"]), rev) \
		* (1.0 + 0.16 * _throttle_env + 0.10 * _throttle_blip), 0.6, 2.8)
	_drive_player.pitch_scale = lerpf(_drive_player.pitch_scale,
		drive_pitch, blend)
	if not _idle_player.playing:
		_idle_player.play()
	if not _drive_player.playing:
		_drive_player.play()
	var drive_on: bool = _engine_load > 0.5
	if drive_on != _drive_on:
		_drive_on = drive_on
		print("[AUDIO] engine sound -> %s vehicle=%s load=%.2f idle_vol=%.1f drive_vol=%.1f drive_pitch=%.2f" % [
			"drive" if drive_on else "idle", _engine_vehicle, _engine_load,
			_idle_player.volume_db, _drive_player.volume_db,
			_drive_player.pitch_scale])


func stop_engine() -> void:
	_engine_wanted = false
	_stop_engine_player()


# Stop every player (used before an abrupt autotest quit so no stream is
# still mid-playback when the process exits — otherwise Godot logs
# "resources still in use" for the playing WAVs at exit).
func stop_all() -> void:
	stop_engine()
	for p in _coin_players:
		if p.playing:
			p.stop()
	for p in [_fuel_player, _click_player, _crash_player, _land_player,
			_rock_hit_player, _gameover_player, _lowfuel_player,
			_idle_player, _drive_player]:
		if p != null and p.playing:
			p.stop()


# Release the WAV stream refs held by the players (autotest quit only).
# Freeing the players themselves here segfaulted Godot on shutdown
# (Dummy audio driver teardown), so the nodes stay alive and only the
# stream references are dropped — that is what the exit log counts.
func release_streams() -> void:
	var players: Array[AudioStreamPlayer] = []
	players.append_array(_coin_players)
	for p in [_fuel_player, _click_player, _crash_player,
			_land_player, _rock_hit_player, _gameover_player, _lowfuel_player,
			_idle_player, _drive_player]:
		players.append(p)
	for p in players:
		if p != null:
			p.stop()
			p.stream = null


func _stop_engine_player() -> void:
	_throttle_env = 0.0
	_throttle_blip = 0.0
	_prev_gas = false
	_engine_load = 0.0
	_drive_on = false
	for p in [_idle_player, _drive_player]:
		if p != null and p.playing:
			p.stop()


func engine_playing() -> bool:
	if muted:
		return false
	return _idle_player != null and _idle_player.playing


func engine_pitch() -> float:
	var p: AudioStreamPlayer = _drive_player if _drive_on else _idle_player
	return 0.0 if p == null else p.pitch_scale


func throttle_env() -> float:
	return _throttle_env


func engine_volume_db() -> float:
	var p: AudioStreamPlayer = _drive_player if _drive_on else _idle_player
	return 0.0 if p == null else p.volume_db


# The current vehicle's voice id and idle loop path — for logs and
# the --test-audio hook.
func engine_class() -> String:
	return _engine_vehicle


func engine_stream_path() -> String:
	return "res://audio/%s_idle.wav" % _engine_vehicle


# --- event sounds -----------------------------------------------------------
# FIXES4 — click latency, and how to bind a button (UI worker: call this
# ONCE per button, right after creating it, instead of connecting
# play_click() by hand and instead of calling audio.play_click() inside
# the button's own handler — doing both plays the click twice):
#   audio.bind_click(my_button)
# What it does: (1) sets the button to ACTION_MODE_BUTTON_PRESS so
# `pressed` fires the moment the finger/mouse goes DOWN instead of on
# release — the release default is what made the click sound ~100-300 ms
# late on touch; (2) connects play_click() to `pressed`, so the sound
# comes from the preloaded player created in _ready (no load, no
# per-click player creation — play() on an already-playing player just
# restarts it from position 0). The scene-change handlers that wait
# 0.12 s after play_click() still work unchanged: the click starts on
# press-down and the scene changes 0.12 s later.
# Buttons that already call audio.play_click() in their handler MUST
# have that call removed when bound, or the click sounds twice.
# See FIXES4_SOUNDS_NOTES.md §5 for the exact call sites.
func bind_click(button: BaseButton) -> void:
	if button == null:
		return
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	if not button.pressed.is_connected(play_click):
		button.pressed.connect(play_click)


func _play(player: AudioStreamPlayer, kind: String) -> void:
	if not _audio_ok or muted or player == null:
		return
	player.play()
	plays[kind] = int(plays.get(kind, 0)) + 1


func play_coin() -> void:
	if _coin_players.is_empty():
		return
	var p: AudioStreamPlayer = _coin_players[_coin_next % _coin_players.size()]
	_coin_next += 1
	_play(p, "coin")


func play_fuel() -> void:
	_play(_fuel_player, "fuel")


func play_click() -> void:
	_play(_click_player, "click")


func play_crash() -> void:
	_play(_crash_player, "crash")


func play_land() -> void:
	_play(_land_player, "land")


# Build-28: strength 0..1 from impact speed — louder and slightly
# deeper on a hard hit, a dull tap on a gentle one.
func play_rock_hit(strength: float) -> void:
	if _rock_hit_player == null:
		return
	var s: float = clampf(strength, 0.0, 1.0)
	_rock_hit_player.volume_db = lerpf(-16.0, -3.0, s)
	_rock_hit_player.pitch_scale = lerpf(1.12, 0.88, s)
	_play(_rock_hit_player, "rock_hit")


func play_gameover() -> void:
	_play(_gameover_player, "gameover")


func play_low_fuel() -> void:
	_play(_lowfuel_player, "lowfuel")
