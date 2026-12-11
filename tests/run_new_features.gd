extends SceneTree
## Checks for the presentation and gameplay additions: road markings and rubber-in, the new
## pursuit and checkpoint modes, changing weather, the daily challenge, the Nemesis series,
## collection rewards, the pixel font, photo mode and the headless guard on time warps.
## Run with --headless --disable-render-loop --fixed-fps 60.

const GAME_SCENE := preload("res://main.tscn")

class DrivingProbe extends RR_InputRouter:
	var session: RR_RaceSession
	var driver := RR_AIDriver.new(0,2)

	func sample(slot: int) -> Dictionary:
		var car := session.vehicles[slot]
		var row: Dictionary = session.progress[car.id]
		var intent := driver.sample(car,session.track,session.vehicles,RR_Benchmarks.DT,session.difficulty,int(row.next_gate),not row.started)
		intent.reset = driver.reset_requested
		return intent

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func install_probe(race: RR_RaceSession, probe: RR_InputRouter) -> void:
	probe.manual = race.router.manual
	probe.absolute_mode = race.router.absolute_mode
	probe.devices = race.router.devices.duplicate()
	race.router = probe

func run() -> void:
	var game := GAME_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	game.archive = RR_RaceArchive.new(game.assets,"user://qa/new_features")
	check_static(game)
	await check_markings(game)
	await check_pursuit_bust(game)
	await check_pursuit_escape(game)
	await check_checkpoint(game)
	await check_changing_weather(game)
	await check_daily(game)
	await check_photo_mode(game)
	print("RR new feature checks %d; failures %d" % [checks,failures])
	quit(0 if failures == 0 else 1)

func check_static(game: Node) -> void:
	check(RR_PixelFont.width("ABC",2.0) == 34.0,"pixel font measures glyph advance")
	check(RR_RaceHUD.ordinal(1) == "ST" and RR_RaceHUD.ordinal(2) == "ND" and RR_RaceHUD.ordinal(3) == "RD" and RR_RaceHUD.ordinal(11) == "TH" and RR_RaceHUD.ordinal(22) == "ND","place ordinals")
	var course: Dictionary = game.track_library.course("redline_gp")
	var modes := RR_TrackLibrary.race_modes(course)
	check("pursuit" in modes and "checkpoint" in modes and course.modes.size() == 4,"closed circuits gain pursuit and checkpoint without changing the course file")
	var stage: Dictionary = game.track_library.course("switchback_pass")
	check(RR_TrackLibrary.race_modes(stage) == ["rally","checkpoint"],"rally stages gain only the checkpoint run")
	check(RR_TrackLibrary.WEATHER_MODES.has("changing") and RR_RaceSession.resolve_weather("changing",3) == "changing","changing weather is a weather mode")
	# Nemesis gating and personalities.
	check(RR_AIDriver.RIVALS.all(func(rival: Dictionary) -> bool: return not str(rival.get("style","")).is_empty() and not str(rival.get("taunt","")).is_empty()),"every rival has a style and a line")
	check("Marcus Vance" in RR_AIDriver.rival_intro("Marcus Vance") and RR_AIDriver.rival_intro("Nobody").is_empty(),"rival intro text")
	var career := RR_Career.new(game.assets,true)
	career.choose_starter(RR_Career.STARTERS[0])
	var diego: Dictionary = RR_Career.EVENTS.filter(func(e: Dictionary) -> bool: return e.id == "rival_diego")[0]
	check(career.event_entry_issue(diego,career.profile.active) == "Win Kenji Rival Challenge first.","Nemesis events unlock in order")
	career.profile.completed_events.rival_kenji = 1
	check(career.event_entry_issue(diego,career.profile.active).is_empty(),"beating Kenji opens the next Nemesis race")
	var rivals: Array = RR_Career.EVENTS.filter(func(e: Dictionary) -> bool: return e.has("rival"))
	check(rivals.size() == RR_AIDriver.RIVALS.size(),"one Nemesis race per rival")
	for event: Dictionary in rivals:
		var data: Variant = game.track_library.course(str(event.track))
		check(data is Dictionary and event.mode in data.modes,"Nemesis event %s uses a valid course" % event.id)
	# Collections pay once.
	var profile := RR_Career.fresh()
	for index in range(9):profile.owned["car%d" % index] = {"vehicle":"Iconic_%02d" % (index+1)}
	RR_Career.award_collections(profile)
	check(profile.achievements.has("iconic_collector") and profile.credits == 5000+15000,"owning all nine Iconic Cars pays the collector reward")
	RR_Career.award_collections(profile)
	check(profile.credits == 20000,"collection rewards pay once")
	check(RR_Career.collection_progress(profile,"full_grid") == [9,25],"collection progress counts owned vehicles")
	# Smooth turning: 64-direction companions keep the original art on every fourth frame.
	var hatch: Dictionary = game.assets.definition("Compact_Rally_Hatch").liveries.default
	check(RR_Vehicle.frame_count(hatch) == 64 and str(hatch.path).ends_with("_dir64.png") and int(hatch.right_frame) == 4*int(game.assets.data.vehicles.Compact_Rally_Hatch.liveries.default.right_frame),"vehicles use their 64-direction sheet")
	var smooth: Image = game.assets.texture(hatch.path).get_image()
	var original: Image = game.assets.texture(hatch.source_path).get_image()
	var size := RR_Catalog.vec(hatch.frame_size)
	var exact := true
	for k in range(16):
		var a := smooth.get_region(Rect2i(Vector2i(int(4*k*size.x),0),Vector2i(size)))
		var b := original.get_region(Rect2i(Vector2i(int(k*size.x),0),Vector2i(size)))
		exact = exact and a.get_data() == b.get_data()
	check(exact,"every fourth 64-direction frame is the original artwork")
	check(RR_Vehicle.frame_index(hatch,deg_to_rad(float(hatch.zero_deg))+TAU/64.0*float(hatch.step_sign)) == 1,"one 5.6 degree turn moves one frame")
	RR_Catalog.smooth_rotation = false
	check(RR_Vehicle.frame_count(game.assets.definition("Compact_Rally_Hatch").liveries.default) == 16,"the setting falls back to the 16-direction art")
	RR_Catalog.smooth_rotation = true
	check(RR_PlayerSettings.values({"schema":1,"values":{}}).smooth_rotation,"smooth turning is on by default")
	check(RR_PlayerSettings.values({"schema":1,"values":{}}).color_grade == 0 and RR_PlayerSettings.values({"schema":1,"values":{"color_grade":5}}).color_grade == 5 and RR_PlayerSettings.values({"schema":1,"values":{"color_grade":6}}).color_grade == 0,"colour grade setting defaults off and rejects unknown values")

func check_markings(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"circuit","count":1,"seed":4,"laps":1})
	var race: RR_RaceSession = game.race
	var marks := race.track.markings
	check(marks != null and marks.paved and marks.racing_line.size() > 20 and not marks.kerbs.is_empty() and not marks.limit_lines.is_empty(),"paved circuits get a racing line, kerbs and track limits")
	check(marks.kerbs.all(func(poly: PackedVector2Array) -> bool: return marks.on_road((poly[0]+poly[2])*0.5)),"kerbs stay on the road")
	var on_line := marks.racing_line[marks.racing_line.size()/3]
	check(is_equal_approx(race.track.grip_scale_at(race.track.to_global(on_line)),1.0),"no rubber, no grip change")
	marks.set_rubber(1.0)
	check(race.track.grip_scale_at(race.track.to_global(on_line)) > 1.0,"rubber on the racing line adds grip")
	marks.set_rubber(0.0)
	race.timer = 140.0
	race.state = "RUNNING"
	for frame in range(30):await physics_frame
	check(marks.rubber > 0.0,"lapping lays rubber down")
	race.track.wetness = 1.0
	var before := marks.rubber
	for frame in range(30):await physics_frame
	check(marks.rubber < before,"rain washes rubber away")
	check(race.life != null and race.life.start_panel.has("p"),"start lights panel placed at the start")
	check(race.effects.baked is Array,"skid marks bake into the persistent layer")
	# The pit lane is part of the course: road tiles behind a pit wall, with the boxes in it.
	var lane := race.track.pit_lane
	check(lane != null,"Redline GP has a pit lane")
	if lane != null:
		var box: Array = race.track.spec.pits[0].rect
		var box_centre := Vector2(float(box[0])+float(box[2])*0.5,float(box[1])+float(box[3])*0.5)
		check(lane.contains(box_centre) and lane.limited(box_centre) and race.track.surface_at(race.track.to_global(box_centre)) == "asphalt","the service boxes are on the pit lane's tarmac")
		var mid: Vector2 = (lane.entry+lane.exit_point)*0.5
		check(lane.contains(mid) and race.track.road.has(Vector2i(floori(mid.x/16.0),floori(mid.y/16.0))),"the lane is road")
		var wall_mid: Vector2 = (lane.wall_a+lane.wall_b)*0.5
		check(not race.track.road.has(Vector2i(floori(wall_mid.x/16.0),floori(wall_mid.y/16.0))),"the pit wall stands off the tarmac")
		var gate: Dictionary = race.track.spec.gates[0]
		var g := RR_Catalog.vec(gate.p)
		var n := Vector2.from_angle(float(gate.heading))
		var in_lane: Vector2 = g+lane.side*float(lane.data.offset)
		if lane.contains(in_lane):
			check(race.track.gate_crossed(0,in_lane-n*4.0,in_lane+n*4.0),"crossing the start line in the pit lane counts")
		var beyond: Vector2 = g+lane.side*(float(lane.data.offset)+lane.width*0.5+24.0)
		check(not race.track.gate_crossed(0,beyond-n*4.0,beyond+n*4.0),"crossing the line off the tarmac does not count")
		var car := race.vehicles[0]
		var row: Dictionary = race.progress[car.id]
		car.position = mid
		car.model.velocity = lane.forward*40.0
		for frame in range(60):race.pit_limiter(car,row,1.0/60.0)
		check(car.model.velocity.length() <= RR_PitLane.SPEED_LIMIT+0.01 and str(row.get("pit_notice","")).begins_with("Pit limiter"),"the pit limiter holds 60 km/h in the lane")
	check(RR_TrackLibrary.new(game.assets).course("rainmarket").has("pit_lane"),"circuits with room get a pit lane too")
	# Tyre noises are soft scrubs, not the stock brake squeal.
	for cue: String in ["skid","brake","hazard"]:
		check(not "brake_squeal" in " ".join(RR_RaceAudio.clip_paths(cue)) and RR_RaceAudio.effect_streams(cue).size() == RR_RaceAudio.clip_paths(cue).size(),"%s plays the soft tyre scrub" % cue)

func check_pursuit_bust(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"pursuit","count":4,"seed":2,"max_time":120})
	var race: RR_RaceSession = game.race
	check(race.vehicles.size() == 4,"pursuit fills the grid with police")
	var police := race.vehicles[1]
	check(police.definition.id == RR_RaceSession.POLICE_VEHICLE and int(police.cosmetics.light_bar) == 1 and race.progress[police.id].name.begins_with("Unit"),"police cars wear the patrol look")
	var row: Dictionary = race.progress[race.vehicles[0].id]
	var report: Dictionary = await race.completed
	check(row.status == "ELIMINATED" and row.get("busted",false) and race.vehicles[0].visible,"an idle runner is busted and stays on screen")
	check(float(row.time) < 120.0,"the bust comes before the escape time")
	var police_rows: Array = report.rows.filter(func(r: Dictionary) -> bool: return not r.player)
	check(police_rows.all(func(r: Dictionary) -> bool: return r.status == "FINISHED"),"police win when the runner is busted")
	game.update_race_huds()
	check(game.view_huds[0].data.notice == "Busted","HUD shows Busted")

func check_pursuit_escape(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"pursuit","count":2,"seed":5,"max_time":15,"fast_start":true})
	var race: RR_RaceSession = game.race
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var row: Dictionary = race.progress[race.vehicles[0].id]
	var report: Dictionary = await race.completed
	check(row.status in ["FINISHED","ELIMINATED"],"pursuit ends in an escape or a bust")
	if row.status == "FINISHED":
		check(row.get("escaped",false) and is_equal_approx(float(row.time),15.0) or float(row.time) >= 14.9,"escape happens at the pursuit time")
		check(report.rows[0].player,"an escaped runner ranks first")
	print("Pursuit escape run: ",row.status," at ",row.time)

func check_checkpoint(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"checkpoint","count":8,"seed":3,"laps":1,"fast_start":true})
	var race: RR_RaceSession = game.race
	check(race.vehicles.size() == 1,"checkpoint is a solo run")
	var row: Dictionary = race.progress[race.vehicles[0].id]
	check(is_equal_approx(float(row.time_left),RR_RaceSession.CHECKPOINT_START),"the clock starts at the checkpoint allowance")
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var report: Dictionary = await race.completed
	check(row.has("last_bonus"),"checkpoints add time")
	check(row.status == "FINISHED" or (row.status == "DNF" and row.get("time_up",false)),"a checkpoint run finishes or runs out of time")
	print("Checkpoint run: ",row.status," time ",row.time," left ",row.time_left)
	# An idle driver runs out of time from GO.
	game.launch({"track":"redline_gp","mode":"checkpoint","count":1,"seed":3,"laps":1,"fast_start":true})
	race = game.race
	row = race.progress[race.vehicles[0].id]
	await race.completed
	check(row.status == "DNF" and row.get("time_up",false) and float(row.time) <= RR_RaceSession.CHECKPOINT_START+0.1,"the checkpoint clock runs from GO")
	game.update_race_huds()
	check(game.view_huds[0].data.notice == "Time up","HUD shows Time up")

func check_changing_weather(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"circuit","count":1,"seed":9,"laps":3,"weather_mode":"changing","wetness":0.0,"fast_start":true})
	var race: RR_RaceSession = game.race
	check(race.weather_mode == "changing" and race.rain_starts > 0.0 and race.rain_starts < INF and race.track.wetness == 0.0,"changing weather starts dry with rain due")
	check(race.rain_intensity() == 0.0,"no rain before the front")
	race.rain_starts = race.timer+0.1
	for frame in range(90):await physics_frame
	check(race.raining_now() and race.rain_intensity() > 0.5 and race.weather_target == 1.0 and race.track.wetness > 0.05,"rain arrives and soaks the track")
	race.rain_ends = race.timer
	var wet := race.track.wetness
	for frame in range(60):await physics_frame
	check(race.weather_target == 0.0 and race.track.wetness < wet,"the track dries after the rain stops")

func check_daily(game: Node) -> void:
	var a := RR_DailyChallenge.challenge("2026-12-11",game.track_library,game.assets)
	var b := RR_DailyChallenge.challenge("2026-12-11",game.track_library,game.assets)
	check(not a.is_empty() and a == b,"a day's challenge is deterministic")
	var differs := false
	for day in range(12,20):
		if RR_DailyChallenge.challenge("2026-12-%02d" % day,game.track_library,game.assets) != a:differs = true
	check(differs,"other days get other challenges")
	check(a.mode in RR_DailyChallenge.MODES and RR_TrackLibrary.race_modes(game.track_library.course(a.track)).has(a.mode),"the challenge uses a mode its course supports")
	game.show_page("quick")
	var config: Dictionary = a.duplicate(true)
	config.fast_start = true
	game.launch(config)
	check(is_instance_valid(game.race) and game.race.run_config.get("daily") == "2026-12-11" and game.race.track.spec.id == a.track,"the daily challenge launches")
	var path := "user://qa/new_features/daily.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(RR_DailyChallenge.submit("2026-12-11","circuit",{"status":"FINISHED","time":80.0},path) == 1,"first run ranks first")
	check(RR_DailyChallenge.submit("2026-12-11","circuit",{"status":"FINISHED","time":70.0},path) == 1,"a faster run takes first")
	check(RR_DailyChallenge.submit("2026-12-11","circuit",{"status":"DNF","time":60.0},path) == 0,"unfinished runs do not post")
	check(RR_DailyChallenge.submit("2026-12-11","drift",{"status":"FINISHED","score":9000.0},path+".drift") == 1 and RR_DailyChallenge.submit("2026-12-11","drift",{"status":"FINISHED","score":5000.0},path+".drift") == 2,"drift ranks higher scores first")
	check("1. 70.000 s" in RR_DailyChallenge.board_text("2026-12-11",path),"board lists the best run first")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".drift"))

func check_photo_mode(game: Node) -> void:
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"circuit","count":2,"seed":1,"laps":1,"fast_start":true})
	for frame in range(10):await physics_frame
	check(game.photo.enter() and game.photo.active and game.race.paused and not game.view_huds[0].visible,"photo mode pauses the race and hides the HUD")
	var origin: Vector2 = game.cameras[0].position
	game.photo.origin += Vector2(100,0)
	game.photo.process(0.016)
	check(game.cameras[0].position.distance_to(origin+Vector2(100,0)) < 0.01,"photo camera moves freely")
	game.photo.leave()
	check(not game.photo.active and game.view_huds[0].visible and game.page == "pause","leaving photo mode restores the HUD and pause menu")
	game.start_time_warp(0.1,500)
	check(Engine.time_scale == 1.0,"hit-pause and slow motion never run headless")
