extends SceneTree
## Run with the Windows audio driver and a rendered window.

var capture := AudioEffectCapture.new()
var audio: RR_RaceAudio

func _initialize() -> void:
	call_deferred("run")

func measure(seconds: float) -> float:
	await create_timer(seconds).timeout
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	return peak

func clear_audio() -> void:
	audio.stop_race_voices()
	audio.ui_voice.stop()
	audio.preview_voice.stop()
	audio.music.stop()
	await create_timer(0.1).timeout
	capture.clear_buffer()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Audio output verification needs a rendered Windows run.")
		quit(1)
		return
	audio = RR_RaceAudio.new()
	root.add_child(audio)
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(0,capture)
	var passed := true
	for key: String in RR_RaceAudio.CLIPS:
		for path in RR_RaceAudio.clip_paths(key):
			await clear_audio()
			audio.play_cue(key)
			var player := audio.cues[0]
			if key in ["countdown","go"]:
				player = audio.timing_voice
			elif key == "select":
				player = audio.ui_voice
			var peak := await measure(0.24)
			print("SFX ",player.stream.resource_path," peak=",peak)
			passed = passed and player.stream.resource_path == path and peak > 0.001 and peak < 1.0
	var preview_count := 0
	for path in RR_RaceAudio.sound_library():
		await clear_audio()
		audio.preview_clip(path)
		var peak := await measure(0.50)
		if audio.preview_voice.stream != null and audio.preview_voice.stream.resource_path == path and peak > 0.0005 and peak < 1.0:
			preview_count += 1
		else:
			printerr("Invalid sound preview: ",path," peak=",peak)
	passed = passed and preview_count == 27
	print("Supplied sound previews: ",preview_count,"/27")
	await clear_audio()
	var catalog := RR_Catalog.new()
	if not catalog.load_catalog():
		quit(1)
		return
	var car := RR_Vehicle.new()
	car.add_child(car.sprite)
	car.add_child(car.shadow)
	car.model = RR_VehicleModel.new(catalog.definition("Hachiroku_Drifter").stats)
	audio.mix_wind([car])
	var idle_volume := audio.wind_voice.volume_db
	car.model.velocity = Vector2(55,0)
	audio.mix_wind([car])
	var wind_peak := await measure(0.75)
	passed = passed and audio.wind_voice.playing and audio.wind_voice.volume_db > idle_volume and wind_peak > 0.0001 and wind_peak < 1.0
	print("Wind peak=",wind_peak,", idle dB=",idle_volume,", fast dB=",audio.wind_voice.volume_db)
	await clear_audio()
	car.model.rpm = 4800.0
	car.definition = {"family":"muscle"}
	audio.mix_engine(0,car,false,0.0)
	car.definition.family = "super"
	audio.mix_engine(1,car,false,0.0)
	var muscle_pitch := audio.engines[0].pitch_scale
	var super_pitch := audio.engines[1].pitch_scale
	var family_peak := await measure(0.40)
	passed = passed and family_peak > 0.001 and family_peak < 1.0 and muscle_pitch < super_pitch
	passed = passed and audio.engine_layers[0].stream == audio.sedan[1] and audio.engine_layers[1].stream == audio.sedan[3]
	print("Engine families at 4800 RPM: muscle pitch=",muscle_pitch,", super pitch=",super_pitch,", peak=",family_peak)
	car.free()
	await clear_audio()
	audio.apply_mix({"master":1.0,"sfx":1.0,"music":1.0})
	for key in ["shift","impact","hazard","finish","boost","pit"]:
		audio.play_cue(key)
	audio.play_cue("go")
	var families := ["","muscle","rally","offroad"]
	for index in range(audio.engines.size()):
		audio.mix_sedan(index,3800.0,-22.0,families[index])
	audio.play_track("Asphalt Warrior")
	var overlapping := await measure(0.24)
	passed = passed and audio.timing_voice.stream == audio.effects.go[0] and overlapping < 1.0
	passed = passed and audio.engines[0].stream == audio.sedan[2] and audio.engine_layers[0].stream == audio.sedan[1] and audio.music.stream is AudioStreamMP3
	await clear_audio()
	audio.apply_mix({"master":0.9,"sfx":0.0,"music":0.75})
	audio.play_cue("finish")
	var muted := await measure(0.24)
	await clear_audio()
	audio.play_track("Asphalt Warrior")
	var music_peak := await measure(1.2)
	passed = passed and muted < 0.00001 and music_peak > 0.001
	print("Overlap peak=",overlapping,", muted SFX peak=",muted,", music peak=",music_peak,", passed=",passed)
	await clear_audio()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	audio.free()
	capture = null
	quit(0 if passed else 1)
