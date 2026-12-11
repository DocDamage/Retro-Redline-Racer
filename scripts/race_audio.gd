extends Node
class_name RR_RaceAudio
signal track_changed(title: String)

const DEFAULTS := {"master":0.9,"sfx":0.85,"music":0.75}
const BUSES := {"master":"Master","sfx":"SFX","music":"Music"}
const PLAYLISTS := {"race":["Late Apex","Dust Circuit"],"menu":["After Hours","Grid Lights"]}
const OST_DIR := "res://assets/race_music/"
const CLIP_DIR := "res://assets/race_sfx/"
const WIND_PATH := CLIP_DIR+"DD_amb_suburbs_wind_loop_01.wav"
const CLIPS := {
	"impact":["DD_land_medium_01.wav","DD_crate_smash_01.wav"],
	"barrier_impact":["DD_roadblock_smashed_01.wav"],
	"boost":["DD_turbo_start_01.wav"],
	"shift":["DD_gear_shift_01.wav"],
	"downshift":["DD_gear_shift_01.wav"],
	"countdown":["DD_gear_shift_01.wav"],
	"go":["DD_horn_sedan_01.wav"],
	"lap":["DD_gear_shift_01.wav"],
	"pit":["DD_fuel_can_01.wav"],
	"finish":["DD_horn_sedan_01.wav"],
	# Tyre cues use soft scrubs made from the skid clip (tools/make_tyre_scrub.py); the stock
	# brake squeal peaks near 2.7 kHz and turned into a piercing screech on repeat.
	"hazard":["RR_tyre_scrub_02.wav"],
	"offroad":["DD_skid_short_01.wav"],
	"engine_start":["DD_engine_sedan_start_01.wav"],
	"skid":["RR_tyre_scrub_01.wav","RR_tyre_scrub_02.wav"],
	"brake":["RR_tyre_scrub_02.wav","RR_tyre_scrub_01.wav"],
	"select":["DD_gear_shift_01.wav"],
}
const CUE_PITCH := {"downshift":0.86,"lap":1.40,"finish":0.80,"select":1.25}
const CUE_VOLUME := {"select":-24.0,"countdown":-13.0,"go":-12.0,"lap":-19.0,"finish":-15.0,"offroad":-19.0,"barrier_impact":-16.0,"skid":-20.0,"brake":-19.0,"hazard":-17.0}
const SEDAN_BANDS := ["idle","low","mid","high"]
const SEDAN_RPM := [900.0,2800.0,4800.0,6800.0]
const ENGINE_VOICING := {
	"muscle":Vector2(0.82,0.92),
	"offroad":Vector2(0.86,0.87),
	"rally":Vector2(1.05,1.05),
	"super":Vector2(1.16,1.13),
}

var music: AudioStreamPlayer
var ui_voice: AudioStreamPlayer
var timing_voice: AudioStreamPlayer
var wind_voice: AudioStreamPlayer
var preview_voice: AudioStreamPlayer
var engines: Array[AudioStreamPlayer] = []
var engine_layers: Array[AudioStreamPlayer] = []
var sedan: Array[AudioStreamWAV] = []
var cues: Array[AudioStreamPlayer] = []
var effects: Dictionary = {}
var next_variant: Dictionary = {}
var soundtrack: Dictionary = {}
var playlists: Dictionary = PLAYLISTS.duplicate(true)
var race: RR_RaceSession
var playlist := ""
var current_track := ""
var music_history: Array[String] = []
var music_index := -1
var music_paused := false
var shuffle_bag: Array = []
var desired_music_path := ""
var pending_music_path := ""
var prepared_music: AudioStream
var mix: Dictionary = DEFAULTS.duplicate()
var gear: Dictionary = {}
var boost: Dictionary = {}
var tire_cue_at: Dictionary = {}
var accumulator := 0.0

func _ready() -> void:
	for bus in ["Music","SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	music = voice("Music")
	music.volume_db = -7.0
	music.finished.connect(next_track)
	soundtrack = soundtrack_index()
	for group in ["menu","race"]:
		var titles := soundtrack.keys().filter(func(title: String) -> bool: return soundtrack[title].playlist == group)
		if not titles.is_empty():
			playlists[group] = titles
	for i in range(4):
		engines.append(voice("SFX"))
		engine_layers.append(voice("SFX"))
	for i in range(6):cues.append(voice("SFX"))
	timing_voice = voice("SFX")
	ui_voice = voice("SFX")
	wind_voice = voice("SFX")
	preview_voice = voice("SFX")
	preview_voice.volume_db = -12.0
	if DisplayServer.get_name() != "headless":
		wind_voice.stream = load_wav_loop(WIND_PATH)
		sedan = load_sedan_loops()
		for key: String in CLIPS:
			effects[key] = effect_streams(key)
		for key: String in ["engine","electric","bike"]:
			RR_AudioSynth.stream(key)
	apply_mix(mix)

func play_selection() -> void:
	play_cue("select")

static func sound_library() -> PackedStringArray:
	var paths := PackedStringArray()
	var entries: Variant = RR_Catalog.read_json(CLIP_DIR+"clips.json")
	if not entries is Array:
		return paths
	for name in entries:
		if name is String and name == name.get_file() and name.get_extension() == "wav" and RR_SaveStore.safe_id(name.get_basename()):
			var path: String = CLIP_DIR+name
			if ResourceLoader.exists(path,"AudioStreamWAV"):
				paths.append(path)
	return paths

func preview_clip(path: String) -> void:
	preview_voice.stop()
	if path in sound_library():
		preview_voice.stream = load(path) as AudioStreamWAV
		preview_voice.play()

static func soundtrack_index() -> Dictionary:
	var result := {}
	var tracks: Variant = RR_Catalog.read_json(OST_DIR+"tracks.json")
	if not tracks is Array:
		return result
	for track in tracks:
		if not track is Dictionary or not track.get("title") is String or not track.get("file") is String or track.get("playlist") not in ["menu","race"]:
			continue
		var name: String = track.file
		if name != name.get_file() or name.get_extension() != "mp3" or not RR_SaveStore.safe_id(name.get_basename()):
			continue
		if ResourceLoader.exists(OST_DIR+name,"AudioStreamMP3"):
			result[track.title] = {"path":OST_DIR+name,"playlist":track.playlist}
	return result

static func clip_paths(key: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for file: String in CLIPS.get(key,[]):
		paths.append(CLIP_DIR+file)
	return paths

static func effect_streams(key: String) -> Array[AudioStream]:
	var streams: Array[AudioStream] = []
	for path in clip_paths(key):
		if ResourceLoader.exists(path,"AudioStream"):
			var clip := load(path) as AudioStream
			if clip != null:
				streams.append(clip)
	return streams

func next_effect(key: String) -> AudioStream:
	var streams: Array[AudioStream] = effects[key]
	var index := int(next_variant.get(key,0))
	next_variant[key] = (index+1)%streams.size()
	return streams[index]

static func load_sedan_loops() -> Array[AudioStreamWAV]:
	var result: Array[AudioStreamWAV] = []
	for band: String in SEDAN_BANDS:
		var path := CLIP_DIR+"DD_engine_sedan_%s_01.wav" % band
		var clip := load_wav_loop(path)
		if clip == null:
			return []
		result.append(clip)
	return result

static func load_wav_loop(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path,"AudioStreamWAV"):
		return null
	var clip := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_begin = 0
	clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
	return clip

func voice(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player

func apply_mix(settings: Variant) -> void:
	var values := DEFAULTS.duplicate()
	if settings is Dictionary:
		for key in DEFAULTS:
			var value: Variant = settings.get(key)
			if (value is int or value is float) and is_finite(float(value)):
				values[key] = clampf(float(value),0.0,1.0)
	mix = values
	for key in BUSES:
		var index := AudioServer.get_bus_index(BUSES[key])
		if index >= 0:
			var value := float(mix[key])
			AudioServer.set_bus_mute(index,is_zero_approx(value))
			AudioServer.set_bus_volume_db(index,linear_to_db(maxf(value,0.0001)))

func set_playlist(key: String) -> void:
	if key == playlist:
		return
	playlist = key
	music_history.clear()
	music_index = -1
	shuffle_bag.clear()
	current_track = ""
	music.stop()
	track_changed.emit(current_track)
	if DisplayServer.get_name() != "headless":
		# Prepare both clips during the scene transition. Generating a clip from
		# the finished callback can stall the live race for several frames.
		for track: String in playlists.get(key,[]):
			if not soundtrack.has(track):
				RR_AudioSynth.stream(track)
		next_track()

func next_track() -> void:
	var tracks: Array = playlists.get(playlist,[])
	if tracks.is_empty():
		return
	if music_index < music_history.size()-1:
		music_index += 1
	else:
		refill_shuffle(tracks)
		append_music_history(shuffle_bag.pop_back())
	play_track(music_history[music_index])

func previous_track() -> void:
	if music_history.is_empty():
		return
	music_index = maxi(0,music_index-1)
	play_track(music_history[music_index])

func append_music_history(title: String) -> void:
	music_history.append(title)
	if music_history.size() > 32:
		music_history.pop_front()
	music_index = music_history.size()-1

func select_track(title: String) -> void:
	if not soundtrack.has(title):
		return
	if title != current_track or music_index < 0:
		music_history.resize(music_index+1)
		append_music_history(title)
	shuffle_bag.erase(title)
	music_paused = false
	play_track(title)

func play_track(key: String) -> void:
	var stream: AudioStream
	if soundtrack.has(key):
		var path: String = soundtrack[key].path
		if prepared_music != null and prepared_music.resource_path == path:
			stream = prepared_music
		elif path == pending_music_path:
			stream = ResourceLoader.load_threaded_get(path)
			pending_music_path = ""
		else:
			stream = load(path)
	else:
		stream = RR_AudioSynth.stream(key)
	if stream == null:
		return
	current_track = key
	music.stream = stream
	music.volume_db = -13.0 if soundtrack.has(key) else -7.0
	music.play()
	music.stream_paused = music_paused
	track_changed.emit(current_track)
	prefetch_music()

func refill_shuffle(tracks: Array) -> void:
	if not shuffle_bag.is_empty():
		return
	shuffle_bag = tracks.duplicate()
	shuffle_bag.shuffle()
	if shuffle_bag.size() > 1 and shuffle_bag.back() == current_track:
		shuffle_bag.push_front(shuffle_bag.pop_back())

func prefetch_music() -> void:
	if DisplayServer.get_name() == "headless":
		return
	refill_shuffle(playlists.get(playlist,[]))
	var upcoming: String = ""
	if music_index >= 0 and music_index+1 < music_history.size():
		upcoming = music_history[music_index+1]
	elif not shuffle_bag.is_empty():
		upcoming = shuffle_bag.back()
	desired_music_path = str(soundtrack.get(upcoming,{}).get("path",""))
	poll_music_prefetch()

func poll_music_prefetch() -> void:
	if not pending_music_path.is_empty():
		var state := ResourceLoader.load_threaded_get_status(pending_music_path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var stream := ResourceLoader.load_threaded_get(pending_music_path) as AudioStream if state == ResourceLoader.THREAD_LOAD_LOADED else null
		if pending_music_path == desired_music_path:
			prepared_music = stream
			if stream == null:
				desired_music_path = ""
		pending_music_path = ""
	if not desired_music_path.is_empty() and (prepared_music == null or prepared_music.resource_path != desired_music_path):
		if ResourceLoader.load_threaded_request(desired_music_path,"AudioStreamMP3") == OK:
			pending_music_path = desired_music_path
		else:
			desired_music_path = ""

func toggle_music_pause() -> void:
	music_paused = not music_paused
	music.stream_paused = music_paused

func attach(session: RR_RaceSession) -> void:
	stop_race_voices()
	if is_instance_valid(race) and race.audio_cue.is_connected(play_cue):
		race.audio_cue.disconnect(play_cue)
	race = session
	gear.clear()
	boost.clear()
	tire_cue_at.clear()
	if is_instance_valid(race):
		race.audio_cue.connect(play_cue)
		set_playlist("race" if race.mode != "lab" else "menu")
		if race.session_context != "replay" and not race.camera_targets.is_empty() and not race.camera_targets[0].model.stats.electric:
			play_cue("engine_start")

func stop_race_voices() -> void:
	for player in engines+engine_layers+cues:
		player.stop()
	timing_voice.stop()
	wind_voice.stop()

func play_cue(key: String) -> void:
	if not effects.has(key) or effects[key].is_empty():
		return
	if key == "select":
		play_effect(ui_voice,key)
		return
	if key in ["countdown","go"]:
		play_effect(timing_voice,key)
		return
	for player in cues:
		if not player.playing:
			play_effect(player,key)
			return

func play_effect(player: AudioStreamPlayer, key: String) -> void:
	player.stream = next_effect(key)
	player.volume_db = float(CUE_VOLUME.get(key,-12.0))
	player.pitch_scale = float(CUE_PITCH.get(key,1.0))
	player.play()

func _process(dt: float) -> void:
	if not pending_music_path.is_empty():
		poll_music_prefetch()
	if not is_instance_valid(race) or DisplayServer.get_name() == "headless":
		return
	if race.paused or race.state == "RESULTS" or race.session_context == "replay":
		for voice_player in engines+engine_layers:voice_player.stop()
		wind_voice.stop()
		return
	accumulator += dt
	if accumulator < 0.06:
		return
	accumulator = 0.0
	var targets := race.camera_targets
	mix_wind(targets)
	var nearby: Array[RR_Vehicle] = []
	for car in race.vehicles:
		if car.enabled and car not in targets and listener_distance(car,targets) < 260.0:
			nearby.append(car)
	nearby.sort_custom(func(a: RR_Vehicle,b: RR_Vehicle)->bool: return listener_distance(a,targets) < listener_distance(b,targets))
	for index in range(engines.size()):
		var car: RR_Vehicle
		if index < targets.size():
			car = targets[index]
		elif index < targets.size()+mini(2,nearby.size()):
			car = nearby[index-targets.size()]
		if is_instance_valid(car) and car.enabled:
			mix_engine(index,car,index<targets.size(),listener_distance(car,targets))
		else:
			engines[index].stop()
			engine_layers[index].stop()

func mix_wind(listeners: Array[RR_Vehicle]) -> void:
	if wind_voice.stream == null or listeners.is_empty():
		return
	var speed := 0.0
	for car in listeners:
		if car.enabled and car.visible:
			speed = maxf(speed,car.model.velocity.length())
	wind_voice.volume_db = lerpf(-40.0,-29.0,clampf(speed/55.0,0.0,1.0))
	if not wind_voice.playing:
		wind_voice.play()

static func listener_distance(car: RR_Vehicle, listeners: Array[RR_Vehicle]) -> float:
	var distance := INF
	for listener in listeners:
		distance = minf(distance,car.position.distance_to(listener.position))
	return distance

func mix_engine(index: int, car: RR_Vehicle, local: bool, distance: float) -> void:
	var model := car.model
	var telemetry := model.telemetry
	var profile := "electric" if model.stats.electric else ("bike" if model.stats.bike else "engine")
	var throttle := float(telemetry.get("throttle",0))
	var pitch := clampf((float(model.rpm)-900.0)/2800.0+0.55,0.45,3.0)
	if profile == "electric":
		pitch = clampf(0.35+model.velocity.length()*0.045,0.35,2.5)
	var volume := lerpf(-30.0,-15.0,throttle) if local else lerpf(-24.0,-52.0,clampf(distance/260.0,0.0,1.0))
	if profile == "engine" and not sedan.is_empty():
		mix_sedan(index,float(model.rpm),volume,str(car.definition.family))
	else:
		engine_layers[index].stop()
		start_loop(engines[index],profile,pitch,volume)
	if not local:
		return
	if gear.has(car.id) and gear[car.id] != model.gear:
		play_cue("shift" if model.gear > int(gear[car.id]) else "downshift")
	if boost.has(car.id) and float(boost[car.id])-model.boost > 0.25 and not boost.get(car.id+"_active",false):play_cue("boost")
	boost[car.id+"_active"] = boost.has(car.id) and float(boost[car.id])-model.boost > 0.25
	boost[car.id] = model.boost
	gear[car.id] = model.gear
	var loose: bool = telemetry.get("surface","asphalt") != "asphalt"
	var speed := model.velocity.length()
	var slip := absf(float(telemetry.get("rear_slip",0)))
	if speed > 4.0 and slip > 0.22 and race.timer >= float(tire_cue_at.get(car.id,0.0)):
		if loose:
			play_cue("offroad")
		else:
			play_cue("brake" if float(telemetry.get("brake",0.0)) > 0.45 else "skid")
		tire_cue_at[car.id] = race.timer+1.4

func start_loop(player: AudioStreamPlayer, key: String, pitch: float, volume: float) -> void:
	play_loop(player,RR_AudioSynth.stream(key),pitch,volume)

func mix_sedan(index: int, rpm: float, volume: float, family: String = "") -> void:
	var voicing: Vector2 = ENGINE_VOICING.get(family,Vector2.ONE)
	var sample_rpm := rpm*voicing.y
	var band := 0
	while band < SEDAN_RPM.size()-2 and sample_rpm > float(SEDAN_RPM[band+1]):
		band += 1
	var blend := clampf(inverse_lerp(SEDAN_RPM[band],SEDAN_RPM[band+1],sample_rpm),0.0,1.0)
	var voices := [engines[index],engine_layers[index]]
	for offset in range(2):
		var sample := band+offset
		var player: AudioStreamPlayer = voices[sample%2]
		var gain := blend if offset == 1 else 1.0-blend
		if gain <= 0.005:
			player.stop()
			continue
		var pitch := clampf(rpm/float(SEDAN_RPM[sample]),0.78,1.28)*voicing.x
		play_loop(player,sedan[sample],pitch,volume+linear_to_db(gain))

func play_loop(player: AudioStreamPlayer, source: AudioStream, pitch: float, volume: float) -> void:
	if player.stream != source:
		player.stream = source
	player.pitch_scale = pitch
	player.volume_db = volume
	if not player.playing:
		player.play()
