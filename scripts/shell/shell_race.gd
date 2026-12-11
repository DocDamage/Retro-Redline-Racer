extends "res://scripts/shell/shell_settings.gd"

## Shell layer 3: running a race or lab session: views and cameras, HUD, pause, results,
## replays, personal records and ghosts.

func restart_race() -> void:
	if last_race_config.is_empty() or last_race_config.get("context") == "replay":return
	if is_instance_valid(race) and race.state == "RESULTS" and race.session_context == "championship":
		enter_championship()
		return
	var config := last_race_config.duplicate(true)
	if config.get("context") == "career" and career.profile.owned.has(str(config.instance)):
		config.condition = career.profile.owned[config.instance].condition
		config.builds = [career.effective(str(config.instance))]
	launch(config)

func _exit_tree() -> void:
	if is_instance_valid(course_editor) and course_editor.get_parent() == null:
		course_editor.free()

func clear_world() -> void:
	sidebar.show()
	if controller_recovery != null:
		controller_recovery.hide()
	if is_instance_valid(audio):
		audio.attach(null)
	replay_state=null
	replay_poses.clear()
	ghost_data=null
	ghost_sprite=null
	ghost_livery.clear()
	if is_instance_valid(race):
		race.set_physics_process(false)
		race.get_parent().remove_child(race)
		race.queue_free()
	race=null
	for c in screen.get_children():
		screen.remove_child(c)
		if c != course_editor:
			c.queue_free()
	views.clear()
	cameras.clear()
	camera_impact_counts.clear()
	camera_shake.clear()
	view_huds.clear()
	rain_layers.clear()
	if photo.active:photo.leave()
	speed_layers.clear()
	grade_layers.clear()
	view_containers.clear()
	photo_finish_seen.clear()
	release_time_warp()
	crt_layers.clear()
	atmosphere_layers.clear()

func launch(extra: Dictionary, input_router: RR_InputRouter = null) -> void:
	var track_id:=str(extra.get("track",selected(track_pick)))
	var mode:=str(extra.get("mode",selected(mode_pick)))
	var snapshot: Variant = extra.get("draft")
	if mode=="lab" and snapshot == null:track_id="vehicle_lab"
	var data: Variant = snapshot if snapshot != null else track_library.course(track_id)
	if not data is Dictionary:
		status.text="Track data missing. Run tools/build_tracks.py."
		return
	if mode!="lab" and not RR_TrackLibrary.race_modes(data).has(mode):
		status.text="Selected course does not support this mode."
		return
	var devices := selected_devices(mode != "time_trial" and extra.get("context", "quick") in ["quick","sandbox"])
	if extra.has("devices"):
		devices.assign(extra.devices)
	var players := devices.size()
	var playback: bool = extra.get("context") == "replay"
	var chosen_vehicles: Array = extra.get("vehicle_ids",[selected(car_pick),selected(second_car)] if players == 2 else [selected(car_pick)])
	if not playback and chosen_vehicles.has(""):
		status.text = "Choose a matching vehicle before starting."
		return
	if not playback and players > data.grid.size():
		status.text = "This course has fewer starting slots than the selected local players."
		return
	if input_router == null:
		input_router = RR_InputRouter.new()
	if not playback and not input_router.assign(devices):
		status.text="Assign a different connected device to each player."
		return
	clear_world()
	build_views(players)
	race=RR_RaceSession.new()
	race.router = input_router
	views[0].add_child(race)
	var cfg: Dictionary={"mode":mode,"players":players,"devices":devices,"vehicle_ids":[selected(car_pick)],"liveries":[selected(livery_pick)],"wetness":weather.value,"mood":selected(mood_pick).to_lower(),"guide":driving_line.button_pressed,"max_time":{"drift":90,"pursuit":RR_RaceSession.PURSUIT_SECONDS}.get(mode,360),"context":"quick"}
	if players == 2:
		cfg.vehicle_ids.append(selected(second_car))
		cfg.liveries.append(selected(second_livery))
	for key in ["abs","tcs","damage","steering_assist","launch_control","catch_up"]:
		cfg[key] = display_controls[key].button_pressed
	var defaults: Dictionary = data.get("defaults",{})
	if extra.get("context") in ["sandbox","test_drive"] and not defaults.is_empty():
		cfg.wetness = float(defaults.wetness)
		cfg.mood = str(defaults.mood)
		cfg.weather_mode = defaults.get("weather_mode","fixed")
	if extra.get("context","quick") == "quick":
		cfg.laps = int(quick_laps.value)
		cfg.count = int(quick_racers.value)
	cfg.merge(extra,true)
	if not cfg.has("cosmetics") and not playback:
		cfg.cosmetics = cfg.vehicle_ids.map(func(id: Variant) -> Dictionary: return paint_shop.look_for(str(id)))
	if extra.get("context","quick") == "quick" and mode != "lab" and not extra.has("weather_mode"):
		cfg.weather_mode = RR_TrackLibrary.WEATHER_MODES[weather_pick.selected]
	if cfg.get("weather_mode") == "random" and not cfg.has("seed"):
		cfg.seed = randi()
	cfg.erase("draft")
	if not race.setup(assets,data,cfg):
		status.text="Race setup failed. Check asset import, track and configuration."
		clear_world()
		show_menu_backdrop()
		return
	race.router.manual=bool(extra.get("manual",manual_toggle.button_pressed))
	race.router.absolute_mode=bool(extra.get("absolute_mode",absolute_toggle.button_pressed))
	race.router.rumble_enabled=rumble_toggle.button_pressed
	race.router.load_bindings(control_settings())
	audio.attach(race)
	apply_effects_quality()
	if race.session_context == "test_drive":
		race.record_replay = false
	race.completed.connect(on_result)
	apply_debug(debug_toggle.button_pressed)
	for_car_residual(residual_toggle.button_pressed)
	for i in range(cameras.size()):
		cameras[i].position=race.camera_targets[i].position
		cameras[i].reset_smoothing()
		view_huds[i].bind_track(race.track,i)
	hud_refresh = 0.1
	paused=false
	ghost_data=null
	run_event=extra.get("event",{})
	run_instance=str(extra.get("instance",""))
	if not playback:
		last_race_config = extra.duplicate(true)
		last_race_config.merge({"mode":mode,"track":track_id,"vehicle_ids":cfg.vehicle_ids,"liveries":cfg.liveries,"wetness":cfg.wetness,"mood":cfg.mood,"laps":race.target_laps,"count":race.vehicles.size()},false)
		last_race_config.weather_mode = race.weather_mode
		last_race_config.seed = race.seed_value
		for key in ["abs","tcs","damage","steering_assist","launch_control","catch_up"]:last_race_config[key] = cfg.get(key,false)
		last_race_config.manual = race.router.manual
		last_race_config.absolute_mode = race.router.absolute_mode
		last_race_config.devices = race.router.devices.duplicate()
	refresh_tuning()
	replay_target.clear()
	for v in race.vehicles:replay_target.add_item(v.id)
	if playback:
		show_page("replays")
		status.text = "Saved replay · use Play, Seek, or Exit replay."
	elif mode == "lab":
		show_page("practice" if race.session_context == "test_drive" else "lab")
	else:
		if mode == "time_trial" and race.session_context == "quick":load_ghost(false)
		status.text = ""

func build_views(players: int) -> void:
	var world:=World2D.new()
	for i in range(players):
		var col:=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.size_flags_vertical=Control.SIZE_EXPAND_FILL
		screen.add_child(col)
		var container:=SubViewportContainer.new()
		container.stretch=true
		container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		container.size_flags_vertical=Control.SIZE_EXPAND_FILL
		col.add_child(container)
		var vp:=SubViewport.new()
		vp.size=Vector2i(640,480)
		vp.world_2d=world
		vp.use_hdr_2d = RenderingServer.get_current_rendering_method() == "forward_plus" and effects_pick.selected == 2
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		container.add_child(vp)
		var atmosphere := RR_AtmosphereOverlay.new()
		container.add_child(atmosphere)
		atmosphere_layers.append(atmosphere)
		# Low-res pixel mode renders the world at half resolution and scales it up crisply.
		if pixel_toggle.button_pressed:
			container.stretch_shrink = 2
			container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view_containers.append(container)
		var grade := ColorRect.new()
		grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var grade_material := ShaderMaterial.new()
		grade_material.shader = preload("res://shaders/color_grade.gdshader")
		grade.material = grade_material
		grade.visible = false
		container.add_child(grade)
		grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grade_layers.append(grade)
		var rain := RR_RainOverlay.new()
		container.add_child(rain)
		rain_layers.append(rain)
		var speed_fx := RR_SpeedOverlay.new()
		container.add_child(speed_fx)
		speed_layers.append(speed_fx)
		var crt := ColorRect.new()
		crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var crt_material := ShaderMaterial.new()
		crt_material.shader = preload("res://shaders/crt_scanlines.gdshader")
		crt.material = crt_material
		container.add_child(crt)
		crt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		crt_layers.append(crt)
		var hud := RR_RaceHUD.new()
		hud.viewport = vp
		container.add_child(hud)
		view_huds.append(hud)
		views.append(vp)
		var camera:=Camera2D.new()
		camera.zoom=Vector2.ONE*(RACE_ZOOM if players==1 else SPLIT_ZOOM)/float(container.stretch_shrink)
		camera.position_smoothing_enabled=quality.button_pressed
		camera.position_smoothing_speed=8.0
		vp.add_child(camera)
		camera.make_current()
		cameras.append(camera)
		camera_impact_counts.append(0)
		camera_shake.append(0.0)
	update_crt_layers()

func update_atmosphere_layers() -> void:
	if not is_instance_valid(race) or atmosphere_layers.is_empty() or not atmosphere_layers[0].visible:
		return
	var settings := RR_AtmosphereOverlay.profile(race.mood,race.rain_intensity())
	var seconds: float = replay_state.time if replay_state != null else race.timer
	for index in range(mini(atmosphere_layers.size(),views.size())):
		atmosphere_layers[index].update_view(views[index].canvas_transform,Vector2(views[index].size),seconds,settings)

func update_crt_layers() -> void:
	var enabled := crt_toggle.button_pressed and effects_pick.selected > 0
	for layer in crt_layers:
		layer.visible = enabled
	for layer in atmosphere_layers:
		layer.visible = atmosphere_toggle.button_pressed and effects_pick.selected > 0
		layer.quality = effects_pick.selected
	var grade := active_grade()
	for layer in grade_layers:
		layer.visible = grade > 0
		if grade > 0:(layer.material as ShaderMaterial).set_shader_parameter("grade",grade)

## The shader grade in use: 0 none, or 1..4 as in color_grade.gdshader. Auto follows the
## time of day and weather.
func active_grade() -> int:
	if grade_pick == null or effects_pick.selected == 0:return 0
	var choice := grade_pick.selected
	if choice == 0:return 0
	if choice >= 2:return choice-1
	if not is_instance_valid(race):return 1
	if race.rain_intensity() >= 0.3:return 4
	return {"day":1,"sunset":2,"night":3}.get(race.mood,1)

func apply_effects_quality() -> void:
	update_crt_layers()
	if not is_instance_valid(race):
		return
	race.effects.quality = effects_pick.selected
	race.effects.queue_redraw()
	# Low effects keep the plain tiles; medium tones the surface detail down.
	race.track.terrain_detail = [0.0,0.6,1.0][clampi(effects_pick.selected,0,2)]
	race.track.update_weather(race.timer)
	race.lighting.underglow = underglow_pick.selected
	race.set_mood(race.mood)
	for viewport in views:
		viewport.use_hdr_2d = RenderingServer.get_current_rendering_method() == "forward_plus" and effects_pick.selected == 2
	for rain in rain_layers:
		rain.quality = effects_pick.selected
		rain.queue_redraw()

func apply_debug(v: bool) -> void:
	if not is_instance_valid(race):return
	race.debug=v
	race.track.set_debug(v)
	race.queue_redraw()
	for car in race.vehicles:
		car.debug=v
		car.queue_redraw()

func for_car_residual(v: bool) -> void:
	for car in race.vehicles:
		car.residual=v
		car.refresh_art()

func refresh_tuning() -> void:
	for c in stats_rows.get_children():
		stats_rows.remove_child(c)
		c.queue_free()
	live_sliders.clear()
	var car:=race.vehicles[0]
	var specs: Dictionary={"mass":[100,3500,10],"accel":[2,18,.1],"brake":[3,20,.1],"mu":[.5,1.8,.01],"front_weight":[.35,.75,.01],"front_drive":[0,1,.05],"steer_deg":[18,50,1],"brake_bias":[.35,.75,.01],"final_drive":[.85,1.15,.01]}
	for k in specs:
		var lim: Array=specs[k]
		var value:=float(car.model.stats.get(k,.62 if k=="brake_bias" else 1.0))
		var s:=slider(stats_rows,str(k),lim[0],lim[1],lim[2],value)
		live_sliders[k]=s
		s.editable=race.mode=="lab"
		s.value_changed.connect(func(v:float):
			if is_instance_valid(race) and race.mode=="lab":
				race.vehicles[0].model.stats[k]=v)

func move_station() -> void:
	if not is_instance_valid(race) or not race.track.spec.has("stations"):return
	var station: Dictionary=race.track.spec.stations[station_pick.selected]
	race.vehicles[0].spawn(RR_Catalog.vec(station.p),float(station.heading))
	cameras[0].reset_smoothing()

func toggle_pause() -> void:
	if is_instance_valid(race):
		if race.state == "RESULTS":return
		if not race.router.all_connected() and not controller_recovery.visible:
			refresh_controller_recovery()
			return
		if controller_recovery.visible:
			var replacements: Array[int] = []
			for slot in range(race.player_count):
				replacements.append(recovery_devices[slot].get_selected_id()-2)
			if not race.router.assign(replacements):
				status.text = "Select a connected device for each player before resuming."
				return
			last_race_config.devices = race.router.devices.duplicate()
			controller_recovery.hide()
			status.text = ""
		race.paused=not race.paused
		paused=race.paused
		if paused:
			sidebar.show()
			show_page("pause")
		elif race.mode == "lab":show_page("practice" if race.session_context == "test_drive" else "lab")

func benchmark() -> void:
	var s: Dictionary = race.vehicles[0].model.stats if is_instance_valid(race) and race.mode == "lab" else assets.definition(selected(car_pick)).get("stats",{})
	if s.is_empty():return
	var m:=RR_Benchmarks.measure(s,"asphalt",weather.value)
	var rating := RR_Benchmarks.build_rating(s)
	status.text="0–60 %s s · 0–100 %s s\nPeak %.1f km/h · Stop %.1f m\nDry performance rating %d · Class %s"%[str(m.zero_to_60_s),str(m.zero_to_100_s),m.peak_kmh,m.brake_distance_m,rating,RR_Benchmarks.class_name_for(rating)]

func save_tune() -> void:
	if not is_instance_valid(race) or race.mode!="lab":return
	var car:=race.vehicles[0]
	var values: Dictionary={}
	for k in live_sliders:values[k]=car.model.stats[k] if car.model.stats.has(k) else live_sliders[k].value
	var e:=RR_SaveStore.write("user://lab_tunes/"+car.definition.id+".json",{"schema":1,"values":values})
	status.text="Tune saved" if e==OK else error_string(e)

func load_tune() -> void:
	if not is_instance_valid(race) or race.mode!="lab":return
	var data: Variant=RR_SaveStore.recover("user://lab_tunes/"+race.vehicles[0].definition.id+".json")
	if not data is Dictionary or int(data.get("schema",0))!=1:return
	for k in live_sliders:
		if data.values.has(k):live_sliders[k].value=clampf(float(data.values[k]),live_sliders[k].min_value,live_sliders[k].max_value)

func on_result(result: Dictionary) -> void:
	sidebar.show()
	rematch_button.text = "Next round" if result.context == "championship" else "Rematch"
	rematch_button.disabled = false
	show_page("results")
	var lines: Array[String]=[]
	for row: Dictionary in result.rows:
		var detail := str(row.status)
		if result.mode == "pursuit" and row.player:
			detail = "Escaped" if row.status == "FINISHED" else ("Busted at %.1f s" % float(row.time) if row.get("busted",false) else detail)
		elif result.mode == "pursuit":
			detail = "Made the arrest" if row.status == "FINISHED" else "Lost the suspect"
		elif row.status == "FINISHED":
			if result.mode == "drift":
				detail = "%.0f pts" % float(row.score)
			elif result.mode == "time_trial" and row.best != null:
				detail = "%.3f s best lap" % float(row.best)
			else:
				detail = "%.3f s" % float(row.time)
		lines.append("%d. %s — %s" % [row.place, row.name, detail])
	status.text="Results\n"+"\n".join(lines)
	var previous_achievements: Array = career.profile.achievements
	for car in race.camera_targets:
		var record_error := archive.record(race,car)
		if record_error != OK:status.text += "\nRecord save failed: " + error_string(record_error)
	if career_available and not run_event.is_empty() and not run_instance.is_empty():
		if not career.settle(result,run_event,run_instance):
			status.text+="\nCareer transaction rejected: "+career.last_error
		elif run_event.has("min_score"):
			for row: Dictionary in result.rows:
				if row.player and float(row.score) < float(run_event.min_score):
					status.text += "\nScore %d points to qualify for a payout." % run_event.min_score
		refresh_garage()
	if career_available and result.context=="license":
		var license_id := str(race.run_config.get("license",""))
		var granted:=career.settle_license(result,license_id)
		if granted:
			status.text += "\nBest medal: " + ["Bronze","Silver","Gold"][int(career.profile.licenses[license_id])-1]
		else:status.text += "\nLicense target not met. Finish the test cleanly within the bronze time."
	if career_available and result.context=="championship":
		if not career.championship_round(result):
			status.text += "\nChampionship round could not be saved."
		else:
			var cup: Dictionary = career.profile.championship
			var finished: bool = int(cup.round) == cup.rounds.size()
			rematch_button.disabled = finished
			status.text += "\n\n" + championship_table("Final standings" if finished else "Championship standings")
		refresh_garage()
	for id in RR_Career.ACHIEVEMENTS:
		if id not in previous_achievements and id in career.profile.achievements:
			status.text += "\nAchievement earned · " + RR_Career.ACHIEVEMENTS[id][0]
	var daily := str(race.run_config.get("daily",""))
	if not daily.is_empty() and result.context == "quick":
		for row: Dictionary in result.rows:
			if not row.player:continue
			var rank := RR_DailyChallenge.submit(daily,result.mode,row)
			status.text += ("\nDaily challenge · #%d on today's board" % rank) if rank > 0 else "\nDaily challenge · finish to post a result"
			break
		refresh_daily_label()
	if race.mode == "time_trial" and result.context == "quick" and race.records_eligible:
		var error := save_personal_ghost()
		if error != OK:
			status.text += "\nGhost save failed: " + error_string(error)

func toggle_replay() -> void:
	if not is_instance_valid(race) or race.state!="RESULTS":return
	if replay_state==null:
		if not RR_Replay.valid_samples(race.replay,race.progress.keys()):return
		start_replay(race.replay)
		for car in race.vehicles:
			car.enabled=false
			car.collision_layer=0
			car.collision_mask=0
	if not replay_state.playing and replay_state.time >= replay_state.duration():replay_state.seek(0)
	replay_state.playing=not replay_state.playing
	update_replay_controls()

func start_replay(samples: Array) -> void:
	replay_state = RR_Replay.new(samples)
	replay_slider.max_value = replay_state.duration()
	replay_slider.set_value_no_signal(0.0)
	replay_target.clear()
	for car in race.vehicles:
		replay_target.add_item(str(race.progress[car.id].name))
	update_replay_controls()

func cycle_replay_speed() -> void:
	if replay_state != null:
		replay_state.rate = 1.0 if replay_state.rate == 0.5 else (2.0 if replay_state.rate == 1.0 else 0.5)
		update_replay_controls()

func update_replay_controls() -> void:
	replay_slider.set_value_no_signal(replay_state.time)
	replay_clock.text = "%.2f / %.2f s" % [replay_state.time,replay_state.duration()]
	replay_play_button.text = "Pause replay" if replay_state.playing else "Play replay"
	replay_speed_button.text = "Speed %s×" % str(replay_state.rate).trim_suffix(".0")

func save_replay() -> void:
	if not is_instance_valid(race) or race.state!="RESULTS":return
	var e:=archive.save_replay(race)
	status.text="Replay saved" if e==OK else error_string(e)
	if e == OK:refresh_replays(race.run_id)

func refresh_replays(selected_id: String = "") -> void:
	replay_pick.clear()
	var ids := archive.replay_ids()
	for id: String in ids:replay_pick.add_item(id)
	if not ids.is_empty():replay_pick.select(maxi(0,ids.find(selected_id)))

func open_saved_replay() -> void:
	var id := selected(replay_pick)
	var entry := archive.load_replay(id)
	if entry.is_empty():
		status.text = "Choose a readable saved replay."
		return
	var result: Dictionary = entry.result
	var course: Variant = entry.course if entry.has("course") else track_library.course(str(result.track))
	if not course is Dictionary or course.revision != result.revision or result.mode not in course.modes:
		status.text = "The exact course revision for this replay is unavailable."
		return
	var roster: Array = result.rows.duplicate(true)
	roster.sort_custom(func(a: Dictionary,b: Dictionary)->bool:return a.id < b.id)
	launch({"context":"replay","mode":result.mode,"track":result.track,"draft":course,"players":0,"visual_roster":roster,"mood":entry.get("mood","day"),
		"weather_mode":entry.get("weather_mode","fixed"),"wetness":entry.samples.front().get("wet",0.0)})
	if is_instance_valid(race) and race.session_context == "replay":
		race.result = result
		start_replay(entry.samples)

func exit_replay() -> void:
	if replay_state == null:
		return
	if race.session_context == "replay":
		launch({"mode":"lab"})
		return
	replay_state.seek(replay_state.duration())
	apply_replay_frame()
	race.effects.clear_replay_effects()
	replay_state = null
	replay_poses.clear()
	show_page("results")
	status.text = "Race results"
	for row: Dictionary in race.result.rows:
		status.text += "\n%d. %s · %s" % [row.place,row.name,row.status]

func show_record() -> void:
	if not is_instance_valid(race) or race.mode == "lab" or race.session_context == "replay":
		status.text = "Start a race to see the personal record for that course, car and rules."
		return
	var lines: PackedStringArray = []
	for car in race.camera_targets:
		var entry := archive.best(archive.record_key(race,car))
		var value := "No matching record" if entry.is_empty() else record_value_text(entry)
		lines.append("%s · %s" % [race.progress[car.id].name,value])
	status.text = "\n".join(lines)

func record_value_text(entry: Dictionary) -> String:
	return "%.0f pts" % entry.value if entry.metric == "score" else "%.3f s" % entry.value

func refresh_personal_records() -> void:
	var entries := archive.personal_records()
	entries.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		return a.track < b.track if a.track != b.track else (a.mode < b.mode if a.mode != b.mode else a.key < b.key))
	record_pick.clear()
	for entry in entries:
		if record_mode_pick.selected > 0 and entry.mode != selected(record_mode_pick):
			continue
		var title: String = entry.get("course_name",track_library.display_name(entry.track))
		record_pick.add_item("%s · %s" % [title,record_value_text(entry)])
		record_pick.set_item_metadata(record_pick.item_count-1,entry)
	record_pick.disabled = record_pick.item_count == 0
	show_selected_record()

func show_selected_record() -> void:
	if record_pick.selected < 0:
		status.text = "No saved records for this selection."
		return
	var entry: Dictionary = record_pick.get_item_metadata(record_pick.selected)
	var label := "%s · %s" % [str(entry.mode).replace("_"," ").capitalize(),record_value_text(entry)]
	if not entry.has("revision"):
		status.text = label+"\nVehicle and weather details are unavailable for this older record."
		return
	var weather_name: String = str(entry.weather_mode).capitalize()
	if entry.weather_mode == "fixed":weather_name = "Fixed wetness"
	status.text = "%s\n%s · %d laps · %d entries\n%s · %.0f%% starting wetness\nCourse revision %s · Seed %d" % [
		label,str(entry.vehicle).replace("_"," "),entry.laps,entry.grid,weather_name,entry.starting_wetness*100.0,entry.revision,int(entry.seed)]

func save_personal_ghost() -> Error:
	var player := race.vehicles[0]
	var row: Dictionary = race.progress[player.id]
	if row.status != "FINISHED" or int(row.resets) != 0:
		return OK
	var best: Dictionary={}
	for lap: Dictionary in race.lap_events:
		if lap.valid and lap.id==player.id and (best.is_empty() or lap.seconds<best.seconds):best=lap
	if not best.is_empty():
		var key:=ghost_key()
		var path := archive.ghost_path(key)
		var old: Variant = RR_SaveStore.recover(path, valid_personal_ghost)
		if not old is Dictionary or float(old.get("seconds",INF))>float(best.seconds):
			var g:=RR_Replay.extract_ghost(race.replay,best.id,best.start,best.finish)
			if g.size()>1:
				return RR_SaveStore.write(path,{"schema":2,"seconds":best.seconds,"samples":g,"vehicle":player.definition.id,"livery":row.livery},valid_personal_ghost)
	return OK

func ghost_key() -> String:
	var rules := [race.track.spec.revision, RR_RaceSession.PHYSICS_REV, race.mode, race.weather_target,
		race.vehicles[0].model.stats, race.router.manual, race.router.absolute_mode, race.router.abs_enabled, race.router.tcs_enabled,
		race.run_config.get("guide",false),race.steering_assist,race.launch_control,race.vehicles[0].damage_enabled]
	rules.append_array(race.weather_record_settings())
	if not race.track.spec.get("pits",[]).is_empty():
		rules.append(RR_RaceSession.PIT_RULE_REV)
	return JSON.stringify(rules,"",true,true).sha256_text()

func valid_personal_ghost(data: Variant) -> bool:
	if not data is Dictionary or (data.get("schema") != 1 and data.get("schema") != 2) or not RR_TrackLibrary.number(data.get("seconds"),0.001,3601.0):
		return false
	if not data.get("vehicle") is String or data.vehicle != race.vehicles[0].definition.id:
		return false
	if data.schema == 2 and (not data.get("livery") is String or not race.vehicles[0].definition.liveries.has(data.livery)):
		return false
	if not data.get("samples") is Array or data.samples.size() < 2 or not data.samples.front() is Dictionary or not data.samples.front().get("poses") is Dictionary:
		return false
	var ids: Array = data.samples.front().poses.keys()
	return ids.size() == 1 and RR_Replay.valid_samples(data.samples,ids) and is_zero_approx(float(data.samples.front().t)) and is_equal_approx(float(data.samples.back().t),float(data.seconds))

func load_ghost(report_missing: bool = true) -> void:
	if not is_instance_valid(race) or race.mode!="time_trial":return
	var data: Variant = RR_SaveStore.recover(archive.ghost_path(ghost_key()), valid_personal_ghost)
	if not data is Dictionary:
		if report_missing:status.text="No matching ghost for this build, track, rules and weather."
		return
	var player := race.vehicles[0]
	var recorded: Dictionary = player.definition.liveries[data.livery] if data.schema == 2 else player.livery
	var texture := assets.texture(recorded.path)
	if texture == null:
		return
	if is_instance_valid(ghost_sprite):ghost_sprite.queue_free()
	ghost_livery = recorded.duplicate()
	ghost_data=RR_Replay.new(data.samples)
	ghost_sprite=Sprite2D.new()
	ghost_sprite.hide()
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.filter_clip = true
	atlas.region = RR_Vehicle.frame_region(ghost_livery,0)
	ghost_sprite.texture = atlas
	ghost_sprite.modulate=Color(.5,1,1,.45)
	ghost_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	race.add_child(ghost_sprite)

func _process(dt: float) -> void:
	if not is_instance_valid(race):return
	for rain in rain_layers:
		rain.intensity = race.rain_intensity()
		rain.set_process(not race.paused)
	update_atmosphere_layers()
	var show_controls := race.mode == "lab" or race.paused or race.state == "RESULTS"
	if sidebar.visible != show_controls:
		sidebar.visible = show_controls
	if replay_state!=null:
		replay_state.advance(dt)
		update_replay_controls()
		apply_replay_frame()
	if ghost_data!=null and is_instance_valid(ghost_sprite):
		var p: Dictionary=race.progress[race.vehicles[0].id]
		var t:=race.timer-float(p.lap_start)
		ghost_sprite.visible=p.started and t<=ghost_data.duration()
		if ghost_sprite.visible:
			ghost_data.seek(t)
			var pose: Dictionary=ghost_data.poses().values()[0]
			ghost_sprite.visible=pose.visible
			ghost_sprite.position=pose.p
			var l := ghost_livery
			var i := RR_Vehicle.frame_index(l,float(pose.angle))
			(ghost_sprite.texture as AtlasTexture).region = RR_Vehicle.frame_region(l,i)
			ghost_sprite.rotation = RR_Vehicle.frame_residual(l,float(pose.angle),i) if residual_toggle.button_pressed else 0.0
	update_time_warp()
	if photo.active:
		photo.process(dt)
		return
	for i in range(cameras.size()):
		var car:=race.camera_targets[i]
		if replay_state!=null and replay_target.selected>=0:car=race.vehicles[replay_target.selected]
		update_camera(i,car,dt)
		if i < speed_layers.size():
			var layer := speed_layers[i]
			layer.quality = effects_pick.selected
			layer.enabled_motion = not reduced_motion.button_pressed and speed_fx_toggle.button_pressed
			var live := replay_state == null and not race.paused and race.state == "RUNNING"
			layer.feed(car.model.velocity.length()/55.0 if live else 0.0,live and bool(car.model.telemetry.get("boosting",false)),dt)
	check_photo_finish()
	hud_refresh += dt
	if hud_refresh >= 0.1:
		hud_refresh = 0.0
		update_race_huds()
		if not grade_layers.is_empty() and grade_pick.selected == 1:update_crt_layers()
	hud_ms.append(dt*1000.0)
	if hud_ms.size()>240:hud_ms.pop_front()
	info_timer+=dt
	if info_timer>.25:
		info_timer=0
		var t:=race.vehicles[0].model.telemetry
		if not t.is_empty():
			var frames:=hud_ms.duplicate()
			frames.sort()
			telemetry.text="%s | %.0f FPS | p95 %.1f ms\nSpeed %.1f km/h | RPM %.0f | gear %d\nFront/rear load %.0f / %.0f N\nSlip %.2f / %.2f rad | grip %.2f / %.2f\nTires %.0f%% | boost %.0f%% | health %.0f%%\nImpacts %d | distance %.0f m\nDraw calls %s | Memory %.1f MB"%[t.surface,Engine.get_frames_per_second(),frames[int((frames.size()-1)*.95)],t.speed_kmh,t.rpm,t.gear,t.front_load,t.rear_load,t.front_slip,t.rear_slip,t.front_mu,t.rear_mu,t.tires*100,t.boost,t.health*100,race.vehicles[0].impacts,race.vehicles[0].odometer_m,str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0]

func apply_replay_frame() -> void:
	replay_poses = replay_state.poses()
	race.track.wetness = replay_state.wetness()
	# Replays record wetness, not puddle depth: show the puddles that wetness settles to.
	race.track.puddle_level = RR_Puddles.target_level(race.track.wetness)
	race.track.update_weather(replay_state.time)
	for car in race.vehicles:
		if replay_poses.has(car.id):
			var p: Dictionary = replay_poses[car.id]
			car.position = p.p
			car.model.heading = p.angle
			car.rotation = p.angle
			car.visible = p.visible
			if p.has("condition"):car.model.health = float(p.condition)
			car.level = race.track.structures.level_for(race.track.to_local(car.position),car.model.heading)
			car.z_index = RR_TrackStructures.DECK_CAR_Z if car.level == 1 else 0
			car.refresh_art()
	race.effects.show_replay_frame(race.vehicles,replay_poses,replay_state.time)
	if race.mood == "night":
		race.lighting.set_targets(race.camera_targets,race.effects.quality,true)
		race.lighting.set_traffic(race.vehicles,race.camera_targets,race.effects.quality)

## Slows the whole game for a moment of real time: hit-pause and photo finishes. Off with
## reduced motion, in replays and in headless runs, so tests and records are unaffected.
func start_time_warp(scale: float, milliseconds: int) -> void:
	if reduced_motion.button_pressed or replay_state != null or DisplayServer.get_name() == "headless":return
	Engine.time_scale = minf(Engine.time_scale,scale) if time_warp_until > 0 else scale
	time_warp_until = maxi(time_warp_until,Time.get_ticks_msec()+milliseconds)

func update_time_warp() -> void:
	if time_warp_until > 0 and (Time.get_ticks_msec() >= time_warp_until or race.paused):
		release_time_warp()

func release_time_warp() -> void:
	time_warp_until = 0
	Engine.time_scale = 1.0

## A player crossing the line with a rival right alongside plays the finish in slow motion.
func check_photo_finish() -> void:
	if replay_state != null or race.state != "RUNNING" or race.mode not in ["circuit","rally","elimination"]:return
	for slot in range(race.player_count):
		var car := race.vehicles[slot]
		var row: Dictionary = race.progress[car.id]
		if row.status != "FINISHED" or photo_finish_seen.has(car.id):continue
		photo_finish_seen[car.id] = true
		if absf(race.timer-float(row.time)) > 0.2:continue
		for other in race.vehicles:
			if other != car and other.visible and other.position.distance_to(car.position) < 70.0:
				start_time_warp(0.3,1100)
				break

func update_camera(index: int, car: RR_Vehicle, dt: float) -> void:
	var camera := cameras[index]
	var low_motion := reduced_motion.button_pressed
	var zoom := RACE_ZOOM if cameras.size() == 1 else SPLIT_ZOOM
	var position := car.position
	var heading := 0.0
	if camera_mode.selected == 3:
		var rect := view_huds[index].route_bounds
		position = rect.get_center()
		var view_size := Vector2(views[index].size)*0.85
		zoom = minf(view_size.x/maxf(1.0,rect.size.x),view_size.y/maxf(1.0,rect.size.y))
	elif not low_motion:
		if replay_state == null:position += car.model.velocity*1.8
		if camera_mode.selected == 1:heading = car.model.heading+PI*0.5
		if camera_mode.selected == 2:zoom *= lerpf(1.0,0.72,clampf(car.model.velocity.length()/55.0,0,1))
		# A gentle pull-back at speed keeps the road ahead in view at the closer framing.
		else:zoom *= lerpf(1.0,0.86,clampf(car.model.velocity.length()/60.0,0,1))
	camera.ignore_rotation = low_motion or camera_mode.selected != 1
	if low_motion or replay_state != null or race.paused or camera_mode.selected == 3:
		camera_shake[index] = 0.0
	elif car.impacts > camera_impact_counts[index]:
		# Harder hits kick harder; a heavy one also freezes the action for a beat.
		var severity := clampf(car.last_hit/9.0,0.0,1.0)
		camera_shake[index] = lerpf(3.0,8.0,severity)
		if index < speed_layers.size():speed_layers[index].impact(severity)
		if car.last_hit >= 6.0:start_time_warp(0.06,70)
	else:
		camera_shake[index] = move_toward(camera_shake[index],0.0,15.0*dt)
	camera_impact_counts[index] = car.impacts
	camera.offset = Vector2.from_angle(race.timer*115.0)*camera_shake[index]
	camera.position = position
	camera.rotation = lerp_angle(camera.rotation,heading,clampf(dt*7.0,0,1))
	# Half-resolution views need half the zoom for the same framing.
	if camera_mode.selected != 3 and index < view_containers.size() and view_containers[index].stretch_shrink > 1:
		zoom /= float(view_containers[index].stretch_shrink)
	camera.zoom = camera.zoom.lerp(Vector2.ONE*zoom,clampf(dt*8.0,0,1))

func update_race_huds() -> void:
	var places := {}
	var ranks := race.ranking()
	for index in range(ranks.size()):places[ranks[index].id] = index+1
	for index in range(view_huds.size()):
		var car := race.camera_targets[index]
		if replay_state != null and replay_target.selected >= 0:car = race.vehicles[replay_target.selected]
		var row: Dictionary = race.progress[car.id]
		var stage := "Practice" if race.mode == "lab" else "Lap %d / %d" % [mini(race.target_laps,int(row.laps)+1),race.target_laps]
		var display_time := replay_state.time if replay_state != null else race.timer
		if not race.track.spec.closed and race.mode != "lab":
			stage = "Sector %d / %d" % [clampi(int(row.next_gate),1,race.track.spec.gates.size()-1),race.track.spec.gates.size()-1]
		if race.mode == "drift":stage = "%.0f pts · +%.0f ×%.1f" % [row.score,row.chain,RR_RaceSession.drift_multiplier(row)]
		if race.mode == "drag":
			stage = "Elapsed time" if row.started else "Staged"
		if race.mode == "pursuit":
			stage = "Escape in %d s" % maxi(0,ceili(race.max_time-race.timer)) if row.status == "ACTIVE" else "Survival time"
		if race.mode == "checkpoint":
			stage = "Time left %.1f" % float(row.get("time_left",0.0))
		if race.mode in ["drag","rally"] and replay_state == null:
			display_time = float(row.time) if row.status == "FINISHED" else (maxf(0.0,race.timer-float(row.lap_start)) if row.started else 0.0)
		if race.mode == "elimination":
			stage = "Knockout in %d s" % maxi(0,ceili(race.next_elimination-race.timer))
			if row.status != "ACTIVE" and replay_state == null:
				stage = "Survival time"
				display_time = float(row.time)
		var dots: Array[Dictionary] = []
		for racer_index in range(race.vehicles.size()):
			var racer := race.vehicles[racer_index]
			if racer.visible:dots.append({"position":racer.position,"slot":racer_index if racer_index < race.player_count else -1,"local":racer == car,
				"heading":racer.model.heading,"color":RR_RaceHUD.RACER_COLORS[racer_index % RR_RaceHUD.RACER_COLORS.size()]})
		var snapshot := {"name":row.name,"place":places[car.id],"count":ranks.size(),"mode":race.mode,"stage":stage,
			"clock":"%.2f s" % display_time,"speed":car.model.velocity.length()*3.6,
			"gear":"R" if car.model.gear < 0 else str(car.model.gear),"boost":car.model.boost/100.0,"tires":car.model.tires,"notice":race_notice(row),
			"rpm":car.model.rpm,"condition":car.model.health,"visibility":display_settings}
		if replay_state == null and race.mode in ["circuit","rally","time_trial"] and row.has("last_split"):
			snapshot.split = "S%d · %.2f s" % [row.last_split.index,row.last_split.seconds]
			# Gap to this sector's personal best, from the previous valid laps.
			var sector := int(row.last_split.index)-1
			if sector >= 0 and sector < row.best_sectors.size() and int(row.laps) > 0:
				snapshot.delta = float(row.last_split.seconds)-float(row.best_sectors[sector])
		if replay_state == null and race.timer < 0.9 and race.state == "RUNNING" and race.launch_armed.get(index,false):snapshot.notice = "Launch"
		# Rival events open with the rival's line on the grid.
		var opponents: Array = race.run_config.get("opponents",[])
		if replay_state == null and race.state == "COUNTDOWN" and opponents.size() == 1:
			snapshot.intro = RR_AIDriver.rival_intro(str(opponents[0]))
		if replay_state == null and race.weather_mode == "changing" and str(snapshot.notice).is_empty():
			if race.timer >= race.rain_starts-0.5 and race.timer < race.rain_starts+3.0:snapshot.notice = "Rain is falling"
			elif race.timer >= race.rain_ends and race.timer < race.rain_ends+3.0:snapshot.notice = "Rain stopping"
		if replay_poses.has(car.id):
			var pose: Dictionary = replay_poses[car.id]
			snapshot.speed = pose.speed
			snapshot.gear = "R" if int(pose.gear) < 0 else str(int(pose.gear))
			snapshot.boost = pose.boost
			snapshot.tires = pose.tires
			snapshot.rpm = pose.rpm
			snapshot.condition = pose.condition
		if driving_line.button_pressed and replay_state == null and race.state == "RUNNING" and not race.paused and row.status == "ACTIVE":
			incorporate_guidance(snapshot,car,row)
		view_huds[index].present(snapshot,dots)

func race_notice(row: Dictionary) -> String:
	if replay_state != null:return "Replay"
	if race.paused:return "Paused"
	if race.state == "COUNTDOWN":return str(maxi(1,ceili(race.countdown)))
	if race.state == "RUNNING" and race.mode != "lab" and race.timer < 0.75:return "GO"
	if row.status == "ACTIVE" and race.stop_box.has_area():
		if row.get("await_stop",false):return "Stop inside the box"
		if row.next_gate >= race.track.spec.gates.size()-2:return "Brake for the stop box"
	match row.status:
		"FINISHED":return "Escaped" if row.get("escaped",false) else "Finished"
		"ELIMINATED":return "Busted" if row.get("busted",false) else "Eliminated"
		"DNF":return "Time up" if row.get("time_up",false) else "Did not finish"
	if row.has("last_bonus") and race.timer-float(row.last_bonus.at) < 1.5:return "+%.1f s" % float(row.last_bonus.seconds)
	if race.mode == "pursuit" and float(row.get("bust",0.0)) > 0.05:return "Busted %d%%" % roundi(float(row.bust)*100.0)
	var reset_remaining := float(row.get("reset_until",0.0))-race.timer
	if reset_remaining > 0.0:return "Reset · %.1f s" % reset_remaining
	if row.get("wrong_way",false):return "Wrong way"
	if row.has("pit_notice"):return row.pit_notice
	return ""

func incorporate_guidance(snapshot: Dictionary, car: RR_Vehicle, row: Dictionary) -> void:
	var distance := float(row.segment_s)
	if distance < 0.0:
		distance = float(race.track.project(car.position).s)
	var points: Array[Vector2] = []
	for offset in range(24,168,8):
		points.append(race.track.sample(distance+offset).p)
	var first: Dictionary = race.track.sample(distance+18.0)
	var next: Dictionary = race.track.sample(distance+112.0)
	var turn := absf(angle_difference(float(first.heading),float(next.heading)))
	var grip := RR_VehicleModel.grip_for(race.track.surface_at(car.position,car.level),race.track.wetness,car.model.stats)*float(car.model.stats.mu)
	grip *= race.track.grip_scale_at(car.position,car.level)
	var target := sqrt(grip*RR_VehicleModel.G/maxf(turn/15.0,0.002))
	snapshot.assist = true
	snapshot.guidance = points
	snapshot.brake = car.model.velocity.length() > target
	if snapshot.brake and str(snapshot.notice).is_empty():
		snapshot.notice = "Brake · %d km/h" % roundi(target*3.6)
