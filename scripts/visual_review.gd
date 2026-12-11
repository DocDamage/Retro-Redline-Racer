extends RefCounted
## Captures the production menu, both HUD layouts and a replay from the Windows export.

const DIRECTORY := "user://qa/visual_review"

class PreviewDriver extends RR_InputRouter:
	var session: RR_RaceSession
	var drivers := [RR_AIDriver.new(0,2),RR_AIDriver.new(1,3)]

	func connected_pads() -> Array[int]:
		return [0]

	func sample(slot: int) -> Dictionary:
		var car := session.vehicles[slot]
		var row: Dictionary = session.progress[car.id]
		var intent: Dictionary = drivers[slot].sample(car,session.track,session.vehicles,RR_Benchmarks.DT,session.difficulty,int(row.next_gate),not row.started)
		intent.reset = false
		return intent

static func run(game: Node) -> void:
	var tree := game.get_tree()
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY)) != OK:
		printerr("Visual review needs a window and a writable output directory.")
		tree.quit(1)
		return
	game.audio.apply_mix({"master":0.0})
	game.apply_window_settings({"fullscreen":false,"vsync":true})
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.show_page("quick")
	game.car_pick.select(game.assets.ids().find("Iconic_05"))
	game.refresh_liveries()
	game.refresh_courses("redline_gp")
	var success := await capture(game,"quick-race")
	success = await race_view(game,1,"day",Vector2i(1280,720),"solo-day") and success
	success = await race_view(game,2,"night",Vector2i(1024,768),"split-night") and success
	if is_instance_valid(game.race):
		game.toggle_pause()
		success = await capture(game,"split-paused") and success
		var original_large: bool = game.display_settings.hud_large_text
		var original_contrast: bool = game.display_settings.hud_high_contrast
		game.display_settings.hud_large_text = true
		game.display_settings.hud_high_contrast = true
		game.update_race_huds()
		success = await capture(game,"split-accessible") and success
		game.display_settings.hud_large_text = original_large
		game.display_settings.hud_high_contrast = original_contrast
		game.update_race_huds()
		game.crt_toggle.set_pressed_no_signal(true)
		game.update_crt_layers()
		success = await capture(game,"split-crt") and success
		game.crt_toggle.set_pressed_no_signal(false)
		game.update_crt_layers()
		success = await atmosphere_capture(game,"split-fog") and success
	success = await replay_view(game) and success
	success = await shadow_view(game) and success
	success = await cloud_view(game) and success
	success = await overpass_view(game) and success
	success = await scene_view(game,"redline_gp","day",0.0,"Iconic_05","circuit-scenery",0.08) and success
	success = await scene_view(game,"rainmarket","day",1.0,"TopDown_093","rain-puddles",0.3) and success
	success = await scene_view(game,"copper_rally","sunset",1.0,"Compact_Rally_Hatch","mud-spray",0.42) and success
	success = await scene_view(game,"frostbite_ring","day",0.0,"Iconic_03","winter-circuit",0.3) and success
	success = await scene_view(game,"glacier_stage","sunset",0.0,"Compact_Rally_Hatch","snow-stage",0.55,"snow") and success
	success = await scene_view(game,"black_ice_lake","night",0.0,"Iconic_07","ice-lake",0.2) and success
	success = await editor_view(game) and success
	tree.quit(0 if success else 1)

## A course at a point along its route with one car driving through, for terrain, scenery,
## puddles and spray. For wet scenes the car is aimed at the nearest puddle or mud patch.
## spray_on names a surface ("snow") whose spray the shot should catch; wet scenes look for puddles and mud.
static func scene_view(game: Node, track_id: String, mood: String, wetness: float, vehicle: String, name: String, fraction: float, spray_on: String = "") -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.effects_pick.select(2)
	var course: Dictionary = game.track_library.course(track_id)
	var mode := "circuit" if "circuit" in course.modes else "rally"
	game.launch({"track":track_id,"mode":mode,"count":1,"fast_start":true,"mood":mood,"wetness":wetness,"devices":[-1],"vehicle_ids":[vehicle]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race):
		return false
	race.set_physics_process(false)
	var car := race.vehicles[0]
	var at := race.track.sample(race.track.route_length*fraction)
	var start: Vector2 = at.p
	var heading: float = at.heading
	if wetness > 0.5:
		# Find a puddle on the route ahead and start just short of it.
		for step in range(0,int(race.track.route_length),12):
			var probe := race.track.sample(race.track.route_length*fraction+step)
			if race.track.puddle_at(race.track.to_global(probe.p)) != "" or race.track.surface_at(race.track.to_global(probe.p)) == "mud":
				var back := race.track.sample(race.track.route_length*fraction+step-38)
				start = back.p
				heading = back.heading
				break
	elif spray_on != "":
		# Start on a stretch with at least 80 px of that surface ahead, clear of patches of another surface.
		for step in range(0,int(race.track.route_length),12):
			var here := race.track.sample(race.track.route_length*fraction+step)
			var ahead := race.track.sample(race.track.route_length*fraction+step+80)
			if race.track.surface_at(race.track.to_global(here.p)) == spray_on and race.track.surface_at(race.track.to_global(ahead.p)) == spray_on:
				start = here.p
				heading = here.heading
				break
	car.spawn(race.track.to_global(start),heading)
	car.enabled = true
	car.model.velocity = Vector2.from_angle(heading)*22.0
	# Wet scenes stop while the rear wheels are throwing spray, so the plume is in the shot.
	var soaked := 0
	for tick in range(90):
		car.drive({"throttle":1.0,"brake":0.0,"steer":0.0,"handbrake":false,"boost":false,"shift":0,"manual":false,"abs":true,"tcs":true,"absolute":false,"angle":0.0},RR_Benchmarks.DT)
		race.effects.update_effects(race.vehicles,RR_Benchmarks.DT)
		if wetness <= 0.5 and spray_on == "":
			if tick >= 23:break
			continue
		var rear_surface: String = race.track.surface_at(car.world_anchor("rear_axle"),car.level)
		var in_wet := rear_surface == spray_on if spray_on != "" else (race.track.puddle_at(car.world_anchor("rear_axle"),car.level) != "" or rear_surface == "mud")
		# Stop once the spray has built up (powder puffs need longer than water), or the moment the wheels leave the patch.
		if (in_wet and soaked >= (30 if spray_on != "" else 10)) or (not in_wet and soaked > 0):break
		soaked = soaked+1 if in_wet else 0
	race.track.update_weather(4.0)
	# The race is frozen before the start; mark it running so the countdown box does not cover the car.
	race.countdown = 0.0
	race.state = "RUNNING"
	race.timer = 1.0
	game.camera_mode.select(0)
	await game.get_tree().process_frame
	game.cameras[0].position_smoothing_enabled = false
	game.cameras[0].position = car.position
	game.cameras[0].reset_smoothing()
	var scenery: RR_TrackScenery = race.track.scenery
	print("Scene %s: theme %s, %d props, %d gravel cells, puddles %.2f, surface %s, spray particles %d" % [name,scenery.theme,scenery.placed.size(),scenery.gravel.size(),race.track.puddle_level,race.track.surface_at(car.global_position),race.effects.particles.size()])
	return await capture(game,name)

## The course editor with the bridge and ramp tool selected on the figure-eight.
static func editor_view(game: Node) -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.open_editor()
	var editor: RR_CourseEditor = game.course_editor
	editor.load_course(game.track_library.course("overpass_interchange"))
	editor.tool.select(RR_CourseEditor.STRUCTURE_TOOL)
	editor.selected_structure = 0
	await game.get_tree().process_frame
	editor.fit_course()
	print("Editor structures: %d · %s" % [editor.author.structures.size(),editor.report.text])
	return await capture(game,"editor-structures")

## Bridge deck, a car underneath and a customized car on top, plus a car mid-jump.
static func overpass_view(game: Node) -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.effects_pick.select(2)
	var look := {"paint":5,"finish":4,"stripes":2,"stripe_color":1,"wing":2,"roundel":1}
	game.launch({"track":"overpass_interchange","mode":"circuit","count":3,"fast_start":true,
		"mood":"day","devices":[-1],"vehicle_ids":["Iconic_05","TopDown_093","TopDown_200"],"cosmetics":[look]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race):
		return false
	race.set_physics_process(false)
	var center := race.track.to_global(Vector2(1056,704))
	race.vehicles[0].spawn(center+Vector2.from_angle(-PI/4.0)*40.0,-PI/4.0)
	race.vehicles[1].spawn(center+Vector2.from_angle(-PI*0.75)*-20.0,-PI*0.75)
	game.camera_mode.select(0)
	await game.get_tree().process_frame
	game.cameras[0].position_smoothing_enabled = false
	game.cameras[0].position = center
	game.cameras[0].reset_smoothing()
	var ok := await capture(game,"overpass-deck")
	var top := race.vehicles[0].level
	var ramp: Dictionary = race.track.structures.ramps[0]
	var jumper := race.vehicles[0]
	jumper.spawn(race.track.to_global(ramp.center-Vector2.from_angle(float(ramp.heading))*30.0),float(ramp.heading))
	jumper.enabled = true
	jumper.model.velocity = Vector2.from_angle(float(ramp.heading))*30.0
	for tick in range(30):
		if jumper.air > 0.0 and jumper.lift_height() > 6.0:
			break
		jumper.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
	print("Overpass levels: top=%d under=%d jumper air=%.2f lift=%.1f" % [top,race.vehicles[1].level,jumper.air,jumper.lift_height()])
	await game.get_tree().process_frame
	game.cameras[0].position = jumper.position
	game.cameras[0].reset_smoothing()
	return await capture(game,"overpass-jump") and ok

static func cloud_view(game: Node) -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.effects_pick.select(2)
	game.launch({"track":"redline_gp","mode":"circuit","count":1,"fast_start":true,
		"mood":"day","devices":[-1],"vehicle_ids":["Iconic_05"]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race):
		return false
	race.set_physics_process(false)
	race.timer = 12.0
	game.camera_mode.select(0)
	await game.get_tree().process_frame
	game.cameras[0].position_smoothing_enabled = false
	game.cameras[0].position = race.vehicles[0].position
	game.cameras[0].reset_smoothing()
	return await atmosphere_capture(game,"day-clouds")

## Captures the same frozen frame without and with the overlay and reports how much of it changed.
static func atmosphere_capture(game: Node, name: String) -> bool:
	game.atmosphere_toggle.set_pressed_no_signal(false)
	game.update_crt_layers()
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var before := game.get_tree().root.get_texture().get_image()
	game.atmosphere_toggle.set_pressed_no_signal(true)
	game.update_crt_layers()
	game.update_atmosphere_layers()
	var captured := await capture(game,name)
	var after := game.get_tree().root.get_texture().get_image()
	game.atmosphere_toggle.set_pressed_no_signal(false)
	game.update_crt_layers()
	var changed := 0
	var luminance := 0.0
	for y in range(0,before.get_height(),2):
		for x in range(0,before.get_width(),2):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))) > 2.0/255.0:
				changed += 1
			luminance += (b.get_luminance()-a.get_luminance())*255.0
	var samples := float(ceili(before.get_width()/2.0)*ceili(before.get_height()/2.0))
	var fraction := changed/samples
	print("Visual review %s overlay: %.1f%% of pixels changed, mean luminance %+.2f" % [name,fraction*100.0,luminance/samples])
	return captured and fraction > 0.05 and fraction < 0.95

static func shadow_view(game: Node) -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.effects_pick.select(1)
	game.launch({"track":"redline_gp","mode":"circuit","count":1,"fast_start":true,
		"mood":"night","devices":[-1],"vehicle_ids":["Iconic_05"]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race):
		return false
	race.set_physics_process(false)
	race.state = "RUNNING"
	race.timer = 1.0
	var car := race.vehicles[0]
	car.spawn(Vector2(700,240),0.0)
	var position := race.track.to_local(car.world_anchor("headlights"))+Vector2(26,0)
	race.track.add_barrier({"p":[position.x,position.y],"heading":PI/2.0,"variant":"red"})
	race.set_mood("night")
	game.camera_mode.select(0)
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	game.cameras[0].position_smoothing_enabled = false
	game.cameras[0].zoom = Vector2.ONE * 2.0
	game.cameras[0].position = car.position
	game.cameras[0].reset_smoothing()
	if not await capture(game,"night-shadows-low"):
		return false
	game.effects_pick.select(2)
	game.apply_effects_quality()
	if not await capture(game,"night-shadows-high"):
		return false
	var before := flank_tint(game.get_tree().root.get_texture().get_image())
	game.underglow_pick.select(1)
	game.apply_effects_quality()
	var captured := await capture(game,"night-underglow")
	var after := flank_tint(game.get_tree().root.get_texture().get_image())
	game.underglow_pick.select(0)
	game.apply_effects_quality()
	print("Visual review underglow flank tint (G+B)/2-R: off %.1f, cyan %.1f" % [before,after])
	return captured and after > before + 8.0

## Mean cyan excess in 8-bit units in two bands beside the centered car, outside its body and headlight beam.
static func flank_tint(image: Image) -> float:
	var center := image.get_size()/2
	var total := 0.0
	var count := 0
	for band in [-1,1]:
		for y in range(center.y+band*14,center.y+band*22,band):
			for x in range(center.x-20,center.x+20):
				var color := image.get_pixel(x,y)
				total += ((color.g+color.b)*0.5-color.r)*255.0
				count += 1
	return total/maxf(count,1)

static func replay_view(game: Node) -> bool:
	DisplayServer.window_set_size(Vector2i(1280,720))
	game.effects_pick.select(2)
	game.launch({"track":"ridge_stage","mode":"rally","count":1,"fast_start":true,
		"mood":"day","devices":[-1],"vehicle_ids":["Iconic_05"]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race) or race.vehicles.size() != 1:
		return false
	race.set_physics_process(false)
	var car := race.vehicles[0]
	race.record_sample()
	race.timer = 2.08
	car.model.velocity = Vector2(18.0,0.0)
	car.model.telemetry = {"boosting":true,"rear_slip":0.3,"surface":"dirt"}
	race.finalize()
	car.model.telemetry.clear()
	game.show_page("replays")
	game.toggle_replay()
	if game.replay_state == null:
		return false
	game.replay_state.playing = false
	game.replay_state.seek(race.timer)
	game.apply_replay_frame()
	game.cameras[0].position = car.position
	game.cameras[0].reset_smoothing()
	if race.effects.particles.size() != 2 or not await capture(game,"replay-effects"):
		return false
	game.replay_state.seek(0.0)
	game.apply_replay_frame()
	return race.effects.particles.is_empty() and await capture(game,"replay-start")

static func race_view(game: Node, players: int, mood: String, resolution: Vector2i, image_name: String) -> bool:
	DisplayServer.window_set_size(resolution)
	var driver := PreviewDriver.new()
	var devices := [-1] if players == 1 else [-1,0]
	game.launch({"track":"redline_gp","mode":"circuit","laps":3,"count":8,"seed":2,
		"fast_start":true,"mood":mood,"wetness":0.65 if players == 2 else 0.0,
		"devices":devices,"vehicle_ids":["Iconic_05","TopDown_093"],"liveries":["default","default"]},driver)
	if not is_instance_valid(game.race) or game.race.player_count != players:
		return false
	driver.session = game.race
	for frame in range(175):
		await game.get_tree().physics_frame
	if game.race.timer < 2.0 or game.view_huds.size() != players:
		return false
	return await capture(game,image_name)

static func capture(game: Node, name: String) -> bool:
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := game.get_tree().root.get_texture().get_image()
	if image == null or image.is_empty():
		printerr("Could not capture ",name)
		return false
	var path := DIRECTORY.path_join(name+".png")
	var error := image.save_png(path)
	print("Visual review ",name,": window ",DisplayServer.window_get_size(),", canvas ",image.get_size()," · ",ProjectSettings.globalize_path(path))
	return error == OK
