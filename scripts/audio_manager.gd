# Stage 7 audio manager: real sounds.
#
# SOURCES (FIXES4, 2026-12-06):
# - Engine loops: four real recordings from vinish.dev, CC BY 4.0
#   ("Sound effects by vinish.dev (https://vinish.dev/free-sound-effects),
#   CC BY 4.0" — credit line kept here and in FIXES4_SOUNDS_NOTES.md).
#   Prepared by tools/prepare_engine_loops.py: mono 11025 Hz 2.0 s
#   seamless loops (99.5%+ of the energy is below 500 Hz, so 11025 Hz
#   is transparent and each loop is only 44 KB). Per vehicle class:
#   Hilux family -> old-car idle, vans -> four-cylinder idle,
#   Rosa bus -> diesel-truck idle, lorry -> diesel-truck driving.
#   Freesound was checked too, but every download there needs a login;
#   nothing was taken from social media — no TikTok/Facebook/YouTube
#   clip found had a clear free license, and credit alone is not
#   permission (see FIXES4_SOUNDS_NOTES.md).
# - Everything else is still synthesized from scratch in
#   tools/gen_audio.py (numpy sines + shaped noise, 16-bit mono WAV
#   at 22050 Hz — no recordings, no downloads, no stock audio).
# - Build-31: the lorry gets its own synthesized old-diesel pair
#   (tools/gen_lorry_sounds.py): lorry_idle.wav is the تقسيمة —
#   uneven 4-cylinder idle chug with one weak cylinder — heard while
#   standing / barely moving; lorry_drive.wav is the same diesel
#   under load, pitch-scaled with throttle+speed while driving.
#   update_engine crossfades between them by engine load. Original
#   synthesis only; the TikTok clip the user linked was character
#   reference, nothing was downloaded or copied.
#
# FIXES4 changes:
# - Coin: was FAR too loud. Player -6 dB -> -20 dB AND the WAV
#   amplitude 0.55 -> 0.40, about -17 dB total (~7x quieter).
# - Click latency: the click player was ALREADY preloaded in _ready,
#   so on-demand loading was NOT the cause. Real causes: (1) Godot
#   Button's default action_mode is BUTTON_RELEASE, so `pressed` (and
#   the click) fires on finger/mouse UP, ~100-300 ms after the tap
#   lands on touch — that reads as "the click plays late"; (2) the old
#   click was quiet (-10 dB, peak 0.33) with a soft 8 ms attack, so
#   even on time it was easy to miss. Fix (1) is bind_click() below —
#   the UI worker binds each button once through it; fix (2) is the
#   sharper/louder click.wav (1 ms attack, peak ~0.65, player -6 dB).
#
# Design:
# - The engine loop is a 2 s seamless WAV; its pitch_scale and volume
#   follow speed + throttle every frame (update_engine, called by main).
#   Heavier vehicles get a lower base pitch (see ENGINE_BASE_PITCH).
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

# FIXES4: one engine loop per vehicle CLASS (not per vehicle — the five
# Hiluxes share the old-car idle and differ by base pitch, the two vans
# share the four-cylinder idle). The donkey cart is gone (deleted
# 2026-12-06), so there is no hoof/cart class any more.
const ENGINE_STREAMS := {
	"hilux": "res://audio/engine_hilux.wav",
	"van": "res://audio/engine_van.wav",
	"bus": "res://audio/engine_bus.wav",
	"lorry": "res://audio/engine_lorry.wav",
}
const ENGINE_CLASS_FOR_VEHICLE := {
	"hilux": "hilux",
	"hilux80": "hilux",
	"hilux82": "hilux",
	"hilux83": "hilux",
	"hilux84": "hilux",
	"hyundai": "van",
	"bluevan": "van",
	"rosa": "bus",
	"lorry": "lorry",
}
const COIN_STREAM := "res://audio/coin.wav"
const FUEL_STREAM := "res://audio/fuel.wav"
const CLICK_STREAM := "res://audio/click.wav"
const CRASH_STREAM := "res://audio/crash.wav"
const ROCK_HIT_STREAM := "res://audio/rock_hit.wav" # build-28 synthesized stone thud/clank
# Build-31: lorry-only synthesized old-diesel pair (idle تقسيمة + drive).
const LORRY_IDLE_STREAM := "res://audio/lorry_idle.wav"
const LORRY_DRIVE_STREAM := "res://audio/lorry_drive.wav"
const GAMEOVER_STREAM := "res://audio/gameover.wav"
const LOWFUEL_STREAM := "res://audio/lowfuel.wav"

# FIXES4: coin -6 dB -> -20 dB (WAV also softened 0.55 -> 0.40, so the
# coin is ~17 dB quieter overall); click -10 dB -> -6 dB with a much
# sharper WAV so the tap reads instantly.
const COIN_VOLUME_DB := -20.0
const CLICK_VOLUME_DB := -6.0

const ENGINE_BASE_PITCH := {
	"hilux": 1.00,
	"hilux80": 0.94,
	"hilux82": 0.98,
	"hilux83": 1.02,
	"hilux84": 1.02,
	"hyundai": 0.84,
	"bluevan": 0.92,
	"rosa": 0.74,
	"lorry": 0.68,
}

var muted := false
var volume := 1.0 # 0.0 .. 1.0, Master-bus scale (not per-sound)

var _audio_ok := false
var _engine_player: AudioStreamPlayer
var _lorry_idle_player: AudioStreamPlayer # build-31 تقسيمة idle loop
var _lorry_drive_player: AudioStreamPlayer # build-31 diesel under load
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
var _engine_class := "hilux"
var _engine_stream_path := ""
var _engine_base_pitch := 1.0
var _engine_wanted := false
var _engine_started_logged := false
var _throttle_env := 0.0 # build-29: fast throttle envelope (rev layer)
var _throttle_blip := 0.0 # build-29: extra transient on each fresh press
var _prev_gas := false
var _lorry_load := 0.0 # build-31: 0 = idle تقسيمة, 1 = full drive sound
var _lorry_drive_on := false # build-31: crossfade state, for the log line
# Play counts, for the --test-audio hook (verification, not gameplay).
var plays := {"coin": 0, "fuel": 0, "click": 0, "crash": 0,
	"gameover": 0, "lowfuel": 0, "land": 0, "rock_hit": 0}


func _ready() -> void:
	# No audio server at all (no buses) means no audio, not a crash.
	_audio_ok = AudioServer.get_bus_count() > 0
	if not _audio_ok:
		print("[AUDIO] no audio server buses — sounds disabled (game unaffected)")
		return
	_engine_player = _make_player(ENGINE_STREAMS["hilux"], -16.0)
	_set_engine_loop(_engine_player, ENGINE_STREAMS["hilux"])
	_engine_stream_path = ENGINE_STREAMS["hilux"]
	_lorry_idle_player = _make_player(LORRY_IDLE_STREAM, -30.0)
	_set_engine_loop(_lorry_idle_player, LORRY_IDLE_STREAM)
	_lorry_drive_player = _make_player(LORRY_DRIVE_STREAM, -30.0)
	_set_engine_loop(_lorry_drive_player, LORRY_DRIVE_STREAM)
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
# Engine loops are 2.0 s, the lorry pair is 3.0 s — loop_end comes
# from the stream's real length either way.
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
# FIXES4: the engine sound now follows the vehicle CLASS — the five
# Hiluxes share the old-car idle, the two vans share the four-cylinder
# idle, Rosa gets the diesel-truck idle, the lorry gets the diesel
# driving loop. Switching vehicle swaps the loop (and its base pitch).
func set_engine_vehicle(vehicle_id: String) -> void:
	_engine_vehicle = vehicle_id
	_engine_base_pitch = float(ENGINE_BASE_PITCH.get(vehicle_id, 1.0))
	_engine_wanted = false
	_lorry_load = 0.0
	_lorry_drive_on = false
	_stop_engine_player()
	_engine_class = str(ENGINE_CLASS_FOR_VEHICLE.get(vehicle_id, "hilux"))
	if vehicle_id == "lorry":
		# Build-31: the lorry runs its own idle/drive pair (see
		# _update_lorry_engine); the shared engine player stays off.
		_engine_stream_path = LORRY_IDLE_STREAM
		return
	var stream_path: String = "res://audio/engine_arcade_%s.wav" % vehicle_id
	if not ResourceLoader.exists(stream_path):
		stream_path = str(ENGINE_STREAMS.get(_engine_class, ENGINE_STREAMS["hilux"]))
	if stream_path != _engine_stream_path:
		_engine_stream_path = stream_path
		_set_engine_loop(_engine_player, stream_path)


# Called every frame by main while driving. speed_frac 0..1 (0 = stopped,
# 1 = this vehicle's top speed), gas = throttle held, enabled = false when
# the tank is empty / the run is over / the game is paused.
func update_engine(speed_frac: float, gas: bool, enabled: bool, delta: float) -> void:
	if not _audio_ok:
		return
	if muted:
		return
	var want: bool = enabled
	if not want:
		_engine_wanted = false
		_stop_engine_player()
		return
	_engine_wanted = true
	if _engine_player == null:
		return
	# Build-29 (his complaint: repeated gas presses sounded identical):
	# a dedicated throttle layer on top of the speed pitch. The envelope
	# attacks in ~0.15 s on press and falls on release; every fresh press
	# also fires a short blip, so feathering/tapping the pedal audibly
	# revs the engine each time — even at speed, where the old
	# speed+0.23 term was already clamped at maximum.
	if gas and not _prev_gas:
		_throttle_blip = 1.0
	_prev_gas = gas
	var env_rate: float = 16.0 if gas else 7.0
	_throttle_env = move_toward(_throttle_env, 1.0 if gas else 0.0, env_rate * delta)
	_throttle_blip = move_toward(_throttle_blip, 0.0, 4.5 * delta)
	if _engine_vehicle == "lorry":
		_update_lorry_engine(speed_frac, delta)
		return
	var rev: float = clampf(speed_frac + 0.18 * _throttle_env, 0.0, 1.0)
	# Preserve the vehicle's identity: heavy lorry/Rosa loops stay deeper,
	# while the Hilux family and vans climb higher under throttle.
	var pitch: float = clampf(_engine_base_pitch * lerpf(0.85, 2.35, rev)
		* (1.0 + 0.34 * _throttle_env + 0.20 * _throttle_blip), 0.55, 3.15)
	var blend: float = 1.0 - exp(-18.0 * delta) # fast attack, no lazy glide
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, pitch, blend)
	var target_vol: float = lerpf(-23.0, -9.0, rev) + 5.0 * _throttle_env + 2.5 * _throttle_blip
	_engine_player.volume_db = lerpf(_engine_player.volume_db, minf(target_vol, -2.0), blend)
	if not _engine_player.playing:
		_engine_player.play()
		if not _engine_started_logged:
			_engine_started_logged = true
			print("[AUDIO] engine started vehicle=%s class=%s stream=%s base_pitch=%.2f pitch=%.2f vol_db=%.1f" % [
				_engine_vehicle, _engine_class, _engine_stream_path, _engine_base_pitch, pitch, _engine_player.volume_db])


# Build-31: lorry old-diesel pair. Standing / barely moving, the
# تقسيمة idle chug is what you hear; pressing gas or rolling fades
# the driving diesel in over it (load = throttle + speed + the
# per-press blip, so feathering the pedal still revs audibly).
# Both loops keep playing through the crossfade (the quiet side sits
# at -30 dB, inaudible under the other) so there is never a gap or
# a restart click. Idle pitch rises a touch on a blip; drive pitch
# follows rev like the other engines but stays deep (old diesel).
func _update_lorry_engine(speed_frac: float, delta: float) -> void:
	if _lorry_idle_player == null or _lorry_drive_player == null:
		return
	var load_target: float = clampf(0.62 * _throttle_env \
		+ 0.55 * speed_frac + 0.35 * _throttle_blip, 0.0, 1.0)
	var rate: float = 2.4 if load_target > _lorry_load else 1.5
	_lorry_load = move_toward(_lorry_load, load_target, rate * delta)
	var blend: float = 1.0 - exp(-14.0 * delta)
	var idle_vol: float = lerpf(-13.0, -30.0, _lorry_load)
	var drive_vol: float = lerpf(-30.0, -7.5, _lorry_load) \
		+ 2.5 * _throttle_env + 1.5 * _throttle_blip
	_lorry_idle_player.volume_db = lerpf(_lorry_idle_player.volume_db, idle_vol, blend)
	_lorry_drive_player.volume_db = lerpf(_lorry_drive_player.volume_db,
		minf(drive_vol, -3.0), blend)
	_lorry_idle_player.pitch_scale = lerpf(_lorry_idle_player.pitch_scale,
		0.96 + 0.10 * _throttle_env + 0.06 * _throttle_blip, blend)
	var rev: float = clampf(speed_frac + 0.18 * _throttle_env, 0.0, 1.0)
	var drive_pitch: float = clampf(lerpf(0.82, 1.85, rev) \
		* (1.0 + 0.22 * _throttle_env + 0.14 * _throttle_blip), 0.6, 2.6)
	_lorry_drive_player.pitch_scale = lerpf(_lorry_drive_player.pitch_scale,
		drive_pitch, blend)
	if not _lorry_idle_player.playing:
		_lorry_idle_player.play()
	if not _lorry_drive_player.playing:
		_lorry_drive_player.play()
	var drive_on: bool = _lorry_load > 0.5
	if drive_on != _lorry_drive_on:
		_lorry_drive_on = drive_on
		print("[AUDIO] lorry sound -> %s load=%.2f idle_vol=%.1f drive_vol=%.1f drive_pitch=%.2f" % [
			"drive" if drive_on else "idle تقسيمة", _lorry_load,
			_lorry_idle_player.volume_db, _lorry_drive_player.volume_db,
			_lorry_drive_player.pitch_scale])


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
			_lorry_idle_player, _lorry_drive_player]:
		if p != null and p.playing:
			p.stop()


# Release the WAV stream refs held by the players (autotest quit only).
# Freeing the players themselves here segfaulted Godot on shutdown
# (Dummy audio driver teardown), so the nodes stay alive and only the
# stream references are dropped — that is what the exit log counts.
func release_streams() -> void:
	var players: Array[AudioStreamPlayer] = []
	players.append_array(_coin_players)
	for p in [_engine_player, _fuel_player, _click_player, _crash_player,
			_land_player, _rock_hit_player, _gameover_player, _lowfuel_player,
			_lorry_idle_player, _lorry_drive_player]:
		players.append(p)
	for p in players:
		if p != null:
			p.stop()
			p.stream = null


func _stop_engine_player() -> void:
	_throttle_env = 0.0
	_throttle_blip = 0.0
	_prev_gas = false
	_lorry_load = 0.0
	_lorry_drive_on = false
	if _engine_player != null and _engine_player.playing:
		_engine_player.stop()
	for p in [_lorry_idle_player, _lorry_drive_player]:
		if p != null and p.playing:
			p.stop()
	_engine_started_logged = false


func engine_playing() -> bool:
	if muted:
		return false
	if _engine_vehicle == "lorry":
		return _lorry_idle_player != null and _lorry_idle_player.playing
	return _engine_player != null and _engine_player.playing


func engine_pitch() -> float:
	if _engine_vehicle == "lorry":
		var p: AudioStreamPlayer = _lorry_drive_player if _lorry_drive_on \
			else _lorry_idle_player
		return 0.0 if p == null else p.pitch_scale
	if _engine_player == null:
		return 0.0
	return _engine_player.pitch_scale


func throttle_env() -> float:
	return _throttle_env


func engine_volume_db() -> float:
	if _engine_vehicle == "lorry":
		var p: AudioStreamPlayer = _lorry_drive_player if _lorry_drive_on \
			else _lorry_idle_player
		return 0.0 if p == null else p.volume_db
	if _engine_player == null:
		return 0.0
	return _engine_player.volume_db


# The engine class ("hilux" | "van" | "bus" | "lorry") and loop file the
# current vehicle uses — for logs and the --test-audio hook.
func engine_class() -> String:
	return _engine_class


func engine_stream_path() -> String:
	return _engine_stream_path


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
