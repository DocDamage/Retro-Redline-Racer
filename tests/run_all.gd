extends SceneTree
const GAME_SCENE := preload("res://main.tscn")
## Run: godot --headless --path . --script res://tests/run_all.gd
var failed := 0
var checked := 0

class TestInputRouter extends RR_InputRouter:
	var pads: Array[int] = [0, 1]
	var pressed: Dictionary = {}
	var axes: Dictionary = {}
	var keys: Dictionary = {}
	func connected_pads() -> Array[int]:
		return pads
	func pad_button_pressed(device: int, button: JoyButton) -> bool:
		return pressed.get(Vector2i(device, button), false)

	func pad_axis(device: int, axis: JoyAxis) -> float:
		return axes.get(Vector2i(device, axis), 0.0)

	func keyboard_pressed(key: Key) -> bool:
		return keys.get(key, false)
func check(value: bool,message: String) -> void:
	checked+=1
	if not value:
		failed+=1
		printerr("FAIL: "+message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var catalog:=RR_Catalog.new()
	if not catalog.load_catalog():quit(1);return
	check(catalog.ids().size() == 557 and catalog.definition("TopDown_522").source_pack == "top_down_500" and catalog.definition("Iconic_09").source_pack == "iconic_cars","both supplements and the original roster are available")
	check_vehicle_art(catalog)
	await check_stock_courses(catalog)
	check_race_rules(catalog)
	check_reset_penalty(catalog)
	await check_local_play(catalog)
	check_control_settings()
	check_career_persistence(catalog)
	check_custom_courses(catalog)
	check_course_editor(catalog)
	check_race_audio()
	check_race_fx(catalog)
	check_race_archive(catalog)
	check_long_replay(catalog)
	await check_menu_navigation()
	check_sandbox_flows()
	check_player_settings(catalog)
	await check_race_service_and_contact(catalog)
	await preload("res://tests/feature_checks.gd").new(self,check).run(catalog)
	var stats: Dictionary=catalog.definition("Hachiroku_Drifter").stats
	var m:=RR_VehicleModel.new(stats)
	var intent:=RR_VehicleModel.intent()
	intent.throttle=1.0
	for i in range(600):m.step(intent,"asphalt","asphalt",0,1.0/60.0)
	check(m.velocity.length()>5.0 and m.velocity.is_finite(),"accelerates with finite velocity")
	check(absf(m.velocity.y)<.001,"straight motion")
	check(RR_VehicleModel.surface_mu("asphalt",1,1)<RR_VehicleModel.surface_mu("asphalt",0,1),"wet surface grip loss")
	check(RR_VehicleModel.surface_mu("sand",0,1)<RR_VehicleModel.surface_mu("dirt",0,1),"sand slower grip")
	check(RR_VehicleModel.tire_force(100,100,50).length()<=50.01,"combined friction circle")
	intent=RR_VehicleModel.intent()
	intent.brake=1.0
	for i in range(1500):
		m.step(intent,"asphalt","asphalt",0,1.0/60.0)
		if m.velocity.length()<.35:break
	check(m.velocity.length()<.35,"brake to stop")
	for i in range(120):m.step(intent,"asphalt","asphalt",0,1.0/60.0)
	check(m.velocity.x<0,"reverse only after stop/hold")
	var loose_start := RR_VehicleModel.new(stats)
	intent = RR_VehicleModel.intent()
	intent.throttle = 1.0
	intent.steer = 0.9
	var launch_distance := 0.0
	for i in range(120):
		launch_distance += loose_start.step(intent,"sand","sand",1.0,RR_Benchmarks.DT).length()
	check(launch_distance > 5.0, "wet sand steering launch makes forward progress")
	var results:=RR_Benchmarks.all(catalog)
	check(results.size()==catalog.ids().size(),"all roster benchmarked")
	var classes := {}
	for id in results:
		classes[results[id]["class"]] = true
		check(float(results[id].dry.peak_kmh)>10.0 and is_finite(float(results[id].dry.peak_kmh)),"finite benchmark "+str(id))
		for surface: String in ["dry", "wet", "dirt"]:
			var row: Dictionary = results[id][surface]
			check(row.stopped and row.brake_distance_m > 0.0 and is_finite(row.brake_distance_m), "%s stops on %s" % [id, surface])
			check(row.peak_yaw_rad_s > 0.0 and is_finite(row.peak_yaw_rad_s), "%s turns on %s" % [id, surface])
	check(classes.size() == 5 and results.Formula_Grand_Prix["class"] == "S" and results.Hyper_Electric_Future["class"] == "S", "measured stock ratings span all five performance classes")
	for id: String in RR_Career.STARTERS:
		check(results[id]["class"] == "D", "%s keeps measured starter eligibility" % id)
	var report_err:=RR_SaveStore.write("user://qa/vehicle_benchmarks.json",results)
	check(report_err==OK,"benchmark report")
	var career:=RR_Career.new(catalog,true)
	check(career.choose_starter("Classic_Bug"),"starter transaction")
	check(not career.choose_starter("Classic_Bug"),"no duplicate starter")
	check(career.eligible(RR_Career.EVENTS[0],career.profile.active),"starter D event eligible")
	var initial_rating: int = career.effective(career.profile.active).rating
	var old:=int(career.profile.credits)
	check(career.buy_equip(career.profile.active,"race_tires"),"purchase tires")
	check(career.buy_equip(career.profile.active,"race_tires"),"re-equip tires")
	check(int(career.profile.credits)==old-1500,"re-equip not charged twice")
	var upgraded := career.effective(career.profile.active)
	check(int(upgraded.rating) > initial_rating and int(upgraded.rating) == RR_Benchmarks.performance_rating(RR_Benchmarks.measure(upgraded)), "garage performance class comes from measured installed parts")
	check(career.unequip(career.profile.active,"race_tires") and int(career.effective(career.profile.active).rating) == initial_rating, "removing a part restores the stock performance rating")
	check(career.buy_equip(career.profile.active,"race_tires"), "previously purchased part stays available")
	check(career.tune(career.profile.active,{"brake_bias":.99},"track"),"bounded tuning")
	check(float(career.effective(career.profile.active).brake_bias)<=.75,"brake bias cap")
	var replay:=RR_Replay.new([{"t":0.0,"poses":{"a":{"p":[0,0],"angle":3.1,"visible":true}}},{"t":1.0,"poses":{"a":{"p":[10,0],"angle":-3.1,"visible":true}}}])
	replay.seek(.5)
	check(absf(float(replay.poses().a.p.x)-5)<.001,"replay interpolation")
	check(absf(absf(float(replay.poses().a.angle))-PI)<.05,"wrap-aware heading")
	var ghost := RR_Replay.extract_ghost(replay.samples, "a", 0.25, 0.75)
	check(ghost.size() == 2 and is_equal_approx(ghost.front().poses.a.p[0], 2.5) and is_equal_approx(ghost.back().t, 0.5), "ghost boundaries interpolate to lap timing")
	print("RR unit checks ",checked,"; failures ",failed)
	quit(0 if failed==0 else 1)

func check_vehicle_art(catalog: RR_Catalog) -> void:
	var invalid := catalog.verify_all()
	check(invalid.is_empty(), "all livery textures import at expected dimensions: " + str(invalid))
	check(catalog.verify_manifest_textures().is_empty(), "all manifest textures import at expected dimensions")
	var fixture := RR_Catalog.new()
	fixture.data = catalog.data.duplicate(true)
	var metadata: Dictionary = fixture.data.textures.values()[0]
	metadata.size[0] = int(metadata.size[0])+1
	check(fixture.verify_manifest_textures().size() == 1, "the packaged inventory check detects an incorrect texture size")
	if not invalid.is_empty():
		return
	var course := RR_Track.new()
	root.add_child(course)
	var lab: Dictionary = RR_Catalog.read_json("res://data/tracks/vehicle_lab.json")
	var zone: Dictionary = lab.zones[0]
	var cell := Vector2i(ceili(float(zone.rect[0]) / 16.0), ceili(float(zone.rect[1]) / 16.0))
	lab.paint_cells.append([cell.x, cell.y, "sand" if zone.surface != "sand" else "dirt"])
	check(course.setup(lab, catalog), "vehicle laboratory loads its real terrain and props")
	check(course.surface_at(Vector2(cell * 16) + Vector2.ONE) == lab.paint_cells.back()[2], "surface brush overrides the underlying terrain zone")
	var start: Vector2 = course.points[0]
	var heading: float = (course.points[1] - start).angle()
	var livery_count := 0
	for id: String in catalog.ids():
		var definition := catalog.definition(id)
		var car := RR_Vehicle.new()
		root.add_child(car)
		var ready := car.setup(definition, "default", catalog, course, id)
		check(ready, "%s spawns with its original art" % id)
		if ready:
			car.spawn(start, heading)
			var intent := RR_VehicleModel.intent()
			intent.throttle = 1.0
			for tick in range(60):
				car.drive(intent, RR_Benchmarks.DT)
			check(car.position.distance_to(start) > 1.0, "%s drives on laboratory terrain" % id)
			car.spawn(Vector2(125,80),PI*0.5)
			var front := car.world_anchor("front_axle")
			var rear := car.world_anchor("rear_axle")
			var lamp := car.world_anchor("headlights")
			var exhaust := car.world_anchor("exhaust")
			check(is_equal_approx(front.x,125.0) and is_equal_approx(rear.x,125.0) and lamp.y > front.y and front.y > 80.0 and rear.y < 80.0 and exhaust.y < rear.y and is_zero_approx(car.sprite.global_rotation),"%s anchors follow physical heading independently of the atlas frame" % id)
			for key: String in definition.liveries:
				livery_count += 1
				var loaded := car.set_livery(key, catalog)
				check(loaded, "%s selects livery %s" % [id, key])
				if not loaded:
					continue
				var atlas := car.sprite.texture as AtlasTexture
				var width := int(car.livery.frame_size[0])
				car.spawn(Vector2.ZERO, 0.0)
				check(is_equal_approx(atlas.region.position.x, int(car.livery.right_frame) * width), "%s/%s right-facing frame" % [id, key])
				var used_frames := {}
				var aligned := true
				car.residual = true
				var count := RR_Vehicle.frame_count(car.livery)
				check(count == 64 and atlas.atlas.get_width() == width*64,"%s/%s uses its 64-direction sheet" % [id, key])
				for direction in range(count):
					var angle := (float(direction)+0.49)*TAU/count
					car.spawn(Vector2.ZERO,angle)
					used_frames[atlas.region.position.x] = true
					var expected := posmod(int(car.livery.right_frame)+direction*int(car.livery.step_sign),count)
					aligned = aligned and is_equal_approx(atlas.region.position.x,float(expected*width)) and is_equal_approx(car.sprite.global_rotation,0.49*TAU/count)
				check(used_frames.size() == count and aligned, "%s/%s uses all signed directional frames with bounded residual rotation" % [id, key])
				car.residual = false
		car.free()
	course.free()
	check(livery_count == 726, "726 livery sheets exercised in engine")

func check_stock_courses(catalog: RR_Catalog) -> void:
	var registry: Dictionary = RR_Catalog.read_json("res://data/track_registry.json")
	var registered := registry.tracks.map(func(entry: Dictionary)->String:return str(entry.id)) as Array
	for id: String in RR_TrackLibrary.STOCK:
		check(id in registered,"foundational shipped course in the registry: " + id)
	var footprint := Vector2.ZERO
	for id: String in catalog.ids():
		footprint = footprint.max(RR_Catalog.vec(catalog.definition(id).size_px))
	var shape := RectangleShape2D.new()
	shape.size = footprint
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	var library := RR_TrackLibrary.new(catalog)
	for entry: Dictionary in registry.tracks:
		var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/%s.json" % entry.id)
		if not spec.get("defaults",{}).is_empty():
			var issue := library.validate(spec)
			check(issue.is_empty(), "%s meets the runtime import contract: %s" % [entry.id,issue])
		var course := RR_Track.new()
		root.add_child(course)
		var loaded := course.setup(spec, catalog)
		check(loaded and spec.revision == entry.revision, "%s loads current registry revision" % entry.id)
		if loaded:
			await physics_frame
			for slot: Dictionary in spec.grid:
				var position := RR_Catalog.vec(slot.p)
				query.transform = Transform2D(float(slot.heading), position)
				check(course.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty(), "%s grid clear at %s" % [entry.id, position])
			for gate: Dictionary in spec.gates:
				var center := RR_Catalog.vec(gate.p)
				var forward := Vector2.from_angle(float(course.sample(float(gate.distance)).heading)) * 4.0
				var outside := forward.normalized().orthogonal() * (float(gate.width) * 0.5 + 2.0)
				check(course.gate_crossed(int(gate.id), center - forward, center + forward), "%s gate %d follows route" % [entry.id, gate.id])
				check(not course.gate_crossed(int(gate.id), center + forward, center - forward), "%s gate %d rejects wrong way" % [entry.id, gate.id])
				check(not course.gate_crossed(int(gate.id), center - forward + outside, center + forward + outside), "%s gate %d rejects bypass" % [entry.id, gate.id])
		course.free()

func check_race_rules(catalog: RR_Catalog) -> void:
	var dt := RR_Benchmarks.DT
	for mode: String in ["circuit", "time_trial", "drag", "rally", "elimination", "drift"]:
		var track_id: String = {"drag":"quarter_mile", "rally":"ridge_stage"}.get(mode,"redline_gp")
		var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/%s.json" % track_id)
		var session := RR_RaceSession.new()
		root.add_child(session)
		var ready := session.setup(catalog, spec, {"mode":mode,"laps":1,"count":2,"fast_start":true})
		check(ready, "%s session accepts compatible course" % mode)
		if not ready:
			session.free()
			continue
		session.set_physics_process(false)
		session._physics_process(dt)
		check(session.state == "RUNNING" and session.timer == 0.0, "%s opens timing at GO" % mode)
		var car: RR_Vehicle = session.vehicles[0]
		var row: Dictionary = session.progress[car.id]
		if mode == "elimination":
			session.timer = 25.0
			session._physics_process(dt)
			var removed := 0
			for entrant in session.vehicles:
				if session.progress[entrant.id].status == "ELIMINATED" and entrant.collision_layer == 0:
					removed += 1
			check(session.state == "RESULTS" and removed == 1 and session.finish_order.size() == 1, "elimination completes and clears eliminated collisions")
		elif mode == "drift":
			check_drift_chain(session,car,row)
			row.chain = 40.0
			row.chain_grace = 0.5
			car.model.velocity = Vector2.ZERO
			var previous_score: float = row.score
			session.timer = session.max_time
			session._physics_process(dt)
			check(session.state == "RESULTS" and is_equal_approx(row.score, previous_score+40.0), "drift banks remaining chain at expiry")
		else:
			cross_gate(session, car, row, 1)
			check(row.next_gate == 0, "%s rejects out-of-order crossing" % mode)
			cross_gate(session, car, row, 0)
			if mode == "time_trial":
				row.valid = false
			for gate in range(1, spec.gates.size()):
				cross_gate(session, car, row, gate)
			if spec.closed:
				cross_gate(session, car, row, 0)
			if mode == "time_trial":
				check(row.status == "ACTIVE" and row.best == null and not session.lap_events[0].valid, "invalid time trial lap cannot finish or enter ghost records")
				check(row.best_sectors.is_empty(),"invalid lap does not set personal sector bests")
				for gate in range(1, spec.gates.size()):
					cross_gate(session, car, row, gate)
				cross_gate(session, car, row, 0)
			check(row.status == "FINISHED", "%s classifies ordered finish" % mode)
			check(row.best_sectors.size() == spec.gates.size()-int(not spec.closed) and is_equal_approx(float(row.last_split.seconds),1.0), "%s measures individual completed sectors" % mode)
			if not spec.closed:
				check(row.sectors.size() == spec.gates.size()-1 and is_equal_approx(row.time, float(spec.gates.size()-1)), "%s times elapsed gate-to-gate and records sectors" % mode)
		session.free()

func check_drift_chain(session: RR_RaceSession, car: RR_Vehicle, row: Dictionary) -> void:
	cross_gate(session,car,row,0)
	drift_at(session,car,row,25.0)
	var first: float = row.chain
	drift_at(session,car,row,31.0)
	var second: float = row.chain
	check(first > 0.0 and second-first > first and RR_RaceSession.drift_multiplier(row) > 1.0, "advancing with eligible slip grows the drift multiplier")
	drift_at(session,car,row,25.0)
	drift_at(session,car,row,31.0)
	check(is_equal_approx(row.chain,second), "repeating a scored section does not earn drift points")
	drift_at(session,car,row,37.0)
	car.impacts += 1
	drift_at(session,car,row,43.0)
	check(row.chain == 0.0 and row.score == 0.0 and RR_RaceSession.drift_multiplier(row) == 1.0, "impact discards the unbanked drift chain and multiplier")
	drift_at(session,car,row,49.0)
	var earned: float = row.chain
	for tick in range(7):
		drift_at(session,car,row,49.0)
	check(earned > 0 and row.chain == 0 and is_equal_approx(row.score,earned), "drift grace expiry banks the chain exactly once")
	drift_at(session,car,row,55.0)
	var frontier: float = row.drift_frontier
	check(row.chain > 0.0 and session.reset_car(car,row) and row.chain == 0.0 and row.score == earned and row.drift_frontier == frontier and RR_RaceSession.drift_multiplier(row) == 1.0, "reset clears unbanked drift without rewarding the previously scored section again")
	var rival := session.vehicles[1]
	var rival_row: Dictionary = session.progress[rival.id]
	cross_gate(session,rival,rival_row,0)
	for index in range(1,session.track.spec.gates.size()):
		cross_gate(session,rival,rival_row,index)
	rival_row.chain = 60.0
	cross_gate(session,rival,rival_row,0)
	check(rival_row.status == "FINISHED" and rival_row.score == 60.0 and rival_row.chain == 0.0, "the selected drift lap limit banks the chain at the finish line")

func drift_at(session: RR_RaceSession, car: RR_Vehicle, row: Dictionary, distance: float) -> void:
	var sample := session.track.sample(distance)
	car.position = sample.p
	car.previous_position = car.position
	car.model.velocity = Vector2.from_angle(float(sample.heading))*12.0
	car.model.heading = float(sample.heading)-0.45
	session.update_progress(car,row,0.1)

func check_reset_penalty(catalog: RR_Catalog) -> void:
	var session := RR_RaceSession.new()
	root.add_child(session)
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	var router := TestInputRouter.new()
	router.keys[KEY_W] = true
	session.router = router
	if not session.setup(catalog,spec,{"mode":"circuit","count":1,"reset_delay":1.0,"fast_start":true}):
		check(false,"reset fixture starts a one-car circuit")
		session.free()
		return
	session.set_physics_process(false)
	var dt := RR_Benchmarks.DT
	session._physics_process(dt)
	var car := session.vehicles[0]
	var row: Dictionary = session.progress[car.id]
	cross_gate(session,car,row,0)
	cross_gate(session,car,row,1)
	var checkpoint: int = row.next_gate
	var reset_at := session.timer
	var original := car.position
	check(session.reset_car(car,row) and row.resets == 1 and not row.valid and row.next_gate == checkpoint and car.previous_position == car.position and car.position != original,"reset invalidates the lap without advancing the checkpoint or retaining a teleport segment")
	var restarted := car.position
	check(not session.reset_car(car,row) and is_equal_approx(row.reset_until,reset_at+1.0),"the configured reset delay prevents repeat resets")
	for tick in range(59):
		session._physics_process(dt)
	check(car.position == restarted and row.next_gate == checkpoint and session.timer > reset_at,"reset hold consumes race time with no movement or gate credit")
	for tick in range(12):
		session._physics_process(dt)
	check(car.position.distance_to(restarted) > 0.0 and row.next_gate == checkpoint,"normal driving resumes once the configured reset delay expires")
	session.free()

func cross_gate(session: RR_RaceSession, car: RR_Vehicle, row: Dictionary, index: int) -> void:
	var gate: Dictionary = session.track.spec.gates[index]
	var position := RR_Catalog.vec(gate.p)
	var direction := Vector2.from_angle(float(gate.heading))
	car.previous_position = position - direction
	car.position = position + direction
	session.timer += 1.0
	session.update_progress(car, row, RR_Benchmarks.DT)

func check_local_play(catalog: RR_Catalog) -> void:
	var shell := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(shell)
	shell.clear_world()
	shell.build_views(2)
	var session := RR_RaceSession.new()
	shell.views[0].add_child(session)
	var router := TestInputRouter.new()
	session.router = router
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	var ready := session.setup(catalog, spec, {"players":2,"devices":[0,1],"count":2})
	check(ready, "two pads configure two player-controlled vehicles")
	if ready:
		check(shell.views[1].find_world_2d() == session.get_world_2d() and shell.cameras[0] != shell.cameras[1] and shell.view_huds[0] != shell.view_huds[1], "split views share the race world with independent cameras and HUDs")
		shell.race = session
		for slot in range(2):
			shell.view_huds[slot].bind_track(session.track,slot)
		session.vehicles[0].model.velocity = Vector2(4,0)
		session.vehicles[1].model.velocity = Vector2(12,0)
		shell.update_race_huds()
		check(shell.view_huds[0].data.name == "Player 1" and shell.view_huds[1].data.name == "Player 2" and shell.view_huds[1].data.speed > shell.view_huds[0].data.speed, "split HUDs read their own racer telemetry")
		check(shell.view_huds[0].dots[0].local and not shell.view_huds[1].dots[0].local and shell.view_huds[1].dots[1].local, "both minimaps distinguish their local racer")
		session.state = "RUNNING"
		session.timer = 2.0
		shell.driving_line.set_pressed_no_signal(true)
		for racer in session.vehicles:
			session.progress[racer.id].segment_s = session.track.cumulative[1]-55.0
		session.vehicles[0].model.velocity = Vector2(60.0,0.0)
		session.vehicles[1].model.velocity = Vector2(3.0,0.0)
		shell.update_race_huds()
		check(str(shell.view_huds[0].data.notice).begins_with("Brake · ") and "km/h" in shell.view_huds[0].data.notice and shell.view_huds[1].data.notice.is_empty(),"braking text and target speed appear only in the fast player's view")
		var warning_row: Dictionary = session.progress[session.vehicles[0].id]
		warning_row.wrong_way = true
		shell.update_race_huds()
		check(shell.view_huds[0].data.notice == "Wrong way","wrong-way warnings take precedence over braking guidance")
		warning_row.wrong_way = false
		session.paused = true
		shell.update_race_huds()
		check(shell.view_huds[0].data.notice == "Paused" and not shell.view_huds[0].data.has("guidance"),"pause suppresses braking guidance")
		session.paused = false
		session.state = "COUNTDOWN"
		session.timer = 0.0
		shell.driving_line.set_pressed_no_signal(false)
		session.vehicles[0].model.velocity = Vector2(4,0)
		session.vehicles[1].model.velocity = Vector2(12,0)
		var car: RR_Vehicle = session.vehicles[0]
		shell.reduced_motion.set_pressed_no_signal(false)
		shell.camera_mode.select(0)
		car.impacts += 2
		shell.update_camera(0,car,RR_Benchmarks.DT)
		shell.update_camera(1,session.vehicles[1],RR_Benchmarks.DT)
		check(is_equal_approx(shell.cameras[0].offset.length(),3.0) and shell.cameras[1].offset == Vector2.ZERO, "camera shake is bounded and isolated to the impacted player")
		shell.update_camera(0,car,0.25)
		check(shell.cameras[0].offset == Vector2.ZERO, "camera shake decays after an impact")
		car.impacts += 1
		shell.reduced_motion.set_pressed_no_signal(true)
		shell.camera_mode.select(1)
		shell.update_camera(0,car,RR_Benchmarks.DT)
		check(shell.cameras[0].offset == Vector2.ZERO and shell.cameras[0].ignore_rotation, "reduced motion suppresses shake and camera rotation")
		var row: Dictionary = session.progress[car.id]
		car.model.velocity = Vector2(-6,0)
		car.model.heading = PI
		session.update_direction(car,row,0.0,0.25)
		check(not row.wrong_way, "brief reverse motion does not flash a warning")
		session.update_direction(car,row,0.0,0.6)
		check(row.wrong_way, "sustained travel against route triggers a warning")
		car.model.velocity = Vector2(6,0)
		car.model.heading = 0.0
		session.update_direction(car,row,0.0,0.4)
		check(not row.wrong_way, "wrong-way warning clears after forward travel")
		check(not router.assign([0,0]) and router.devices == [0,1], "duplicate device rejection preserves assignments")
		check(not router.assign([0,-1]), "keyboard assignment belongs to player one")
		await process_frame
		router.axes[Vector2i(1, JOY_AXIS_TRIGGER_RIGHT)] = 0.8
		router.axes[Vector2i(0, JOY_AXIS_LEFT_X)] = -0.6
		var first := router.sample(0)
		var second := router.sample(1)
		check(first.throttle == 0.0 and is_equal_approx(first.steer, -0.6) and second.steer == 0.0 and is_equal_approx(second.throttle, 0.8), "two pads isolate throttle and steering")
		session.paused = true
		shell.crt_toggle.set_pressed_no_signal(true)
		shell.effects_pick.select(2)
		shell.update_crt_layers()
		check(shell.crt_layers.size() == 2 and shell.crt_layers[0].visible and shell.crt_layers[1].visible and shell.crt_layers[1].get_index() < shell.view_huds[1].get_index(),"CRT scanlines apply to each race viewport beneath the HUD")
		shell.effects_pick.select(0)
		shell.apply_effects_quality()
		check(not shell.crt_layers[0].visible and not shell.crt_layers[1].visible,"effects off bypasses CRT scanlines")
		shell.crt_toggle.set_pressed_no_signal(false)
		shell.effects_pick.select(2)
		shell.apply_effects_quality()
		shell.underglow_pick.select(1)
		shell.apply_effects_quality()
		check(session.lighting.underglow == 1,"display underglow choice reaches the shared race lighting")
		check(shell.atmosphere_layers.size() == 2 and not shell.atmosphere_layers[0].visible,"cloud and fog overlay is built per view and stays off by default")
		shell.atmosphere_toggle.set_pressed_no_signal(true)
		shell.update_crt_layers()
		var fog_layer: RR_AtmosphereOverlay = shell.atmosphere_layers[1]
		var fog_parent: Node = fog_layer.get_parent()
		check(shell.atmosphere_layers[0].visible and fog_layer.visible and fog_layer.get_index() > shell.views[1].get_index() and fog_layer.get_index() < shell.rain_layers[1].get_index() and fog_layer.get_index() < shell.crt_layers[1].get_index() and fog_layer.get_index() < shell.view_huds[1].get_index() and fog_parent == shell.view_huds[1].get_parent(),"each view draws fog above the world and below rain, CRT and HUD")
		shell.cameras[1].position += Vector2(160,40)
		await process_frame
		shell.update_atmosphere_layers()
		var first_inverse: Transform2D = shell.views[0].canvas_transform.affine_inverse()
		var second_inverse: Transform2D = shell.views[1].canvas_transform.affine_inverse()
		check((shell.atmosphere_layers[0].parameter("world_origin") as Vector2).distance_to(first_inverse.origin) < 0.01 and (fog_layer.parameter("world_origin") as Vector2).distance_to(second_inverse.origin) < 0.01 and (fog_layer.parameter("world_x") as Vector2).distance_to(second_inverse.x) < 0.0001,"fog is anchored to each player's own camera")
		check((fog_layer.parameter("drift") as Vector2).distance_to(RR_AtmosphereOverlay.DRIFT*session.timer) < 0.01 and fog_layer.parameter("octaves") == 3,"fog drift follows the shared race clock with full detail at High")
		var frozen_drift: Vector2 = fog_layer.parameter("drift")
		session._physics_process(RR_Benchmarks.DT)
		shell.update_atmosphere_layers()
		check(fog_layer.parameter("drift") == frozen_drift,"pause freezes cloud and fog drift")
		shell.effects_pick.select(1)
		shell.apply_effects_quality()
		shell.update_atmosphere_layers()
		check(fog_layer.visible and fog_layer.parameter("octaves") == 1,"low effects keep a single fog octave")
		shell.effects_pick.select(0)
		shell.apply_effects_quality()
		check(not shell.atmosphere_layers[0].visible and not fog_layer.visible,"effects off removes the cloud and fog overlay")
		shell.atmosphere_toggle.set_pressed_no_signal(false)
		shell.effects_pick.select(2)
		shell.apply_effects_quality()
		shell.underglow_pick.select(0)
		shell.apply_effects_quality()
		var countdown := session.countdown
		session._physics_process(RR_Benchmarks.DT)
		check(session.countdown == countdown, "pause freezes the shared countdown")
		router.pressed[Vector2i(1, JOY_BUTTON_Y)] = true
		check(not router.sample(0).reset and router.sample(1).reset and not router.sample(1).reset, "pad two reset is isolated and edge-triggered")
		router.pressed[Vector2i(0, JOY_BUTTON_RIGHT_SHOULDER)] = true
		check(router.sample(0).shift == 1 and router.sample(1).shift == 0, "pad one shift is isolated")
		check(router.assign([-1,1]), "keyboard and pad configure independent slots")
		check(not router.sample(0).reset and router.sample(1).reset, "player two controller cannot reset the keyboard car")
		router.pads.erase(1)
		check(not router.all_connected() and not router.sample(1).reset and router.sample(1).throttle == 0.0, "disconnected pad returns neutral input")
		shell.refresh_devices()
		check(shell.page == "pause" and shell.controller_recovery.visible and shell.paused and session.paused and shell.recovery_devices[0].get_selected_id() == 1, "controller loss opens recovery while preserving the connected player's assignment")
		shell.toggle_pause()
		check(session.paused and router.devices == [-1,1], "resume is blocked while a player has no connected device")
		router.pads.append(7)
		shell.refresh_devices()
		check(shell.recovery_devices[1].get_item_index(9) >= 0 and session.paused,"new controller appears without resuming the race")
		shell.recovery_devices[1].select(shell.recovery_devices[1].get_item_index(9))
		shell.toggle_pause()
		check(not session.paused and not shell.controller_recovery.visible and router.devices == [-1,7] and shell.last_race_config.devices == [-1,7], "replacement resumes both players and is retained for a rematch")
		router.pads.erase(7)
		shell.refresh_devices()
		router.pads.append(7)
		shell.refresh_devices()
		check(session.paused and shell.recovery_devices[1].get_selected_id() == 9,"reconnecting the original controller restores its selection without resuming")
		shell.toggle_pause()
		check(not session.paused and router.devices == [-1,7],"explicit resume restores the reconnected player")
	shell.free()

func check_control_settings() -> void:
	var path := "user://qa/controls_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	var saved := {"schema":1, "keyboard":{"throttle":["key",KEY_I],"reset":["key",KEY_ESCAPE]},
		"pads":[{"boost":["button",JOY_BUTTON_START]}, {"throttle":["axis",JOY_AXIS_RIGHT_Y,-1],"reset":["button",JOY_BUTTON_X]}],
		"deadzones":[0.18,0.3]}
	check(RR_SaveStore.write(path, saved) == OK, "control settings persist to disk")
	var router := TestInputRouter.new()
	router.load_bindings(RR_SaveStore.recover(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(router.assign([-1, 1]), "remapped profiles attach to local slots")
	router.keys[KEY_I] = true
	router.axes[Vector2i(1, JOY_AXIS_RIGHT_Y)] = -0.24
	check(router.sample(0).throttle == 1.0 and router.sample(1).throttle == 0.0, "saved keyboard binding works and P2 deadzone filters stick drift")
	router.axes[Vector2i(1, JOY_AXIS_RIGHT_Y)] = -0.75
	router.pressed[Vector2i(1, JOY_BUTTON_X)] = true
	var second := router.sample(1)
	check(is_equal_approx(second.throttle, 0.75) and second.reset and not router.sample(0).reset, "saved P2 axis direction and button remain slot-local")
	check(not router.keyboard_bindings.has("reset") and not router.pad_bindings[0].has("boost"), "reserved pause controls cannot be remapped")

func check_career_persistence(catalog: RR_Catalog) -> void:
	var path := "user://qa/career_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	var event: Dictionary = RR_Career.EVENTS[0]
	for starter: String in RR_Career.STARTERS:
		var trial := RR_Career.new(catalog, true)
		check(trial.choose_starter(starter) and trial.eligible(event, trial.profile.active), "%s can enter the first event" % starter)
	var career := RR_Career.new(catalog, false, path)
	check(career.choose_starter("Classic_Bug"), "career starter persists")
	var instance: String = career.profile.active
	var session := RR_RaceSession.new()
	root.add_child(session)
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	check(session.setup(catalog, spec, {"mode":"circuit","context":"career","event":event,"instance":instance,"laps":event.laps,"count":1,"vehicle_ids":["Classic_Bug"]}), "career builds a session for the active instance")
	session.set_physics_process(false)
	var car: RR_Vehicle = session.vehicles[0]
	car.model.health = 0.78
	var row: Dictionary = session.progress[car.id]
	cross_gate(session, car, row, 0)
	for lap in range(event.laps):
		for gate in range(1, spec.gates.size()):
			cross_gate(session, car, row, gate)
		cross_gate(session, car, row, 0)
	session.finalize()
	var result := session.result.duplicate(true)
	session.free()
	var wrong_context := result.duplicate(true)
	wrong_context.context = "sandbox"
	check(not career.settle(wrong_context, event, instance) and career.profile.credits == 5000, "sandbox result cannot pay career credits")
	var altered := event.duplicate(true)
	altered.reward = 999999
	check(career.settle(result, altered, instance) and career.profile.credits == 6500 and is_equal_approx(career.profile.owned[instance].condition, 0.78), "settlement uses canonical rewards and persists condition")
	check(career.select_instance(instance), "settled ledger copied into the previous save")
	check(RR_SaveStore.write(path, {"schema":1,"credits":-1}) == OK, "test writes a semantically invalid primary")
	var reloaded := RR_Career.new(catalog, false, path)
	check(reloaded.load_profile() and reloaded.profile.ledger.has(result.run_id) and "recovered" in reloaded.load_notice, "semantically invalid career primary falls back to settled backup and reports recovery")
	check(not reloaded.settle(result, event, instance) and reloaded.profile.credits == 6500, "career cannot pay twice after recovery")
	check(reloaded.grant_license("National_D", float(RR_Career.LICENSE_TESTS.National_D.medals[1]), true) and not reloaded.grant_license("Club_C", -1.0, true), "license staging rejects impossible times")
	check(reloaded.create_championship("Test Cup", [{"track":"redline_gp","laps":3}], ["Kenji Sato"]), "championship accepts a compatible course and named rival")
	var cup_result := result.duplicate(true)
	cup_result.context = "championship"
	cup_result.round = 1
	check(not reloaded.championship_round(cup_result), "championship rejects a result from the wrong round")
	cup_result.round = 0
	check(reloaded.championship_round(cup_result) and not reloaded.championship_round(cup_result) and reloaded.championship_standings()[0].points == 25, "championship settles once and builds standings")
	check_collection_progression(reloaded,event,result,instance)
	check_class_progression(catalog,path+"_progression.json",result)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	check_career_load_status(catalog,path)
	check_career_drift_achievement(catalog,path+"_drift.json")

func check_career_drift_achievement(catalog: RR_Catalog, path: String) -> void:
	var progress := RR_Career.new(catalog,false,path)
	check(progress.choose_starter("Classic_Bug"),"drift career fixture persists a starter")
	var shell := GAME_SCENE.instantiate()
	root.add_child(shell)
	shell.career = progress
	if not shell.career_available:
		shell.career_available = true
		shell.build_career()
	shell.show_page("achievements")
	check("Sideways Legend · Locked" in shell.achievement_rows.sideways_legend.text,"career shows the drift achievement before it is earned")
	var events: Array = RR_Career.EVENTS.map(func(event: Dictionary):return event.id)
	shell.selected_event.select(events.find("quarry_drift_trial"))
	for score in [1200.0,10000.0]:
		shell.show_page("events")
		shell.enter_event()
		var trial: RR_RaceSession = shell.race
		check(is_instance_valid(trial) and trial.mode == "drift" and trial.max_time == 120 and trial.track.spec.id == "quarry_drift","the Career menu opens the timed Quarry Drift Trial")
		if not is_instance_valid(trial):break
		trial.set_physics_process(false)
		trial.timer = trial.max_time
		for car in trial.vehicles:
			var row: Dictionary = trial.progress[car.id]
			row.chain = score if row.player else 0.0
			trial.finish_drift(car,row)
		trial.finalize()
		if score < 2500.0:
			check(progress.profile.credits == 5000 and progress.profile.stats.wins == 0 and "2500 points" in shell.status.text,"a low drift score pays no credits and explains the cutoff")
		else:
			check(progress.profile.credits == 6750 and "Achievement earned · Sideways Legend" in shell.status.text,"qualifying drift result pays once and announces the achievement")
	var reloaded := RR_Career.new(catalog,false,path)
	check(reloaded.load_profile() and reloaded.profile.achievements.has("sideways_legend") and reloaded.profile.stats.races == 2 and reloaded.profile.stats.wins == 1,"the unlock and career statistics survive reload")
	shell.career = reloaded
	shell.show_page("achievements")
	check("Sideways Legend · Earned" in shell.achievement_rows.sideways_legend.text and "2 races · 1 wins" in shell.career_statistics.text,"career shows earned achievements and persisted totals")
	shell.free()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func check_career_load_status(catalog: RR_Catalog, path: String) -> void:
	var career := RR_Career.new(catalog,false,path)
	check(career.load_profile() and "No career save" in career.load_notice and not FileAccess.file_exists(path), "missing career save starts a fresh profile without writing")
	var malformed := FileAccess.open(path,FileAccess.WRITE)
	malformed.store_string("{")
	malformed.close()
	check(not career.load_profile() and "damaged" in career.last_error and FileAccess.get_file_as_string(path) == "{", "corrupt career without backup is diagnosed and preserved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(RR_SaveStore.write(path,{"schema":2}) == OK and not career.load_profile() and "version" in career.last_error and RR_SaveStore.read(path).schema == 2, "unsupported career version is diagnosed and preserved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path))
	check(not career.load_profile() and "Could not read" in career.last_error, "unreadable career path is diagnosed separately from corrupt data")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func check_collection_progression(career: RR_Career, event: Dictionary, template: Dictionary, starter: String) -> void:
	var salary := template.duplicate(true)
	var player: Dictionary = salary.rows[0]
	player.place = 3
	var first := player.duplicate(true)
	first.player = false
	first.name = "Kenji Sato"
	first.place = 1
	var second := first.duplicate(true)
	second.name = "Elena Rossi"
	second.place = 2
	salary.rows = [first,second,player]
	var available := career.dealer(true)
	available.sort_custom(func(a: Dictionary,b: Dictionary)->bool:return a.price<b.price)
	var finishes := 0
	var bought := 0
	for offer: Dictionary in available:
		if offer.vehicle == career.profile.owned[starter].vehicle:continue
		while float(career.profile.credits) < float(offer.price) and finishes < 60:
			salary.run_id = "qa_collection_%d" % finishes
			if not career.settle(salary,event,starter):break
			finishes += 1
		if not career.buy_vehicle(offer.vehicle,true):break
		var acquired: Dictionary = career.profile.owned[career.profile.active]
		if acquired.vehicle != offer.vehicle or acquired.distance_m != 18000.0 or not is_equal_approx(acquired.condition,0.85):break
		bought += 1
		if bought == 9:break
	check(bought == 9 and finishes > 0 and career.profile.owned.size() == 10 and "growing_garage" in career.profile.achievements, "third-place payouts can fund nine distinct used purchases and Growing Garage")

func check_class_progression(catalog: RR_Catalog, path: String, reference: Dictionary) -> void:
	var career := RR_Career.new(catalog,false,path)
	if not career.choose_starter("Compact_Rally_Hatch"):
		check(false,"fresh class progression starts with the stock D hatch")
		return
	var offers := career.dealer(true)
	offers.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.price < b.price)
	var earnings := 0
	var spending := 0
	var previous_id: String = career.profile.active
	for tier in range(2):
		var current: Dictionary = RR_Career.EVENTS[tier]
		var target: Dictionary = RR_Career.EVENTS[tier+1]
		var choices := offers.filter(func(offer: Dictionary) -> bool: return offer["class"] == target["class"])
		if choices.is_empty():
			check(false,"used dealer has a stock offer for Class %s" % target["class"])
			break
		var offer: Dictionary = choices[0]
		var salary := reference.duplicate(true)
		salary.track = current.track
		salary.mode = current.mode
		salary.event_id = current.id
		salary.instance_id = previous_id
		var player: Dictionary = salary.rows[0]
		player.place = 3
		player.laps = current.laps
		player.vehicle = career.profile.owned[previous_id].vehicle
		var leader := player.duplicate(true)
		leader.player = false
		leader.name = "Kenji Sato"
		leader.place = 1
		var runner_up := leader.duplicate(true)
		runner_up.name = "Elena Rossi"
		runner_up.place = 2
		salary.rows = [leader,runner_up,player]
		var payout := roundi(float(current.reward)*0.64)
		var finishes := 0
		while int(career.profile.credits) < int(offer.price) and finishes < 50:
			salary.run_id = "qa_class_%d_%d" % [tier,finishes]
			if not career.settle(salary,current,previous_id):
				break
			earnings += payout
			finishes += 1
		if not career.buy_vehicle(offer.vehicle,true):
			check(false,"Class %s stock offer must be affordable from prior-event finishes" % target["class"])
			break
		spending += int(offer.price)
		previous_id = str(career.profile.active)
		check("Earn" in career.event_entry_issue(target,previous_id),"owning a Class %s car does not bypass the license gate" % target["class"])
		check(career.grant_license(target.license,10.0,true) and career.eligible(target,previous_id), "Class %s opens after the required license" % target["class"])
		print("Career affordability: Class ",target["class"],", ",offer.vehicle,", price=",offer.price,", prior-event P3 finishes=",finishes)
	# Collection goals completed on the way (gold in both licenses) pay their one-time reward.
	var collected := 0
	for goal in RR_Career.COLLECTIONS:
		if goal in career.profile.achievements:collected += int(RR_Career.COLLECTIONS[goal])
	check(career.eligible(RR_Career.EVENTS[2],previous_id) and career.profile.credits == 5000+earnings-spending+collected,"unseeded career reaches S with a balanced credit ledger")
	check("gold_standard" in career.profile.achievements and collected == 5000,"gold in every license pays the Gold Standard reward once")
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func check_custom_courses(catalog: RR_Catalog) -> void:
	var nonce := Crypto.new().generate_random_bytes(8).hex_encode()
	var directory := "user://qa/custom_" + nonce
	var source := "user://qa/course_" + nonce + ".json"
	var library := RR_TrackLibrary.new(catalog, directory)
	var studio_export := OS.get_environment("RR_TRACK_STUDIO_EXPORT")
	if not studio_export.is_empty():
		var export_result := library.import_file(studio_export)
		check(export_result.has("id"), "real Track Studio export imports: " + str(export_result.get("error", "")))
		if export_result.has("id"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join(str(export_result.id)+".json")))
			library.refresh()
	check(library.validate(library.course("quarter_mile")).is_empty(), "measured drag course accepts the import contract")
	var course: Dictionary = library.course("redline_gp_reverse")
	check(library.validate(course).is_empty(), "Track Studio circuit geometry satisfies the runtime import contract")
	check(RR_SaveStore.write(source, course) == OK, "course test export written")
	check(library.import_file(source).has("error"), "import cannot replace a shipped course")
	course.id = "qa_riverside"
	course.name = "QA Riverside"
	course.paint_cells = [[36, 14, "dirt"]]
	check(RR_SaveStore.write(source, course) == OK, "custom course test export written")
	var imported := library.import_file(source)
	check(imported.get("id") == course.id, "validated course imports: " + str(imported.get("error", "")))
	var reloaded := RR_TrackLibrary.new(catalog, directory)
	reloaded.refresh()
	check(course.id in reloaded.ids(), "custom course persists and registers on startup")
	if course.id in reloaded.ids():
		var shell := (load("res://main.tscn") as PackedScene).instantiate()
		root.add_child(shell)
		shell.track_library = reloaded
		shell.refresh_courses(course.id)
		shell.launch({})
		check(is_instance_valid(shell.race) and shell.race.track.spec.id == course.id, "normal race picker starts the reloaded custom course")
		if is_instance_valid(shell.race):
			check(shell.race.track.surface_at(Vector2(36*16+8,14*16+8)) == "dirt", "custom course uses persisted surface paint")
		shell.free()
	var invalid := course.duplicate(true)
	invalid.gates[0].heading += 1.0
	check(not library.validate(invalid).is_empty(), "runtime import rejects a misdirected gate")
	invalid = course.duplicate(true)
	invalid.road_texture = "../../shaders/vehicle_finish"
	check(not library.validate(invalid).is_empty(), "runtime import rejects a non-atlas resource path")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join(course.id+".json")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(source + suffix))

func check_course_editor(catalog: RR_Catalog) -> void:
	var directory := "user://qa/editor_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var shell := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(shell)
	shell.track_library = RR_TrackLibrary.new(catalog, directory)
	shell.open_editor()
	var editor: RR_CourseEditor = shell.course_editor
	check(not editor.course.is_empty() and editor.author.id == "redline_gp_custom", "in-game editor builds a playable copy of a shipped course: " + editor.report.text)
	if not editor.course.is_empty():
		var first_revision: String = editor.course.revision
		var dirt_icon := editor.surface.get_item_icon(1) as AtlasTexture
		var barrier_icon := editor.prop_variant.get_item_icon(0) as AtlasTexture
		check(dirt_icon.atlas.resource_path.ends_with("/dirt_1.png") and dirt_icon.region == Rect2(144,32,16,16) and barrier_icon.atlas.resource_path.ends_with("/barrier_red.png"), "editor palette shows the shipped paint cell and barrier frame")
		editor.road_atlas.select(RR_TrackLibrary.ATLASES.find("race_track_3"))
		editor.ground_atlas.select(RR_TrackLibrary.ATLASES.find("sand"))
		editor.apply_settings()
		check(editor.course.road_texture == "race_track_3" and editor.course.ground_texture == "sand" and editor.preview.tiles.tile_set.get_source(0).texture.resource_path.ends_with("/race_track_3.png") and editor.preview.ground.tile_set.get_source(0).texture.resource_path.ends_with("/sand.png"), "atlas selections rebuild the runtime road and ground")
		editor.undo()
		check(editor.course.revision == first_revision,"undo restores the original tile palettes")
		editor.tool.select(RR_CourseEditor.ROAD_BRUSH)
		editor.cursor = Vector2i(56,10)
		var right := InputEventJoypadButton.new()
		right.button_index = JOY_BUTTON_DPAD_RIGHT
		right.pressed = true
		var accept := InputEventJoypadButton.new()
		accept.button_index = JOY_BUTTON_A
		accept.pressed = true
		check(editor.edit_controller(right) and editor.cursor == Vector2i(57,10),"controller moves the editor's tile cursor")
		check(editor.edit_controller(accept) and not editor.course.is_empty() and editor.preview.road.has(Vector2i(57,10)),"controller road brush extends the actual runtime atlas road")
		check(editor.undo_stack.back().cells.road_edits.size() == 1 and editor.undo_stack.back().values.is_empty(),"road brush history stores a cell diff")
		editor.undo()
		check(editor.course.revision == first_revision and not editor.preview.road.has(Vector2i(57,10)),"undo restores original road revision and atlas")
		editor.tool.select(RR_CourseEditor.ROAD_ERASER)
		editor.cursor = Vector2i(43,15)
		editor.edit_controller(accept)
		check(editor.course.is_empty(),"road eraser cannot produce a raceable course with a broken centerline")
		editor.undo()
		var previous := editor.author.duplicate(true)
		editor.tool.select(1)
		editor.surface.select(1)
		editor.previous_cell = Vector2i(41,15)
		editor.paint_to(Vector2i(45,15))
		editor.commit_edit(previous)
		check(editor.course.paint_cells.size() == 5 and editor.course.paint_cells[2] == [43,15,"dirt"], "a drag paints cells between sparse pointer samples")
		editor.undo()
		editor.paint_cell(Vector2i(45, 15))
		editor.commit_edit(previous)
		check(not editor.course.is_empty() and editor.course.revision != first_revision and editor.course.paint_cells.size() == 1, "surface edit generates a new shared-format course revision")
		editor.undo()
		check(editor.course.revision == first_revision, "editor undo restores the previous revision")
		editor.redo()
		var gates_before: int = editor.course.gates.size()
		previous = editor.author.duplicate(true)
		editor.edit_gate(Vector2(675,240),false)
		editor.sort_gates()
		editor.commit_edit(previous)
		check(not editor.course.is_empty() and editor.course.gates.size() == gates_before+1, "manual checkpoint inserts into ordered race gates")
		if not editor.course.is_empty():
			var slot := RR_Catalog.vec(editor.course.grid[0].p)
			previous = editor.author.duplicate(true)
			editor.edit_grid(slot + Vector2(1,1),false)
			editor.commit_edit(previous)
			check(not editor.course.is_empty() and RR_Catalog.vec(editor.course.grid[0].p) == slot+Vector2(1,1), "manual starting slot reaches the validated runtime definition")
			previous = editor.author.duplicate(true)
			editor.edit_grid(Vector2(900,240),false)
			editor.commit_edit(previous)
			check(editor.course.is_empty(), "manual grid cannot start ahead of the gate")
			editor.undo()
		previous = editor.author.duplicate(true)
		editor.tool.select(2)
		editor.paint_cell(Vector2i(56,12))
		editor.commit_edit(previous)
		editor.pick_prop(Vector2(904,200),false)
		previous = editor.author.duplicate(true)
		editor.move_selected_prop(Vector2(944,195))
		editor.commit_edit(previous)
		editor.prop_angle.value = 45.0
		editor.prop_variant.select(RR_TrackLibrary.BARRIERS.find("green"))
		editor.apply_prop_style()
		var barriers: Array = editor.course.get("props",[]).filter(func(prop: Dictionary)->bool:return prop.kind == "barrier")
		check(barriers.size() == 1 and barriers[0].variant == "green" and RR_Catalog.vec(barriers[0].p) == Vector2(944,195) and is_equal_approx(barriers[0].heading,PI/4.0),"editor moves, rotates and colors the real barrier")
		previous = editor.author.duplicate(true)
		editor.area_kind.select(1)
		editor.place_area(Vector2i(54,14),Vector2i(57,15))
		editor.area_kind.select(0)
		editor.pit_directional.button_pressed = true
		editor.prop_angle.value = 0
		editor.place_area(Vector2i(49,14),Vector2i(52,15))
		editor.commit_edit(previous)
		check(not editor.course.is_empty() and editor.course.hazards.size() == 1 and editor.course.pits.back().has("heading"),"editor course carries hazards and directional pits")
		editor.default_mood.select(2)
		editor.default_weather.select(2)
		editor.default_wet.value = 65
		editor.default_laps.value = 5
		editor.apply_settings()
		check(editor.course.get("defaults",{}).get("laps") == 5 and editor.course.defaults.weather_mode == "rain","editor persists course mood, rain, wetness and lap defaults")
		editor.undo()
		check(editor.default_weather.selected == 0,"undo restores the previous course weather")
		editor.redo()
		var image := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
		image.fill(Color.CYAN)
		var reference_path := directory + "_reference.png"
		check(image.save_png(reference_path) == OK and editor.load_reference(reference_path), "editor loads an image reference at runtime")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(reference_path))
		editor.test_course()
		check(is_instance_valid(shell.race) and shell.race.session_context == "test_drive" and not shell.race.record_replay, "editor launches an isolated test drive")
		check(shell.race.mood == "night" and shell.race.weather_mode == "rain" and is_equal_approx(shell.race.track.wetness,0.65),"test drive uses authored weather and time of day")
		var car: RR_Vehicle = shell.race.vehicles[0]
		var terrain_cues: Array[String] = []
		shell.race.audio_cue.connect(func(key: String):
			if key in ["hazard","offroad"]:
				terrain_cues.append(key))
		shell.race.state = "RUNNING"
		car.spawn(Vector2(900,240),0.0)
		shell.race._physics_process(RR_Benchmarks.DT)
		shell.race._physics_process(RR_Benchmarks.DT)
		check(car.model.telemetry.hazard and is_equal_approx(shell.race.track.grip_scale_at(Vector2(900,240)),0.55),"oil changes physical grip in the playable course")
		check(terrain_cues == ["hazard"],"entering the hazard cues once while both wheels remain on the patch")
		var grip_tile := Vector2i(floori(car.position.x/16.0),floori(car.position.y/16.0))
		var old_paint: Dictionary = shell.race.track.painted.duplicate()
		for x in range(-1,2):
			shell.race.track.painted[grip_tile+Vector2i(x,0)] = "dirt"
		car.model.telemetry.surface = "asphalt"
		car.model.velocity = Vector2(10,0)
		shell.race._physics_process(RR_Benchmarks.DT)
		shell.race._physics_process(RR_Benchmarks.DT)
		check(terrain_cues == ["hazard","offroad"],"crossing from asphalt to dirt emits one off-road cue")
		shell.race.track.painted = old_paint
		car.spawn(Vector2(812,240),PI)
		car.model.tires = 0.5
		shell.race.service_pit(car,3.1)
		check(is_equal_approx(car.model.tires,0.5),"directional pit rejects wrong-way entry")
		car.spawn(Vector2(812,240),0.0,false)
		shell.race.service_pit(car,3.1)
		check(is_equal_approx(car.model.tires,1.0),"directional pit services an aligned car")
		check(not shell.race.track.spec.has("reference"), "editor image stays outside the race definition")
		shell.open_editor()
		check(shell.course_editor == editor and editor.author.paint_cells.size() == 1 and is_instance_valid(editor.reference), "returning from test drive restores the draft and reference")
		editor.reverse_route()
		check(not editor.course.is_empty() and editor.course.id.ends_with("_reverse"), "editor reverse rebuilds the grid and gates: " + editor.report.text)
		check(not editor.course.is_empty() and is_equal_approx(absf(float(editor.course.pits.back().heading)),PI),"reversing a course reverses its directional pit entry")
		if not editor.course.is_empty():
			var exported_id: String = editor.author.id
			editor.export_course()
			var exported: Dictionary = shell.track_library.export_course(editor.course)
			var exported_path: String = exported.get("path","")
			check(not exported_path.is_empty() and editor.report.text.begins_with("Exported ") and not shell.track_library.ids().has(exported_id),"export writes the unsaved valid course without publishing it to the racing registry")
			if not exported_path.is_empty():
				var import_directory := directory.path_join("imported")
				var destination := RR_TrackLibrary.new(catalog,import_directory)
				var imported := destination.import_file(exported_path)
				var transferred: Variant = destination.course(exported_id)
				var portable: Variant = RR_TrackLibrary.read_course_file(exported_path)
				check(imported.get("id") == exported_id and transferred is Dictionary and transferred.revision == portable.revision and transferred.defaults.weather_mode == "rain" and not transferred.has("reference"),"export imports the same course revision and weather without editor reference art")
				var edited: Dictionary = editor.course.duplicate(true)
				edited.name += " Updated"
				var second: Dictionary = shell.track_library.export_course(edited)
				check(second.has("path") and second.path != exported_path and FileAccess.file_exists(exported_path),"exporting an edited revision preserves the earlier export")
				edited.defaults.weather_mode = "snow"
				check(shell.track_library.export_course(edited).has("error"),"invalid revisions cannot be exported as race-ready courses")
				for path in [exported_path,second.get("path",""),shell.track_library.export_directory(),import_directory.path_join(exported_id+".json"),import_directory]:
					if not str(path).is_empty():
						DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			editor.save_course()
			var fresh := RR_TrackLibrary.new(catalog,directory)
			fresh.refresh()
			check(editor.author.id in fresh.ids(), "editor saved course reopens from the runtime registry")
			shell.refresh_courses(editor.author.id)
			check(shell.quick_laps.value == 5 and is_equal_approx(shell.weather.value,0.65) and shell.mood_pick.selected == 2 and shell.weather_pick.selected == 2,"quick race picker applies saved custom course defaults")
			var bad_weather: Dictionary = editor.course.duplicate(true)
			bad_weather.defaults.weather_mode = "snow"
			check(not fresh.validate(bad_weather).is_empty(),"the course loader rejects unknown weather modes")
			var original_id: String = editor.author.id
			var original_revision: String = fresh.course(original_id).revision
			editor.save_as(original_id,"Rejected copy")
			check(editor.author.id == original_id and editor.author.name != "Rejected copy","Save As rejects an occupied ID without changing the draft")
			editor.request_save_as()
			var copy_dialog := editor.get_children().back() as ConfirmationDialog
			var copy_fields := copy_dialog.get_child(0)
			copy_fields.get_child(0).text = "QA copy"
			copy_fields.get_child(1).text = "qa_course_copy"
			copy_dialog.hide()
			copy_dialog.confirmed.emit()
			fresh.refresh()
			check(editor.author.id == "qa_course_copy" and editor.id_input.text == "qa_course_copy" and fresh.course("qa_course_copy").name == "QA copy" and fresh.course(original_id).revision == original_revision,"Save As opens an independent persisted copy and preserves the original")
			editor.title_input.text = "Older draft edits"
			editor.save_draft()
			var stale_path := editor.draft_path("qa_course_copy")
			var newer: Dictionary = fresh.course("qa_course_copy")
			var base: String = newer.revision
			newer.name = "Newer published course"
			check(fresh.save_course(newer,base).has("id") and editor.read_saved_draft("qa_course_copy").base_revision == base,"saved draft retains the published revision it was based on")
			editor.load_saved_draft("qa_course_copy")
			editor.save_course()
			check("already uses this ID" in editor.report.text and RR_TrackLibrary.read_course_file(directory.path_join("qa_course_copy.json")).name == "Newer published course","loading a stale draft cannot overwrite a later published course")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(stale_path))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join("qa_course_copy.json.bak")))
			for id in [original_id,"qa_course_copy"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join(id+".json")))
		editor.new_draft()
		editor.surface.select(1)
		check(editor.flood_surface(Vector2i(1,1),Vector2i(3,2)) and editor.author.paint_cells.size() == 6, "bounded fill paints only its selected rectangle")
		check(not editor.flood_surface(Vector2i.ZERO,Vector2i(99,71)) and editor.author.paint_cells.size() == 6, "oversized fill leaves the draft unchanged")
		editor.save_draft()
		var draft_file := editor.draft_path("new_course")
		var saved: Variant = RR_TrackLibrary.read_course_file(draft_file)
		check(saved is Dictionary and RR_CourseEditor.usable_draft(saved.author), "incomplete course saves as a reloadable draft")
		if saved is Dictionary:
			check(RR_SaveStore.write(draft_file,{"schema":9}) == OK and editor.saved_drafts().size() == 1,"draft browser finds a valid backup after the primary is invalid")
			editor.id_input.text = "different_draft"
			editor.request_draft()
			var browser := editor.get_child(-1) as ConfirmationDialog
			var draft_pick := browser.get_child(0) as OptionButton
			check(draft_pick.item_count == 1 and draft_pick.get_item_metadata(0) == "new_course","draft browser finds the saved name without the current draft ID")
			browser.confirmed.emit()
			var replace := editor.get_child(-1) as ConfirmationDialog
			check(replace != browser and editor.author.id == "different_draft","loading a different draft asks before discarding unsaved changes")
			replace.confirmed.emit()
			check(editor.course.is_empty() and editor.author.paint_cells.size() == 6 and "new_course" not in shell.track_library.ids(), "invalid draft restores editing data without entering the race picker")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(draft_file))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(draft_file+".bak"))
		var open_draft := {"id":"qa_open","name":"QA Open","size":[100,72],"closed":false,
			"points":[[320,400],[100,400]],"road_width":128.0,"grid_count":8,"manual_gates":[],"manual_grid":{},"modes":["rally"],
			"surface":"dirt","ground":"grass","paint_cells":[],"barriers":[],"tires":[]}
		editor.install_draft(open_draft)
		check(not editor.course.is_empty(),"open route has staging at its original start")
		var open_revision: String = editor.course.get("revision","")
		editor.reverse_route()
		check(editor.author.id == "qa_open" and editor.course.get("revision","") == open_revision and editor.undo_stack.is_empty() and editor.report.text.begins_with("Cannot reverse"),"reverse with an unsafe open-route grid preserves the playable draft and its history")
		open_draft.points[1] = [1000,400]
		editor.install_draft(open_draft)
		editor.reverse_route()
		check(not editor.course.is_empty() and editor.course.id == "qa_open_reverse" and RR_Catalog.vec(editor.course.gates.front().p).is_equal_approx(Vector2(1000,400)),"valid open reverse swaps the start and finish")
		if not editor.course.is_empty():
			editor.save_course()
			var reopened := RR_TrackLibrary.new(catalog,directory)
			reopened.refresh()
			check(reopened.course("qa_open_reverse") is Dictionary,"reversed open course reloads from the custom course library")
			editor.test_course()
			check(is_instance_valid(shell.race) and shell.race.session_context == "test_drive" and shell.race.track.spec.id == "qa_open_reverse","editor test drive launches the reversed open route")
			shell.return_from_practice()
			editor.undo()
			check(editor.author.id == "qa_open","undo restores the original open course after test drive")
			shell.launch({"track":"qa_open_reverse","mode":"rally","count":4})
			check(is_instance_valid(shell.race) and shell.race.mode == "rally" and shell.race.track.spec.id == "qa_open_reverse","saved open reverse launches as a rally from Quick Race")
			shell.open_editor()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join("qa_open_reverse.json")))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(draft_file.get_base_dir()))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
	shell.free()

func check_race_audio() -> void:
	check(RR_RaceAudio.sound_library().size() == 27,"all 27 imported Unity clips are available to preview")
	var wind := RR_RaceAudio.load_wav_loop(RR_RaceAudio.WIND_PATH)
	check(wind != null and wind.loop_mode == AudioStreamWAV.LOOP_FORWARD and wind.get_length() > 1.0,"the supplied wind bed is a playable loop")
	var engine := RR_AudioSynth.stream("engine")
	var bike := RR_AudioSynth.stream("bike")
	check(engine.loop_mode == AudioStreamWAV.LOOP_FORWARD and engine.loop_end*2 == engine.data.size() and engine.data != bike.data, "engine and bike have distinct seamless-length audio loops")
	for cue: String in RR_RaceAudio.CLIPS:
		var paths := RR_RaceAudio.clip_paths(cue)
		var streams := RR_RaceAudio.effect_streams(cue)
		check(streams.size() == paths.size(),"all %s variations import" % cue)
		for stream in streams:
			var clip := stream as AudioStreamWAV
			check(clip != null and clip.resource_path in paths and clip.get_length() > 0.0 and clip.loop_mode == AudioStreamWAV.LOOP_DISABLED,"supplied %s variant imports as a playable one-shot" % cue)
	check(RR_RaceAudio.clip_paths("go")[0].ends_with("DD_horn_sedan_01.wav") and RR_RaceAudio.clip_paths("countdown")[0].ends_with("DD_gear_shift_01.wav"),"staging and GO use extracted mechanical and horn cues")
	var sedan := RR_RaceAudio.load_sedan_loops()
	check(sedan.size() == 4 and sedan.all(func(clip: AudioStreamWAV) -> bool: return clip.loop_mode == AudioStreamWAV.LOOP_FORWARD and clip.loop_end > 48000),"all four extracted sedan clips play as full-length loops")
	var audio := RR_RaceAudio.new()
	root.add_child(audio)
	check(audio.soundtrack.size() == 30 and audio.playlists.menu.size() == 6 and audio.playlists.race.size() == 24,"the extracted soundtrack populates both playlists")
	audio.apply_mix({"master":0.7,"music":0,"sfx":2.0})
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")) and audio.mix.sfx == 1.0, "audio settings clamp volume and zero truly mutes")
	audio.set_playlist("race")
	for i in range(4):
		var previous := audio.current_track
		audio.next_track()
		check(audio.current_track != previous and audio.music.stream is AudioStreamMP3 and audio.music.stream.get_length() > 90.0, "race playlist plays complete extracted tracks and avoids immediate repeats")
	var previous := audio.music_history[audio.music_index-1]
	audio.previous_track()
	check(audio.current_track == previous, "previous music follows playback history")
	audio.toggle_music_pause()
	audio.select_track("Blackout Drive")
	check(audio.current_track == "Blackout Drive" and not audio.music_paused and audio.playlist == "race","manual track selection resumes playback and keeps the scene playlist")
	audio.previous_track()
	check(audio.current_track == previous,"previous returns to the track before a manual selection")
	audio.next_track()
	check(audio.current_track == "Blackout Drive","next revisits the manually selected track")
	audio.next_track()
	check(audio.current_track in audio.playlists.race and audio.current_track != "Blackout Drive","automatic playback returns to the active playlist after a manual selection")
	audio.apply_mix(RR_RaceAudio.DEFAULTS)
	audio.free()

func check_race_fx(catalog: RR_Catalog) -> void:
	var session := RR_RaceSession.new()
	root.add_child(session)
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/vehicle_lab.json")
	check(session.setup(catalog,spec,{"mode":"lab","mood":"night"}), "night laboratory setup")
	var fx := session.effects
	check(fx.smoke.get_size() == Vector2(192,320) and fx.nitro.get_size() == Vector2(448,512), "VFX load real smoke and nitro sheets at measured dimensions")
	check(session.lighting.visible and session.lighting.headlamps.size() == 1 and session.lighting.taillamps.size() == 1, "night enables a headlamp and brake-light pair")
	var car := session.vehicles[0]
	check(session.lighting.underlamps.size() == 1 and not session.lighting.underlamps[0].visible, "underglow stays off by default")
	car.model.heading = 0.6
	session.lighting.underglow = 2
	session.set_mood("night")
	var under := session.lighting.underlamps[0]
	check(under.visible and under.color == RR_RaceLighting.UNDERGLOW_COLORS[2] and is_equal_approx(under.rotation,0.6) and under.position.distance_to(session.lighting.to_local(car.global_position)) < 0.01, "night underglow follows the car center, heading and chosen color")
	check(under.range_z_min == -3 and under.range_z_max == -2 and not under.shadow_enabled and under.texture.get_size() == Vector2(48,32), "underglow lights only ground and road layers without shadows")
	session.lighting.underglow = 99
	session.set_mood("night")
	check(under.visible and under.color == RR_RaceLighting.UNDERGLOW_COLORS[-1], "out-of-range underglow clamps to a defined color")
	session.set_mood("day")
	check(not session.lighting.visible, "daytime hides underglow with the other night lights")
	session.lighting.underglow = 0
	session.set_mood("night")
	check(not under.visible and session.lighting.headlamps[0].visible, "turning underglow off keeps the headlights")
	car.model.heading = 0.0
	car.model.velocity = Vector2(12,0)
	car.model.telemetry = {"rear_slip":0.25,"boosting":true,"surface":"asphalt","brake":0.8}
	for tick in range(5):fx.update_effects(session.vehicles,RR_Benchmarks.DT)
	var types: Array = fx.particles.map(func(particle: Dictionary)->String: return particle.kind)
	check("smoke" in types and "nitro" in types, "skid and active boost emit real animated VFX")
	check_skid_trails(session,car,fx)
	fx.quality = 0
	fx.update_effects(session.vehicles,RR_Benchmarks.DT)
	session.set_mood("night")
	check(fx.particles.is_empty() and not session.lighting.visible, "effects-off clears particles and hides lights")
	session.free()

func check_skid_trails(session: RR_RaceSession, car: RR_Vehicle, fx: RR_RaceFX) -> void:
	fx.last.clear()
	fx.trails.clear()
	session.track.painted[Vector2i(5,5)] = "asphalt"
	session.track.painted[Vector2i(6,5)] = "dirt"
	fx.update_marks(car,Vector2(88,88),Vector2.RIGHT,true)
	fx.update_marks(car,Vector2(92,88),Vector2.RIGHT,true)
	var trail: RR_RaceFX.Trail = fx.trails[car.id]
	check(trail.size == 2 and trail.at(0).a.y != trail.at(1).a.y and trail.at(0).color == RR_RaceFX.TIRE_COLORS.asphalt,"a car lays two independent rear-wheel marks")
	fx.update_marks(car,Vector2(98,88),Vector2.RIGHT,true)
	check(trail.size == 2,"a surface change does not bridge the asphalt and dirt trails")
	fx.update_marks(car,Vector2(102,88),Vector2.RIGHT,true)
	check(trail.size == 4 and trail.at(3).color == RR_RaceFX.TIRE_COLORS.dirt,"the dirt trail resumes with its own tint")
	car.spawn(car.position,car.model.heading,false)
	fx.update_marks(car,Vector2(106,88),Vector2.RIGHT,true)
	check(trail.size == 4,"respawn breaks a trail even when the wheel moved only four pixels")
	for index in range(1000):
		trail.add(Vector2.ZERO,Vector2.ONE,Color.WHITE,float(index)*0.01,120)
	check(trail.size == 120 and is_equal_approx(float(trail.at(trail.size-1).time),9.99),"per-car trail reuses its bounded storage")
	trail.trim(120,24.0)
	check(trail.size == 0,"old marks expire after the fade interval")

func check_race_archive(catalog: RR_Catalog) -> void:
	var directory := "user://qa/archive_"+Crypto.new().generate_random_bytes(8).hex_encode()
	var shell := GAME_SCENE.instantiate()
	root.add_child(shell)
	shell.archive = RR_RaceArchive.new(catalog,directory)
	shell.launch({"track":"redline_gp","mode":"time_trial","laps":1,"weather_mode":"rain","wetness":0.25})
	var session: RR_RaceSession = shell.race
	session.set_physics_process(false)
	var car := session.vehicles[0]
	var row: Dictionary = session.progress[car.id]
	session.record_sample()
	cross_gate(session,car,row,0)
	for gate in range(1,session.track.spec.gates.size()):cross_gate(session,car,row,gate)
	cross_gate(session,car,row,0)
	session.completed.disconnect(shell.on_result)
	car.model.telemetry = {"boosting":true,"rear_slip":0.25,"surface":"dirt"}
	car.model.velocity = Vector2(6.0,0.0)
	session.finalize()
	var archive: RR_RaceArchive = shell.archive
	var saved_key := archive.record_key(session,car)
	check(archive.record(session,car) == OK and not archive.best(saved_key).is_empty(), "eligible result saves a matching local record")
	var best := archive.best(saved_key)
	check(best.get("vehicle") == car.definition.id and best.get("revision") == session.track.spec.revision and best.get("weather_mode") == "rain","new records retain their car, track revision and resolved weather")
	var record_file := archive.record_path(saved_key)
	var broken := best.duplicate(true)
	broken.metric = "score"
	check(RR_SaveStore.write(record_file,broken) == OK and archive.best(saved_key) == best,"record recovery uses the valid backup when the primary has the wrong metric")
	var legacy_file := archive.record_path("qa_legacy")
	check(RR_SaveStore.write(legacy_file,{"schema":1,"key":"qa_legacy","mode":"circuit","track":"redline_gp","metric":"time","value":71.25,"run_id":"qa_legacy"}) == OK,"legacy record fixture saves without new metadata")
	row.best = 1.0
	row.resets = 1
	archive.record(session,car)
	check(archive.best(saved_key).value == best.value,"reset lap cannot replace a personal record")
	var old_wetness := session.weather_target
	session.weather_target = 0.75
	check(archive.record_key(session,car) != saved_key,"weather changes the personal-record rules key")
	session.weather_target = old_wetness
	var replay_id := session.run_id
	shell.save_replay()
	var loaded := archive.load_replay(replay_id)
	check(not loaded.is_empty() and archive.replay_ids().has(replay_id),"saved replay passes schema and sample validation on reload")
	if not loaded.is_empty():
		check(loaded.weather_mode == "rain" and is_equal_approx(float(loaded.samples.front().wet),0.25),"saved replay keeps falling rain and starting road wetness")
		var replay_path := archive.replay_dir().path_join(replay_id+".json")
		var compact: Dictionary = RR_SaveStore.read(replay_path)
		check(compact.schema == 2 and not compact.has("samples"),"new replay files use compact frame storage")
		compact.frame_count += 1
		check(RR_Replay.unpack_samples(compact.frames,compact.frame_count,[car.id]).is_empty(),"replay decoder rejects a mismatched packed frame count")
		check(RR_SaveStore.write(replay_path,compact,Callable(),"") == OK and not archive.load_replay(replay_id).is_empty(),"replay loader recovers the previous file when the packed replay is damaged")
		check(RR_SaveStore.write(replay_path,loaded,Callable(),"") == OK and not archive.load_replay(replay_id).is_empty(),"older JSON sample maps still load")
		var malformed := loaded.duplicate(true)
		malformed.samples[1].poses[car.id].angle = INF
		check(not archive.valid_replay(malformed),"replay loader rejects invalid pose coordinates")
		malformed = loaded.duplicate(true)
		malformed.samples[1].poses[car.id].boosting = "true"
		check(not archive.valid_replay(malformed),"replay loader rejects invalid boost state")
		shell.open_saved_replay()
		check(shell.race.session_context == "replay" and shell.race.state == "RESULTS" and shell.replay_state != null,"saved replay opens a visual-only session")
		check(is_equal_approx(shell.race.rain_intensity(),0.8),"saved replay separates falling rain from road wetness")
		if shell.replay_state != null:
			shell.toggle_replay()
			check(shell.replay_play_button.text == "Pause replay","replay controls show the active playback state")
			shell.toggle_replay()
			shell.cycle_replay_speed()
			check(shell.replay_play_button.text == "Play replay" and shell.replay_speed_button.text == "Speed 2×","paused replay shows the selected speed")
			shell.replay_state.seek(shell.replay_state.duration())
			shell.update_replay_controls()
			check(shell.replay_clock.text == "%.2f / %.2f s" % [shell.replay_state.duration(),shell.replay_state.duration()],"playback position updates both the timeline and elapsed label")
			shell.apply_replay_frame()
			var copy: RR_Vehicle = shell.race.vehicles[0]
			var pose: Dictionary = loaded.samples.back().poses[copy.id]
			var effects: RR_RaceFX = shell.race.effects
			check(pose.boosting and pose.skidding and pose.surface == "dirt" and effects.particles.size() == 2 and effects.particles.front().row == 4,"saved replay restores boost and dirt skid effects")
			var particles := effects.particles.duplicate(true)
			shell.apply_replay_frame()
			check(effects.particles == particles,"paused replay renders the same effect frame without accumulating particles")
			shell.replay_state.seek(0.0)
			shell.apply_replay_frame()
			check(effects.particles.is_empty(),"seeking before boost and skid removes both effects")
			shell.replay_state.seek(shell.replay_state.duration())
			shell.apply_replay_frame()
			check(copy.position.is_equal_approx(RR_Catalog.vec(pose.p)) and copy.collision_layer == 0 and not copy.enabled,"replay seek uses recorded pose and keeps collisions disabled")
			var timer: float = shell.race.timer
			shell.race._physics_process(RR_Benchmarks.DT)
			check(shell.race.timer == timer and archive.best(saved_key).value == best.value,"replay cannot advance race timing or award another record")
			shell.exit_replay()
			check(shell.replay_state == null and shell.race.mode == "lab","exit saved replay returns to the lab")
	shell.return_home()
	shell.show_page("records")
	check(shell.race == null and shell.record_pick.item_count == 2,"record browser lists new and legacy records without an active race")
	shell.record_mode_pick.select(2)
	shell.record_mode_pick.item_selected.emit(2)
	check(shell.record_pick.item_count == 1 and "Rain" in shell.status.text and "25%" in shell.status.text,"filtering records by Time Trial shows saved weather details")
	shell.record_mode_pick.select(1)
	shell.record_mode_pick.item_selected.emit(1)
	check(shell.record_pick.item_count == 1 and "older record" in shell.status.text,"legacy records display available details")
	shell.free()
	for path in [record_file,record_file+".bak",legacy_file]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive.replay_dir().path_join(replay_id+".json")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive.replay_dir().path_join(replay_id+".json.bak")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive.replay_dir()))

func check_long_replay(catalog: RR_Catalog) -> void:
	var directory := "user://qa/replay_size_"+Crypto.new().generate_random_bytes(8).hex_encode()
	var archive := RR_RaceArchive.new(catalog,directory)
	var session := RR_RaceSession.new()
	session.run_id = "qa_long_replay"
	session.state = "RESULTS"
	var rows := []
	var poses := {}
	var vehicle: String = catalog.ids()[0]
	var livery: String = catalog.definition(vehicle).liveries.keys()[0]
	for index in range(16):
		var id := "driver_%02d" % index
		rows.push_front({"id":id,"vehicle":vehicle,"livery":livery,"place":16-index,"player":index == 0,
			"name":id,"status":"FINISHED","time":3599.25,"distance_m":112025.25,"score":0.0})
		poses[id] = {"p":[638.501+index,1231.75],"angle":-1.324,"visible":index != 15,"status":"FINISHED",
			"gear":5,"speed":184.76,"boost":0.52,"tires":0.83,"rpm":6211.25,"condition":0.97,
			"boosting":index == 0,"skidding":index == 1,"surface":"dirt"}
	session.result = {"run_id":session.run_id,"track":"redline_gp","revision":"qa_revision","mode":"circuit","rows":rows}
	for index in range(RR_Replay.MAX_SAMPLES):
		session.replay.append({"t":index/5.0,"wet":0.25,"poses":poses})
	var path := archive.replay_dir().path_join(session.run_id+".json")
	check(JSON.stringify(session.replay[1],"").length()*session.replay.size() > RR_SaveStore.MAX_BYTES,"a full 16-car replay exceeds the old JSON storage limit")
	check(archive.save_replay(session) == OK,"a maximum-length 16-car replay writes under the save limit")
	var byte_count := FileAccess.get_size(path)
	var loaded := archive.load_replay(session.run_id)
	check(byte_count > 0 and byte_count < RR_SaveStore.MAX_BYTES and loaded.get("samples",[]).size() == RR_Replay.MAX_SAMPLES,"the maximum-size replay reloads every frame")
	if not loaded.is_empty():
		var replay := RR_Replay.new(loaded.samples)
		replay.seek(replay.duration())
		var last := replay.poses()
		check(is_equal_approx(replay.time,3599.8) and last.size() == 16 and last.driver_00.boosting and last.driver_01.skidding and not last.driver_15.visible and last.driver_00.p.is_equal_approx(Vector2(638.501,1231.75)),"a long replay seeks to the final pose with all racers mapped to their own IDs")
		print("Maximum replay fixture: %d frames, %d racers, %d bytes" % [loaded.samples.size(),last.size(),byte_count])
	session.free()
	for entry in [path,archive.replay_dir(),directory]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(entry))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory.path_join("records")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))

func check_menu_navigation() -> void:
	var shell := GAME_SCENE.instantiate()
	root.add_child(shell)
	await process_frame
	var focus := root.gui_get_focus_owner()
	check(shell.page == "home" and shell.race == null and focus != null and focus.text == "Quick race", "main menu opens without a racing session and focuses Quick Race")
	focus.pressed.emit()
	check(shell.page == "quick" and shell.pages.quick.visible and not shell.pages.home.visible,"Quick Race opens a focused setup screen")
	await process_frame
	var start_rect: Rect2 = shell.quick_start.get_global_rect()
	check(shell.quick_start.is_visible_in_tree() and start_rect.end.y <= shell.get_viewport_rect().end.y,"Quick Race keeps Start race within the viewport")
	shell.menu_scroll.scroll_vertical = 120
	check(shell.quick_start.get_global_rect() == start_rect,"Start race stays fixed while setup scrolls")
	shell.quick_vehicle_search.text = "TopDown 093"
	shell.quick_vehicle_search.text_changed.emit(shell.quick_vehicle_search.text)
	check(shell.car_pick.item_count == 1 and shell.selected(shell.car_pick) == "TopDown_093" and shell.livery_pick.item_count == 1,"Quick Race search loads the matched car and its liveries")
	shell.second_vehicle_search.text = "Iconic_09"
	shell.second_vehicle_search.text_changed.emit(shell.second_vehicle_search.text)
	check(shell.second_car.item_count == 1 and shell.selected(shell.second_car) == "Iconic_09" and shell.selected(shell.car_pick) == "TopDown_093","player two search keeps player one's choice")
	shell.quick_vehicle_search.text = "Missing car"
	shell.quick_vehicle_search.text_changed.emit(shell.quick_vehicle_search.text)
	shell.launch({})
	check(shell.race == null and shell.car_pick.disabled and shell.livery_pick.item_count == 0,"an empty search prevents race launch without a vehicle")
	shell.quick_vehicle_search.text = ""
	shell.quick_vehicle_search.text_changed.emit("")
	check(shell.car_pick.item_count == shell.assets.featured_ids().size() and not shell.car_pick.disabled,"clearing the search restores the featured roster")
	shell.quick_pack.select(0)
	shell.quick_pack.item_selected.emit(0)
	check(shell.car_pick.item_count == shell.assets.ids().size(),"All vehicle packs shows the full roster")
	shell.quick_laps.value = 2
	shell.quick_racers.value = 4
	shell.weather_pick.select(2)
	shell.weather.value = 0.30
	shell.launch({})
	check(shell.race.weather_mode == "rain" and is_equal_approx(shell.race.track.wetness,0.30) and shell.race.weather_target == 1.0,"Rain starts at the selected wetness and targets a saturated road")
	shell.race.state = "RUNNING"
	shell.race._physics_process(RR_Benchmarks.DT)
	check(shell.race.track.wetness > 0.30 and is_equal_approx(shell.race.rain_intensity(),0.8),"rain starts immediately and wetness rises during the race")
	shell.weather_pick.select(1)
	shell.restart_race()
	check(shell.race.weather_mode == "rain" and is_equal_approx(shell.race.track.wetness,0.30),"rematch preserves resolved weather and starting wetness")
	shell.launch({"weather_mode":"clear","wetness":0.30})
	shell.race.state = "RUNNING"
	shell.race._physics_process(RR_Benchmarks.DT)
	check(shell.race.track.wetness < 0.30 and shell.race.rain_intensity() == 0.0,"clear weather dries a wet road without spawning rain")
	var outcomes := {}
	for seed_value in range(24):
		outcomes[RR_RaceSession.resolve_weather("random",seed_value)] = true
	shell.launch({"weather_mode":"random","seed":16})
	check(outcomes.size() == 2 and shell.race.weather_mode == RR_RaceSession.resolve_weather("random",16),"random weather resolves deterministically from the seed and can pick either condition")
	check(shell.race.target_laps == 2 and shell.race.vehicles.size() == 4,"race setup forwards local lap and grid selections")
	shell.toggle_pause()
	check(shell.race.paused and shell.page == "pause","pause exposes its own menu")
	check(not shell.quick_start.is_visible_in_tree(),"Quick Race footer is hidden on pause")
	shell.show_page("settings")
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	shell._unhandled_input(back)
	check(shell.page == "pause" and shell.race.paused,"back from settings preserves paused race")
	shell.return_home()
	check(shell.race == null and shell.pages.home.visible,"main menu tears down the race world")
	shell.free()

func check_sandbox_flows() -> void:
	var shell := GAME_SCENE.instantiate()
	root.add_child(shell)
	var career_before := JSON.stringify(shell.career.profile)
	shell.show_page("sandbox")
	check(shell.sandbox.profile.owned.size() == shell.assets.ids().size() and shell.sandbox_car.item_count == shell.assets.ids().size(), "sandbox includes every vehicle without career unlocks")
	shell.sandbox_pack.select(2)
	shell.sandbox_pack.item_selected.emit(2)
	check(shell.sandbox_car.item_count == 522 and shell.selected(shell.sandbox_car) == "TopDown_001","numbered pack can be browsed independently")
	shell.sandbox_vehicle_search.text = "Iconic_09"
	shell.sandbox_vehicle_search.text_changed.emit(shell.sandbox_vehicle_search.text)
	check(shell.sandbox_car.disabled and shell.sandbox_livery.item_count == 0,"sandbox combines search with its active pack")
	shell.sandbox_vehicle_search.text = ""
	shell.sandbox_vehicle_search.text_changed.emit("")
	shell.sandbox_pack.select(3)
	shell.sandbox_pack.item_selected.emit(3)
	check(shell.sandbox_car.item_count == 9 and shell.selected(shell.sandbox_car) == "Iconic_01","all nine iconic sprites are available in their own pack")
	shell.sandbox_pack.select(0)
	shell.sandbox_pack.item_selected.emit(0)
	var id := "Compact_Rally_Hatch"
	shell.sandbox_car.select(shell.assets.ids().find(id))
	shell.refresh_sandbox_liveries()
	var credits: int = shell.sandbox.profile.credits
	var base_grip: float = shell.sandbox.effective(id).mu
	check(shell.sandbox.buy_equip(id,"race_tires") and shell.sandbox.profile.credits == credits,"sandbox equips unlocked parts without purchases")
	check(shell.sandbox.tune(id,{"final_drive":1.12}),"sandbox tuning applies to an isolated vehicle")
	shell.start_sandbox()
	check(shell.race.session_context == "sandbox" and shell.race.vehicles[0].definition.id == id and shell.race.vehicles[0].model.stats.mu > base_grip,"sandbox race starts with the isolated build")
	shell.return_home()
	shell.show_page("sandbox")
	var custom_course := "copper_rally"
	shell.sandbox_track.select(shell.track_library.ids().find(custom_course))
	shell.refresh_sandbox_modes()
	shell.launch_practice("sandbox",id,"default",shell.sandbox.effective(id),1.0,custom_course)
	check(shell.race.track.spec.id == custom_course and not shell.race.record_replay,"free drive uses a selected course without recording")
	shell.return_from_practice()
	check(shell.page == "sandbox" and shell.race == null and shell.selected(shell.sandbox_car) == id,"ending free drive restores sandbox selection")
	if shell.career_available:
		shell.show_page("dealer")
		shell.used_toggle.button_pressed = true
		shell.dealer_search.text = "TopDown_093"
		shell.refresh_dealer()
		check(shell.dealer_pick.item_count == 1 and shell.dealer_pick.get_item_metadata(0).vehicle == "TopDown_093","dealer search finds the imported car by its displayed name or ID")
		var offer: Dictionary = shell.dealer_pick.get_item_metadata(0)
		shell.dealer_class.select(["All classes","D","C","B","A","S"].find(offer["class"]))
		shell.refresh_dealer()
		check(shell.dealer_pick.item_count == 1 and not shell.dealer_test_button.disabled,"dealer class filter uses the measured performance class")
		shell.dealer_class.select(1 if offer["class"] != "D" else 2)
		shell.refresh_dealer()
		check(shell.dealer_pick.item_count == 0 and shell.dealer_pick.disabled and shell.dealer_buy_button.disabled and shell.dealer_test_button.disabled,"empty filter results disable purchase and test drive")
		shell.dealer_class.select(0)
		shell.dealer_affordable.set_pressed_no_signal(true)
		shell.refresh_dealer()
		check(shell.dealer_pick.item_count == int(offer.price <= shell.career.profile.credits),"budget filter uses the used offer price and the current credit balance")
		shell.dealer_affordable.set_pressed_no_signal(false)
		shell.refresh_dealer()
		var selected_index: int = shell.dealer_pick.selected
		shell.test_dealer_vehicle()
		check(shell.race.session_context == "test_drive" and is_equal_approx(shell.race.vehicles[0].model.health,0.85),"used dealer test drive uses listed vehicle condition")
		shell.return_from_practice()
		check(shell.page == "dealer" and shell.dealer_pick.selected == selected_index,"ending a dealer test drive preserves the selected offer")
	check(JSON.stringify(shell.career.profile) == career_before,"sandbox and dealer practice leave career unchanged")
	shell.free()

func check_player_settings(catalog: RR_Catalog) -> void:
	var path := "user://qa/display_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	var requested := {"vsync":false,"hud_rpm":true,"hud_minimap":false,"damage":false,"effects":1,"camera":3,"abs":false,"tcs":"bad","launch_control":true,"steering_assist":true,"sprite_residual":true,"crt_scanlines":true,"atmosphere":true,"underglow":3,"hud_large_text":true,"hud_high_contrast":true}
	check(RR_PlayerSettings.write(requested,path) == OK,"display settings serialize to a local profile")
	var restored := RR_PlayerSettings.read(path)
	check(restored.effects == 1 and restored.camera == 3 and not restored.hud_minimap and restored.hud_rpm and not restored.vsync and restored.sprite_residual,"display and HUD preferences round-trip")
	check(restored.tcs and not restored.abs,"malformed assist fields fall back to the default")
	check(restored.crt_scanlines and not RR_PlayerSettings.values({"schema":1,"values":{}}).crt_scanlines,"CRT preference persists and defaults off for previous settings files")
	check(restored.atmosphere and not RR_PlayerSettings.values({"schema":1,"values":{}}).atmosphere,"cloud and fog preference persists and defaults off for previous settings files")
	var day_clouds := RR_AtmosphereOverlay.profile("day",0.0)
	var dry_night := RR_AtmosphereOverlay.profile("night",0.0)
	var wet_day := RR_AtmosphereOverlay.profile("day",0.8)
	check(day_clouds.kind == "clouds" and RR_AtmosphereOverlay.profile("sunset",0.1).kind == "clouds" and dry_night.kind == "fog" and wet_day.kind == "fog","dry day and sunset get cloud shadows while night and rain get fog")
	check(wet_day.strength > dry_night.strength and RR_AtmosphereOverlay.profile("night",1.0).strength <= 0.3 and day_clouds.strength <= 0.3,"rain thickens fog within a bounded, readable opacity")
	check(dry_night.tint.v < wet_day.tint.v,"night fog stays darker than daytime rain fog")
	check(restored.underglow == 3 and RR_PlayerSettings.values({"schema":1,"values":{}}).underglow == 0,"underglow color persists and defaults off for previous settings files")
	check(RR_PlayerSettings.values({"schema":1,"values":{"underglow":5}}).underglow == 0 and RR_PlayerSettings.values({"schema":1,"values":{"underglow":4}}).underglow == 4 and RR_PlayerSettings.values({"schema":1,"values":{"effects":3}}).effects == 2,"underglow rejects unknown colors without widening other ranges")
	check(restored.hud_large_text and restored.hud_high_contrast,"HUD size and contrast survive settings reload")
	check(RR_RaceHUD.overlay_scale(Vector2(1280,720),restored) == 1.25,"large HUD uses full scale in a wide viewport")
	restored.hud_minimap = true
	var narrow := Vector2(370,576)
	var scale := RR_RaceHUD.overlay_scale(narrow,restored)
	check(scale > 1.0 and scale < 1.25 and (narrow/scale).x >= 311.9,"large HUD scales down to retain space for the minimap in split-screen")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var race := RR_RaceSession.new()
	root.add_child(race)
	var input := TestInputRouter.new()
	race.router = input
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	check(race.setup(catalog,spec,{"mode":"circuit","players":2,"devices":[0,1],"count":2,"fast_start":true,
		"abs":restored.abs,"tcs":restored.tcs,"damage":restored.damage,"launch_control":restored.launch_control,"steering_assist":restored.steering_assist}),"race starts with restored driving options")
	check(not input.abs_enabled and input.tcs_enabled and not race.vehicles[0].damage_enabled and race.steering_assist,"race applies ABS, traction, damage and steering preferences")
	input.axes[Vector2i(0,JOY_AXIS_TRIGGER_RIGHT)] = 0.95
	input.axes[Vector2i(0,JOY_AXIS_TRIGGER_LEFT)] = 0.65
	input.axes[Vector2i(1,JOY_AXIS_TRIGGER_RIGHT)] = 0.95
	race._physics_process(RR_Benchmarks.DT)
	check(race.launch_armed[0] and not race.launch_armed[1],"launch control arms only the player holding throttle and brake at GO")
	input.axes[Vector2i(1,JOY_AXIS_TRIGGER_LEFT)] = 0.65
	race._physics_process(RR_Benchmarks.DT)
	check(not race.launch_armed[1],"pressing the brake after GO cannot arm launch control")
	var stats: Dictionary = catalog.definition("Classic_Bug").stats
	var stock := RR_VehicleModel.new(stats)
	var launch_model := RR_VehicleModel.new(stats)
	var intent := RR_VehicleModel.intent()
	intent.throttle = 0.78
	stock.step(intent,"asphalt","asphalt",0,RR_Benchmarks.DT)
	intent.launch = true
	launch_model.step(intent,"asphalt","asphalt",0,RR_Benchmarks.DT)
	check(launch_model.velocity.x > stock.velocity.x,"launch assist changes the real drivetrain force")
	race.free()

func check_race_service_and_contact(catalog: RR_Catalog) -> void:
	var session := RR_RaceSession.new()
	root.add_child(session)
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	check(session.setup(catalog,spec,{"mode":"circuit","count":2}),"race service test loads the real circuit and vehicle bodies")
	session.set_physics_process(false)
	var follower := session.vehicles[0]
	var leader := session.vehicles[1]
	follower.spawn(Vector2(700,240),0)
	leader.spawn(Vector2(755,240),0)
	session.track.add_barrier({"p":[700,180],"heading":PI/2.0})
	var barrier := session.track.prop_root.get_child(-1)
	var occluder := barrier.get_child(-1) as LightOccluder2D
	check(is_instance_valid(occluder) and occluder.occluder.polygon.size() == 4 and is_equal_approx(barrier.rotation,PI/2.0),"rotated barriers cast shadows from their physical outline")
	session.effects.quality = 2
	session.set_mood("night")
	check(session.lighting.headlamps[0].shadow_enabled and not session.lighting.taillamps[0].shadow_enabled,"high night effects only cast headlight shadows")
	session.effects.quality = 1
	session.set_mood("night")
	check(session.lighting.visible and not session.lighting.headlamps[0].shadow_enabled,"low effects keep headlights without casting shadows")
	session.effects.quality = 2
	session.set_mood("day")
	check(not session.lighting.visible,"daytime disables night lights")
	follower.model.velocity = Vector2(18,0)
	leader.model.velocity = Vector2(10,0)
	var driver := RR_AIDriver.new()
	driver.think = 10.0
	var traffic_intent := driver.sample(follower,session.track,session.vehicles,RR_Benchmarks.DT,1.0,1,false)
	check(traffic_intent.brake > 0.0 and traffic_intent.throttle == 0.0,"AI brakes for a slower car between reaction updates")
	leader.position.y += 35.0
	check(is_inf(driver.traffic_speed_limit(follower,session.vehicles,Vector2.RIGHT,18.0)),"adjacent-lane traffic does not impose the following speed cap")
	leader.position.y -= 35.0
	await physics_frame
	check(session.draft_for(follower) > 0.0,"a moving aligned rival produces a bounded draft")
	session.track.add_tire(Vector2(730,240))
	var tire_occluder := session.track.prop_root.get_child(-1).get_child(-1) as LightOccluder2D
	check(is_instance_valid(tire_occluder) and tire_occluder.occluder.polygon.size() == 8,"tire stacks on shipped tracks occlude night headlights")
	await physics_frame
	check(session.draft_for(follower) == 0.0,"a static obstacle blocks the draft ray")
	follower.spawn(Vector2(1030,240),0)
	leader.spawn(Vector2(1075,240),0)
	follower.model.velocity = Vector2(18,0)
	await physics_frame
	var intent := RR_VehicleModel.intent()
	for tick in range(36):
		follower.drive(intent,RR_Benchmarks.DT)
		if follower.impacts > 0:break
		await physics_frame
	check(follower.impacts == 1 and leader.impacts == 1 and leader.model.velocity.x > 0.0 and follower.model.velocity.x < 18.0,"real rear-end collision applies one symmetric impulse to the pair")
	check(follower.impact_cue == "impact" and leader.impact_cue == "impact","car-to-car contact uses the regular impact cue")
	session.track.add_barrier({"p":[1015,300],"heading":PI/2.0})
	follower.spawn(Vector2(960,300),0)
	follower.model.velocity = Vector2(27,0)
	var prior_impacts := follower.impacts
	await physics_frame
	for tick in range(60):
		follower.drive(intent,RR_Benchmarks.DT)
		if follower.impacts > prior_impacts:break
		await physics_frame
	check(follower.impacts > prior_impacts and follower.impact_cue == "barrier_impact","hard barrier contact uses the supplied roadblock impact")
	# The service boxes sit in the pit lane beside the start straight.
	var pit_box: Array = session.track.spec.pits[0].rect
	var pit_spot := Vector2(float(pit_box[0])+float(pit_box[2])*0.5,float(pit_box[1])+float(pit_box[3])*0.5)
	follower.spawn(pit_spot,0)
	follower.model.velocity = Vector2(4,0)
	follower.model.tires = 0.5
	follower.model.boost = 30.0
	follower.model.health = 0.55
	var pit_cues: Array[String] = []
	session.audio_cue.connect(func(key: String):
		if key == "pit":pit_cues.append(key))
	session.service_pit(follower,4.0)
	check(is_equal_approx(follower.model.tires,0.5),"pit service rejects a moving car above the limit")
	follower.model.velocity = Vector2.ZERO
	session.service_pit(follower,2.9)
	check(is_equal_approx(follower.model.boost,30.0),"pit service requires the full stop duration")
	session.service_pit(follower,0.2)
	check(is_equal_approx(follower.model.tires,1.0) and is_equal_approx(follower.model.boost,100.0) and is_equal_approx(follower.model.health,1.0) and pit_cues.size() == 1,"pit service replenishes tires, boost and damage once after the hold")
	follower.model.velocity = Vector2(4,0)
	follower.model.boost = 45.0
	follower.model.health = 0.6
	session.service_pit(follower,0.1)
	follower.model.velocity = Vector2.ZERO
	session.service_pit(follower,4.0)
	check(follower.model.boost == 45.0 and follower.model.health == 0.6 and pit_cues.size() == 1,"moving inside the pit cannot rearm service during the same visit")
	follower.position = Vector2(940,240)
	session.service_pit(follower,0.1)
	follower.position = pit_spot
	follower.damage_enabled = false
	session.service_pit(follower,3.0)
	check(follower.model.boost == 100.0 and follower.model.health == 0.6 and pit_cues.size() == 2,"leaving and returning rearms service without repair when damage is disabled")
	session.free()
