extends SceneTree
## Run in a real window at 1920x1080, without --fixed-fps or --disable-render-loop.

const GAME := preload("res://main.tscn")
const WARMUP_SECONDS := 5.0
const SAMPLE_SECONDS := 40.0

class DrivingProbe extends RR_InputRouter:
	var race: RR_RaceSession
	var drivers := [RR_AIDriver.new(0,2),RR_AIDriver.new(1,2)]
	func connected_pads() -> Array[int]:
		return [0]
	func sample(slot: int) -> Dictionary:
		var car := race.vehicles[slot]
		var row: Dictionary = race.progress[car.id]
		var intent: Dictionary = drivers[slot].sample(car,race.track,race.vehicles,RR_Benchmarks.DT,race.difficulty,int(row.next_gate),not row.started)
		intent.reset = drivers[slot].reset_requested
		return intent

func _initialize() -> void:
	call_deferred("run")

func percentile(values: Array[float], fraction: float) -> float:
	if values.is_empty():return 0.0
	values.sort()
	return values[clampi(ceili(values.size()*fraction)-1,0,values.size()-1)]

func run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Performance verification needs a rendered window.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var ids := ["solo","split","split-high","puddles","mud","snow"]
	if args.size() > 1 or (not args.is_empty() and args[0] not in ids and args[0] != "weather"):
		printerr("Use -- solo, -- split, -- split-high, -- puddles, -- mud, -- snow or -- weather to select a workload. The default runs solo and split.")
		quit(2)
		return
	var game := GAME.instantiate()
	root.add_child(game)
	game.apply_window_settings({"fullscreen":false,"vsync":true})
	# Other tools (visual review) leave the window at 1280x720; every workload is measured at 1080p.
	DisplayServer.window_set_size(Vector2i(1920,1080))
	await process_frame
	var reports := []
	var scenarios := [{"id":"solo","players":1,"quality":2,"mood":"day"},{"id":"split","players":2,"quality":1,"mood":"night"},
		{"id":"split-high","players":2,"quality":2,"mood":"night"},
		# Weather and trackside workloads: dressed courses, full puddles, spray and shader detail at High effects.
		{"id":"puddles","players":2,"quality":2,"mood":"day","track":"rainmarket","wetness":1.0},
		{"id":"mud","players":2,"quality":2,"mood":"sunset","track":"copper_rally","wetness":1.0},
		{"id":"snow","players":2,"quality":2,"mood":"day","track":"glacier_stage","wetness":0.0}]
	var weather := ["puddles","mud","snow"]
	for scenario: Dictionary in scenarios:
		if not args.is_empty() and args[0] == "weather":
			if scenario.id not in weather:continue
		elif not args.is_empty() and scenario.id != args[0]:continue
		if args.is_empty() and (scenario.id == "split-high" or scenario.id in weather):continue
		var report: Dictionary = await measure(game,scenario)
		reports.append(report)
		print(JSON.stringify(report))
	var method := RenderingServer.get_current_rendering_method()
	var suffix := "_"+args[0] if not args.is_empty() else ""
	var error := RR_SaveStore.write("user://qa/render_performance_%s%s.json" % [method,suffix],{"schema":1,"renderer":method,"gpu":RenderingServer.get_video_adapter_name(),"results":reports})
	quit(0 if error == OK and reports.all(func(row: Dictionary)->bool:return row.passed) else 1)

func measure(game: Control, scenario: Dictionary) -> Dictionary:
	game.clear_world()
	game.effects_pick.select(scenario.quality)
	game.build_views(scenario.players)
	var race := RR_RaceSession.new()
	game.views[0].add_child(race)
	var driver := DrivingProbe.new()
	driver.race = race
	race.router = driver
	var spec: Dictionary = game.track_library.course(scenario.get("track","harbor_loop"))
	var mode := "circuit" if "circuit" in spec.modes else "rally"
	var devices := [-1] if scenario.players == 1 else [-1,0]
	if not race.setup(game.assets,spec,{"mode":mode,"players":scenario.players,"devices":devices,"count":8,
		"laps":6,"seed":2,"mood":scenario.mood,"wetness":scenario.get("wetness",0.7),"fast_start":true,"max_time":900,"context":"performance"}):
		return {"scenario":scenario.id,"passed":false,"error":"Race setup failed"}
	game.race = race
	game.audio.attach(race)
	game.apply_effects_quality()
	for slot in range(scenario.players):
		game.view_huds[slot].bind_track(race.track,slot)
		game.cameras[slot].position = race.vehicles[slot].position
		game.cameras[slot].reset_smoothing()
	var warm_end := Time.get_ticks_usec()+roundi(WARMUP_SECONDS*1e6)
	while Time.get_ticks_usec() < warm_end:await process_frame
	var start := Time.get_ticks_usec()
	var previous := start
	var next_monitor := start
	var frames: Array[float] = []
	var physics: Array[float] = []
	var process_times: Array[float] = []
	var memory: Array[float] = []
	var draws: Array[float] = []
	var particle_peak := 0
	var spray_frames := 0
	var sim_start := race.timer
	while float(previous-start) < SAMPLE_SECONDS*1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(float(now-previous)/1000.0)
		previous = now
		var live := race.effects.particles.size()
		particle_peak = maxi(particle_peak,live)
		if live > 0:spray_frames += 1
		if now >= next_monitor:
			next_monitor = now+250000
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
			process_times.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
			memory.append(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0)
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var elapsed := float(previous-start)/1e6
	var fps := frames.size()/elapsed
	var p95 := percentile(frames,0.95)
	var dims := root.size
	var shadow_lights := race.lighting.headlamps.filter(func(lamp: PointLight2D) -> bool: return lamp.visible and lamp.shadow_enabled).size()
	var shadow_props := 0
	for prop in race.track.prop_root.get_children():
		if prop.get_child_count() > 0 and prop.get_child(-1) is LightOccluder2D:shadow_props += 1
	var expected_shadow_lights: int = scenario.players if scenario.id == "split-high" else 0
	var passed: bool = dims == Vector2i(1920,1080) and fps >= 59.0 and p95 <= 18.0 and race.timer-sim_start >= elapsed*0.90
	passed = passed and shadow_lights == expected_shadow_lights and (shadow_lights == 0 or shadow_props > 0)
	return {"scenario":scenario.id,"window":[dims.x,dims.y],"players":scenario.players,"racers":race.vehicles.size(),"quality":scenario.quality,
		"wetness":race.track.wetness,"mood":race.mood,"refresh_hz":DisplayServer.screen_get_refresh_rate(),"elapsed_s":elapsed,"frames":frames.size(),
		"mean_fps":fps,"p95_ms":p95,"p99_ms":percentile(frames,0.99),"max_ms":frames.back(),"physics_p95_ms":percentile(physics,0.95),
		"process_p95_ms":percentile(process_times,0.95),"draw_calls_p95":percentile(draws,0.95),"memory_peak_mb":memory.max(),
		"sim_advanced_s":race.timer-sim_start,"shadow_lights":shadow_lights,"shadow_props":shadow_props,
		"track":spec.id if spec.has("id") else scenario.get("track","harbor_loop"),"mode":mode,"scenery_theme":race.track.scenery.theme,
		"scenery_props":race.track.scenery.placed.size(),"gravel_cells":race.track.scenery.gravel.size(),"puddle_level":race.track.puddle_level,
		"terrain_detail":race.track.terrain_detail,"particle_peak":particle_peak,"particle_frames_pct":100.0*spray_frames/maxf(frames.size(),1),"passed":passed}
