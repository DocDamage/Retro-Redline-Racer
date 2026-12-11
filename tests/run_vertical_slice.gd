extends SceneTree
## Run with --headless --disable-render-loop --fixed-fps 60 for a complete representative race.

const GAME_SCENE := preload("res://main.tscn")

class DrivingProbe extends RR_InputRouter:
	var session: RR_RaceSession
	var drivers := [RR_AIDriver.new(0,2),RR_AIDriver.new(1,3)]

	func sample(slot: int) -> Dictionary:
		var driver: RR_AIDriver = drivers[slot]
		var car := session.vehicles[slot]
		var row: Dictionary = session.progress[car.id]
		var intent := driver.sample(car,session.track,session.vehicles,RR_Benchmarks.DT,session.difficulty,int(row.next_gate),not row.started)
		intent.reset = driver.reset_requested
		return intent

class SplitProbe extends DrivingProbe:
	func connected_pads() -> Array[int]:
		return [7]

class DragProbe extends RR_InputRouter:
	var race: RR_RaceSession
	var highest_gear := 1

	func sample(slot: int) -> Dictionary:
		var model := race.vehicles[slot].model
		highest_gear = maxi(highest_gear,model.gear)
		var intent := RR_VehicleModel.intent()
		intent.manual = true
		intent.throttle = 1.0
		intent.brake = 0.5 if race.timer == 0.0 else 0.0
		intent.shift = 1 if model.rpm > 6700.0 and model.shift_timer <= RR_Benchmarks.DT else 0
		intent.reset = false
		return intent

func _initialize() -> void:
	call_deferred("run")

func require(condition: bool, message: String) -> bool:
	if not condition:printerr(message)
	return condition

func run() -> void:
	var game := GAME_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	if not require(game.page == "home","Home menu failed to initialize"):
		quit(1)
		return
	var directory := "user://qa/vertical_slice"
	game.archive = RR_RaceArchive.new(game.assets,directory)
	if "--editor-rally" in OS.get_cmdline_user_args():
		var passed := await verify_editor_rally(game)
		quit(0 if passed else 1)
		return
	if "--split-race" in OS.get_cmdline_user_args():
		var passed := await verify_split_race(game)
		quit(0 if passed else 1)
		return
	if "--max-grid" in OS.get_cmdline_user_args():
		var passed := await verify_max_grid(game)
		quit(0 if passed else 1)
		return
	if "--rally" in OS.get_cmdline_user_args():
		var passed := await verify_rally(game)
		quit(0 if passed else 1)
		return
	if "--elimination" in OS.get_cmdline_user_args():
		var passed := await verify_elimination(game)
		quit(0 if passed else 1)
		return
	if "--drag" in OS.get_cmdline_user_args():
		var drag_passed := await verify_drag(game)
		quit(0 if drag_passed else 1)
		return
	if "--career" in OS.get_cmdline_user_args():
		var career_passed := await verify_career_events(game)
		quit(0 if career_passed else 1)
		return
	if "--championship" in OS.get_cmdline_user_args():
		var cup_passed := await verify_championship(game)
		quit(0 if cup_passed else 1)
		return
	if "--ghost" in OS.get_cmdline_user_args():
		var ghost_passed := await verify_ghost(game)
		quit(0 if ghost_passed else 1)
		return
	var career_before := JSON.stringify(game.career.profile)
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"circuit","laps":3,"count":8,"seed":2,"max_time":360})
	var race: RR_RaceSession = game.race
	if not require(is_instance_valid(race) and race.vehicles.size() == 8 and race.state == "COUNTDOWN","Quick Race did not start from the eight-car grid"):
		quit(1)
		return
	var probe := DrivingProbe.new()
	probe.session = race
	race.router = probe
	game.toggle_pause()
	var paused_countdown := race.countdown
	for frame in range(5):await physics_frame
	if not require(race.countdown == paused_countdown and race.timer == 0.0,"Pause allowed race time to advance"):
		quit(1)
		return
	game.toggle_pause()
	var report: Dictionary = await race.completed
	var player: Dictionary = race.progress[race.vehicles[0].id]
	var finishers: int = report.rows.filter(func(row: Dictionary)->bool:return row.status == "FINISHED").size()
	var passed := require(game.page == "results" and report.rows.size() == 8 and player.status == "FINISHED" and player.laps == 3 and finishers >= 6,"Eight-car Quick Race did not reach the expected three-lap classified result")
	passed = require(JSON.stringify(game.career.profile) == career_before,"Quick Race mutated career data") and passed
	game.save_replay()
	var saved_id := race.run_id
	var saved: Dictionary = game.archive.load_replay(saved_id)
	passed = require(not saved.is_empty(),"The completed race did not save a valid replay") and passed
	game.restart_race()
	passed = require(game.race.state == "COUNTDOWN" and game.race.run_id != saved_id and game.race.vehicles.size() == 8,"Rematch did not create a fresh eight-car race") and passed
	if not saved.is_empty():
		game.refresh_replays(saved_id)
		game.open_saved_replay()
		passed = require(game.replay_state != null and game.race.session_context == "replay","Saved race did not open in the replay viewer") and passed
		if game.replay_state != null:
			var playback := await verify_replay(game)
			passed = playback and passed
	print("Vertical slice: player place=",player.place,", finishers=",finishers,"/8, race time=",report.time,", replay samples=",saved.get("samples",[]).size())
	var result := RR_SaveStore.write("user://qa/vertical_slice_report.json",{"passed":passed,"result":report,"replay_samples":saved.get("samples",[]).size()})
	quit(0 if passed and result == OK else 1)

func verify_replay(game: Node) -> bool:
	var replay: RR_Replay = game.replay_state
	var race: RR_RaceSession = game.race
	var timer := race.timer
	var progress := JSON.stringify(race.progress)
	var profile := JSON.stringify(game.career.profile)
	game.replay_slider.value = replay.duration() * 0.5
	var passed := require(absf(replay.time - replay.duration() * 0.5) <= game.replay_slider.step,"Replay timeline did not seek to the middle")
	game.replay_slider.value = 0.0
	game.toggle_replay()
	var played_frames := 0
	var frame_limit := ceili(replay.duration() * 60.0) + 120
	while replay.playing and played_frames < frame_limit:
		await process_frame
		played_frames += 1
	passed = require(replay.duration() > 0.0 and not replay.playing and is_equal_approx(replay.time, replay.duration()),"Replay did not play from start to finish") and passed
	var final_poses := replay.poses()
	for car in race.vehicles:
		var pose: Dictionary = final_poses.get(car.id, {})
		passed = require(not pose.is_empty() and car.position.is_equal_approx(pose.p) and car.visible == pose.visible and car.collision_layer == 0 and car.collision_mask == 0,"Replay vehicle did not match its recorded pose or was collidable") and passed
	passed = require(race.timer == timer and JSON.stringify(race.progress) == progress and JSON.stringify(game.career.profile) == profile,"Replay advanced race scoring or changed the career profile") and passed
	game.exit_replay()
	passed = require(game.replay_state == null and game.race.mode == "lab","Exiting replay did not return to the lab") and passed
	return passed

func verify_ghost(game: Node) -> bool:
	var folder := "user://qa/ghost_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	var config := {"track":"redline_gp","mode":"time_trial","laps":1,"seed":2,"max_time":180,"vehicle_ids":["Hachiroku_Drifter"],"liveries":["blue"]}
	game.show_page("quick")
	game.launch(config)
	var race: RR_RaceSession = game.race
	var key: String = game.ghost_key()
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var report: Dictionary = await race.completed
	if not require(report.rows[0].status == "FINISHED" and race.lap_events.size() == 1 and race.lap_events[0].valid,"Time trial did not produce a valid completed lap"):
		return false
	var lap: Dictionary = race.lap_events[0]
	var entry: Variant = RR_SaveStore.recover(game.archive.ghost_path(key),game.valid_personal_ghost)
	if not require(entry is Dictionary and entry.schema == 2 and entry.livery == "blue" and is_equal_approx(float(entry.seconds),float(lap.seconds)),"The finished time trial did not save its livery and lap-length ghost (%d resets, %s)" % [report.rows[0].resets,game.status.text]):
		return false
	var legacy: Dictionary = entry.duplicate()
	legacy.schema = 1
	legacy.erase("livery")
	var passed := require(game.valid_personal_ghost(legacy),"Existing ghost files no longer load")
	var wrong_art: Dictionary = entry.duplicate()
	wrong_art.livery = "missing_livery"
	passed = require(not game.valid_personal_ghost(wrong_art),"Ghost accepted an unknown livery") and passed
	var path: String = game.archive.ghost_path(key)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var progress: Dictionary = race.progress[race.vehicles[0].id]
	progress.resets = 1
	passed = require(game.save_personal_ghost() == OK and not FileAccess.file_exists(path),"A reset run saved a ghost that is ineligible for the leaderboard") and passed
	progress.resets = 0
	passed = require(game.save_personal_ghost() == OK,"The clean time-trial ghost could not be restored") and passed
	var record_path: String = game.archive.record_path(game.archive.record_key(race,race.vehicles[0]))
	config.liveries = ["red"]
	game.launch(config)
	race = game.race
	if not require(is_instance_valid(game.ghost_sprite) and not game.ghost_sprite.visible,"Matching ghost did not load hidden before the start line"):
		return false
	var ghost_atlas := game.ghost_sprite.texture as AtlasTexture
	passed = require(ghost_atlas.atlas.resource_path == game.ghost_livery.path and ghost_atlas.atlas.resource_path != race.vehicles[0].livery.path,"The ghost changed paint with the current player car") and passed
	probe = DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	for frame in range(900):
		await process_frame
		if game.ghost_sprite.visible and game.ghost_data.time > 1.0:
			break
	var pose: Dictionary = game.ghost_data.poses().values()[0]
	passed = require(game.ghost_sprite.visible and game.ghost_data.time > 1.0 and game.ghost_sprite.position.is_equal_approx(pose.p) and race.vehicles.size() == 1,"Ghost did not follow saved poses as a visual-only racer") and passed
	config.wetness = 0.7
	game.launch(config)
	passed = require(game.ghost_data == null and not is_instance_valid(game.ghost_sprite),"Ghost leaked into a time trial with different weather") and passed
	for file in [path,record_path,folder.path_join("ghosts"),folder.path_join("records"),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Time-trial ghost: seconds=",entry.seconds,", samples=",entry.samples.size(),", passed=",passed)
	return passed

func install_probe(race: RR_RaceSession, probe: DrivingProbe) -> void:
	for setting in ["manual","absolute_mode","abs_enabled","tcs_enabled"]:
		probe.set(setting,race.router.get(setting))
	race.router = probe

func verify_drag(game: Node) -> bool:
	var folder := "user://qa/drag_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.show_page("quick")
	game.refresh_courses("quarter_mile")
	var passed := require(game.quick_racers.max_value == 2 and not game.quick_laps.get_parent().visible,"Drag setup did not show the two-lane grid")
	game.launch({"track":"quarter_mile","mode":"drag","count":8,"launch_control":true,"max_time":50})
	var race: RR_RaceSession = game.race
	if not require(race.vehicles.size() == 2 and race.target_laps == 1,"Drag started more than two cars or more than one pass"):
		return false
	var probe := DragProbe.new()
	probe.race = race
	probe.manual = true
	race.router = probe
	var car := race.vehicles[0]
	var staged_position := car.position
	var row: Dictionary = race.progress[car.id]
	for frame in range(10):
		await physics_frame
	game.update_race_huds()
	passed = require(car.position == staged_position and race.timer == 0.0 and game.view_huds[0].data.clock == "0.00 s","Drag moved or started its timer before GO") and passed
	var report: Dictionary = await race.completed
	game.update_race_huds()
	passed = require(row.status == "FINISHED" and race.launch_armed[0] and probe.highest_gear > 1,"The player did not launch, shift, and finish the pass") and passed
	passed = require(report.rows.size() == 2 and report.rows[1].status == "FINISHED" and row.time > 0 and row.time < report.time and game.view_huds[0].data.clock == ("%.2f s" % row.time),"Drag HUD and results did not use measured gate-to-gate elapsed time") and passed
	var key: String = game.archive.record_key(race,car)
	var record: Dictionary = game.archive.best(key)
	passed = require(not record.is_empty() and record.metric == "time" and record.run_id == race.run_id and is_equal_approx(float(record.value),float(row.time)),"Drag elapsed time did not persist as a personal record") and passed
	for path in [game.archive.record_path(key),folder.path_join("records"),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.refresh_courses("redline_gp")
	passed = require(game.quick_racers.value == 8 and game.quick_laps.get_parent().visible,"Returning from drag lost the circuit setup") and passed
	print("Drag: elapsed=",row.time,", session=",report.time,", gear=",probe.highest_gear,", passed=",passed)
	return passed

func verify_elimination(game: Node) -> bool:
	var folder := "user://qa/elimination_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.show_page("quick")
	game.launch({"track":"redline_gp","mode":"elimination","count":8,"seed":2})
	var race: RR_RaceSession = game.race
	var car := race.vehicles[0]
	var knocked_out: Dictionary = race.progress[car.id]
	while knocked_out.status == "ACTIVE" and race.state != "RESULTS":
		await physics_frame
	var passed := require(knocked_out.status == "ELIMINATED" and knocked_out.time == 25.0 and not car.visible and car.collision_layer == 0 and car.collision_mask == 0,"First knockout did not remove the idle player at 25 seconds")
	game.update_race_huds()
	passed = require(game.view_huds[0].data.clock == "25.00 s" and game.view_huds[0].data.notice == "Eliminated","Knocked-out HUD did not freeze the player's survival time") and passed
	var report: Dictionary = race.result
	if race.state != "RESULTS":
		report = await race.completed
	passed = require(report.rows.size() == 8 and report.rows[0].status == "FINISHED" and report.rows[0].time == 175.0,"The race ended before the final knockout") and passed
	for i in range(1,report.rows.size()):
		var row: Dictionary = report.rows[i]
		passed = require(row.status == "ELIMINATED" and row.time == (8-i)*25.0,"Knockout order or 25-second cadence was wrong") and passed
	var key: String = game.archive.record_key(race,car)
	var record: Dictionary = game.archive.best(key)
	passed = require(not record.is_empty() and record.metric == "survival" and record.value == 25.0,"An eliminated player's survival time did not persist") and passed
	for path in [game.archive.record_path(key),folder.path_join("records"),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Elimination: total=",report.time,", first knockout=",knocked_out.time,", classified=",report.rows.size(),", passed=",passed)
	return passed

func verify_rally(game: Node) -> bool:
	var folder := "user://qa/rally_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.show_page("quick")
	game.launch({"track":"ridge_stage","mode":"rally","count":1,"seed":2,"max_time":90})
	var race: RR_RaceSession = game.race
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var report: Dictionary = await race.completed
	var row: Dictionary = report.rows[0]
	var sector_count: int = race.track.spec.gates.size()-1
	var previous := 0.0
	var passed := require(row.status == "FINISHED" and row.laps == 0 and row.best_sectors.size() == sector_count and row.sectors.size() == sector_count,"Rally did not complete each ordered sector exactly once")
	for i in range(mini(row.best_sectors.size(),row.sectors.size())):
		var cumulative: float = row.sectors[i]
		passed = require(cumulative > previous and is_equal_approx(row.best_sectors[i],cumulative-previous),"Rally split did not match the change in stage time") and passed
		previous = cumulative
	game.update_race_huds()
	passed = require(is_equal_approx(row.time,previous) and game.view_huds[0].data.clock == ("%.2f s" % row.time) and game.view_huds[0].data.split.begins_with("S%d ·" % sector_count),"Rally HUD did not show the finish time and final split") and passed
	var key: String = game.archive.record_key(race,race.vehicles[0])
	var record: Dictionary = game.archive.best(key)
	passed = require(not record.is_empty() and record.run_id == race.run_id and is_equal_approx(record.value,row.time),"Rally did not store the stage record") and passed
	for path in [game.archive.record_path(key),folder.path_join("records"),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Rally: elapsed=",row.time,", individual sectors=",row.best_sectors,", passed=",passed)
	return passed

func verify_editor_rally(game: Node) -> bool:
	var folder := "user://qa/editor_rally_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.track_library = RR_TrackLibrary.new(game.assets,folder.path_join("tracks"))
	game.refresh_courses("ridge_stage")
	game.open_editor()
	var editor: RR_CourseEditor = game.course_editor
	if not require(is_instance_valid(editor) and not editor.course.is_empty(),"The shipped open stage did not load into the editor"):
		return false
	var original: Dictionary = editor.course.duplicate(true)
	editor.reverse_route()
	if not require(not editor.course.is_empty() and editor.course.points.front() == original.points.back() and editor.course.points.back() == original.points.front(),"The editor did not rebuild a valid reversed open stage"):
		return false
	var reversed_revision: String = editor.course.revision
	editor.undo()
	var passed := require(editor.course.revision == original.revision,"Undo did not restore original stage direction")
	editor.redo()
	passed = require(editor.course.revision == reversed_revision,"Redo did not restore reversed stage geometry") and passed
	editor.default_mood.select(1)
	editor.default_wet.value = 20
	editor.apply_settings()
	var draft: Dictionary = editor.author.duplicate(true)
	editor.test_course()
	var practice: RR_RaceSession = game.race
	passed = require(is_instance_valid(practice) and practice.session_context == "test_drive" and practice.track.spec.revision == editor.course.revision and practice.mood == "sunset" and is_equal_approx(practice.weather_target,0.2),"Test Drive did not use the reversed stage and its authored settings") and passed
	game.return_from_practice()
	passed = require(game.course_editor == editor and editor.author == draft and game.page == "editor","Test Drive did not return to the same draft") and passed
	editor.save_as("qa_reverse_stage","QA Reverse Stage")
	game.track_library = RR_TrackLibrary.new(game.assets,folder.path_join("tracks"))
	game.track_library.refresh()
	game.refresh_courses("qa_reverse_stage")
	game.show_page("quick")
	game.quick_racers.value = 1
	game.launch({"seed":2,"max_time":90})
	var race: RR_RaceSession = game.race
	if not require(is_instance_valid(race) and race.mode == "rally" and race.track.spec.id == "qa_reverse_stage" and race.track.spec.points.front() == original.points.back(),"Quick Race did not load the saved reversed stage"):
		return false
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var report: Dictionary = await race.completed
	var row: Dictionary = report.rows[0]
	passed = require(row.status == "FINISHED" and row.laps == 0 and row.sectors.size() == race.track.spec.gates.size()-1,"The reversed custom stage did not complete as a point-to-point rally") and passed
	var key: String = game.archive.record_key(race,race.vehicles[0])
	for path in [folder.path_join("tracks/qa_reverse_stage.json"),game.archive.record_path(key),folder.path_join("tracks"),folder.path_join("records"),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Editor rally: elapsed=",row.time,", sectors=",row.sectors.size(),", resets=",row.resets,", passed=",passed)
	return passed

func verify_max_grid(game: Node) -> bool:
	var folder := "user://qa/max_grid_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.track_library = RR_TrackLibrary.new(game.assets,folder.path_join("tracks"))
	var author: Dictionary = game.track_library.course("redline_gp").author_spec.duplicate(true)
	author.id = "qa_max_grid"
	author.name = "QA Maximum Grid"
	author.points[0] = [900,240]
	author.grid_count = 16
	var built := RR_TrackBuilder.new(game.track_library).build(author)
	if not require(built.has("course"),"16-slot course rejected: "+str(built.get("error",""))):
		return false
	if not require(game.track_library.save_course(built.course).has("id"),"16-slot course did not save"):
		return false
	game.show_page("quick")
	game.refresh_courses("redline_gp")
	var passed := require(game.quick_racers.max_value == 8,"The stock course exposed more slots than its grid")
	game.refresh_courses(author.id)
	game.quick_racers.value = 16
	game.quick_laps.value = 1
	game.refresh_courses("redline_gp")
	passed = require(game.quick_racers.max_value == 8 and game.quick_racers.value == 8,"The stock grid did not clamp the 16-car preference") and passed
	game.refresh_courses(author.id)
	passed = require(game.quick_racers.max_value == 16 and game.quick_racers.value == 16,"Custom course did not restore the 16-car grid preference") and passed
	game.launch({"seed":2,"max_time":180})
	var race: RR_RaceSession = game.race
	if not require(is_instance_valid(race) and race.vehicles.size() == 16 and race.target_laps == 1,"The custom course did not start all 16 racers"):
		return false
	var probe := DrivingProbe.new()
	probe.session = race
	install_probe(race,probe)
	var report: Dictionary = await race.completed
	var finishers: int = report.rows.filter(func(row: Dictionary) -> bool: return row.status == "FINISHED").size()
	passed = require(report.rows.size() == 16 and finishers >= 12,"The maximum grid did not fully classify or missed its finish target") and passed
	var names := {}
	for row: Dictionary in report.rows:
		names[row.name] = true
	passed = require(names.size() == 16,"The expanded roster has ambiguous driver labels") and passed
	game.save_replay()
	var replay_id := race.run_id
	var saved: Dictionary = game.archive.load_replay(replay_id)
	passed = require(not saved.is_empty() and saved.samples.front().poses.size() == 16,"The saved replay did not retain all 16 racers") and passed
	var key: String = game.archive.record_key(race,race.vehicles[0])
	var old_revision: String = race.track.spec.revision
	var original_name: String = race.track.spec.name
	var old_record: Dictionary = game.archive.best(key)
	var edited: Dictionary = game.track_library.course(author.id)
	edited.name = "Edited Maximum Grid"
	passed = require(game.track_library.save_course(edited,old_revision).has("id"),"Course edit did not save a new revision") and passed
	passed = require(not game.archive.valid_replay_course(edited,report),"Replay accepted mismatched course content") and passed
	game.open_saved_replay()
	passed = require(game.race.session_context == "replay" and game.race.track.spec.name == original_name and game.race.track.spec.revision == old_revision,"Replay did not open the original revision after the course edit") and passed
	var track_path := folder.path_join("tracks/qa_max_grid.json")
	var edited_revision: String = game.track_library.course(author.id).revision
	game.show_page("custom_courses")
	passed = require(game.active_course_pick.item_count == 1 and not game.archive_course_button.disabled,"Course manager did not list the saved custom course") and passed
	game.manage_custom_course(false)
	passed = require(not FileAccess.file_exists(track_path) and game.archive_course_pick.item_count == 1 and game.archive_course_button.disabled,"Archive did not move the saved course out of the active registry") and passed
	passed = require(game.track_library.save_course(edited).has("error") and game.track_library.archive_course("redline_gp").has("error"),"Archived IDs or stock courses could be overwritten") and passed
	game.track_library.refresh()
	var previous_viewer_id: int = game.race.get_instance_id()
	game.open_saved_replay()
	passed = require(game.track_library.course(author.id) == null and game.race.get_instance_id() != previous_viewer_id and game.race.session_context == "replay" and game.race.track.spec.revision == old_revision,"Replay could not open after the course was removed") and passed
	passed = require(not old_record.is_empty() and game.archive.best(key) == old_record,"Course edit or removal changed the original record") and passed
	game.show_page("custom_courses")
	game.manage_custom_course(true)
	game.track_library.refresh()
	var restored: Variant = game.track_library.course(author.id)
	passed = require(restored is Dictionary and restored.revision == edited_revision and game.restore_course_button.disabled and game.selected(game.track_pick) == author.id,"Restore did not return the saved revision to Quick Race") and passed
	for path in [track_path,track_path+".bak",game.track_library.archive_directory(),game.archive.record_path(key),game.archive.replay_dir().path_join(replay_id+".json"),folder.path_join("tracks"),folder.path_join("records"),game.archive.replay_dir(),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Maximum grid: ",finishers,"/16 finished, ",report.rows.size()," classified, passed=",passed)
	return passed

func verify_split_race(game: Node) -> bool:
	var folder := "user://qa/split_race_" + Crypto.new().generate_random_bytes(8).hex_encode()
	game.archive = RR_RaceArchive.new(game.assets,folder)
	game.show_page("quick")
	game.refresh_courses("redline_gp")
	game.second_device.add_item("QA Controller",9)
	game.second_device.select(game.second_device.get_item_index(9))
	game.second_device.item_selected.emit(game.second_device.selected)
	game.car_pick.select(item_index(game.car_pick,"Hachiroku_Drifter"))
	game.refresh_liveries()
	game.second_car.select(item_index(game.second_car,"Compact_Rally_Hatch"))
	game.second_car.item_selected.emit(game.second_car.selected)
	game.second_livery.select(2)
	var passed := require(game.second_car_setup.visible and game.selected(game.second_livery) == "green","Second player could not select an independent vehicle and livery")
	game.quick_laps.value = 1
	var probe := SplitProbe.new()
	game.launch({"seed":2,"max_time":180},probe)
	var race: RR_RaceSession = game.race
	if not require(is_instance_valid(race) and race.player_count == 2 and race.vehicles.size() == 8 and game.views.size() == 2,"Quick Race did not create the two-player eight-car grid"):
		return false
	probe.session = race
	var first := race.vehicles[0]
	var second := race.vehicles[1]
	passed = require(first.definition.id == "Hachiroku_Drifter" and second.definition.id == "Compact_Rally_Hatch" and str(second.livery.get("source_path",second.livery.path)).ends_with("_green.png") and race.router.devices == [-1,7],"The selected player builds or device assignments did not reach the race") and passed
	game.update_race_huds()
	passed = require(game.view_huds[0].data.name == "Player 1" and game.view_huds[1].data.name == "Player 2" and game.views[0].world_2d == game.views[1].world_2d,"Split-screen HUDs or the shared race world were misconfigured") and passed
	var report: Dictionary = await race.completed
	var players: Array = report.rows.filter(func(row: Dictionary) -> bool: return row.player)
	passed = require(players.size() == 2 and players.all(func(row: Dictionary) -> bool: return row.status == "FINISHED" and int(row.laps) == 1) and players[0].place != players[1].place,"Both players did not receive separate classified finishes") and passed
	game.save_replay()
	var saved: Dictionary = game.archive.load_replay(race.run_id)
	passed = require(not saved.is_empty() and saved.samples.front().poses.has(first.id) and saved.samples.front().poses.has(second.id),"The replay did not retain both player racers") and passed
	var record_paths: Array[String] = []
	for car in [first,second]:
		record_paths.append(game.archive.record_path(game.archive.record_key(race,car)))
	for path in record_paths+[game.archive.replay_dir().path_join(race.run_id+".json"),folder.path_join("records"),game.archive.replay_dir(),folder]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Split race: ",JSON.stringify(players.map(func(row: Dictionary) -> Array: return [row.name,row.place,row.time])),", passed=",passed)
	return passed

func verify_championship(game: Node) -> bool:
	var path := "user://qa/cup_" + Crypto.new().generate_random_bytes(8).hex_encode() + ".json"
	game.career = RR_Career.new(game.assets,false,path)
	game.career_available = true
	if not require(game.career.choose_starter("Compact_Rally_Hatch"),"Championship starter acquisition failed"):
		return false
	game.show_page("championship")
	game.start_stock_championship()
	var totals := {}
	var passed := true
	for i in range(RR_Career.STOCK_CUP.size()):
		var race: RR_RaceSession = game.race
		var round: Dictionary = RR_Career.STOCK_CUP[i]
		if not require(race.session_context == "championship" and race.track.spec.id == round.track and race.run_config.round == i and race.vehicles.size() == 8,"Championship loaded the wrong round or roster"):
			return false
		var probe := DrivingProbe.new()
		probe.session = race
		install_probe(race,probe)
		var report: Dictionary = await race.completed
		var player: Dictionary = report.rows.filter(func(row: Dictionary) -> bool: return row.player)[0]
		passed = require(player.status == "FINISHED" and int(player.laps) == int(round.laps),"Player did not finish the scheduled laps") and passed
		for row: Dictionary in report.rows:
			var points := int(RR_Career.POINTS[int(row.place)-1]) if row.status == "FINISHED" else 0
			totals[row.name] = int(totals.get(row.name,0)) + points
		print("Redline Cup round ",i+1,": ",round.track,", player P",player.place,", ",player.status,", ",report.time," s")
		var snapshot: Dictionary = game.career.profile.championship.duplicate(true)
		passed = require(snapshot.round == i+1 and snapshot.points == totals and not game.career.championship_round(report),"Championship points, progress or duplicate protection failed") and passed
		var reloaded := RR_Career.new(game.assets,false,path)
		var saved_snapshot: Variant = JSON.parse_string(JSON.stringify(snapshot))
		passed = require(reloaded.load_profile() and reloaded.profile.championship == saved_snapshot,"Championship state did not survive reload") and passed
		game.career = reloaded
		if i+1 < RR_Career.STOCK_CUP.size():
			game.restart_race()
	passed = require(game.rematch_button.disabled and "Final standings" in game.status.text and game.career.championship_standings().size() == 8,"The final standings did not include all eight drivers") and passed
	print("Redline Cup standings: ",JSON.stringify(game.career.championship_standings()))
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	return passed

func verify_career_events(game: Node) -> bool:
	var path := "user://qa/events_" + Crypto.new().generate_random_bytes(8).hex_encode() + ".json"
	var career := RR_Career.new(game.assets,false,path)
	game.career = career
	game.career_available = true
	if not require(career.choose_starter("Compact_Rally_Hatch"),"Career starter acquisition failed"):
		return false
	var passed := true
	for event_id: String in ["spec_cup","rally_cup","rival_kenji","midnight","endurance"]:
		var event_index: int = RR_Career.EVENTS.find_custom(func(e: Dictionary) -> bool: return e.id == event_id)
		var event: Dictionary = RR_Career.EVENTS[event_index]
		game.show_page("events")
		game.selected_event.select(event_index)
		game.refresh_event_details()
		passed = require(str(event.reward) in game.event_details.text and game.track_library.display_name(event.track) in game.event_details.text,"Event browser omitted the selected prize or course") and passed
		if not event.license.is_empty():
			var stock: Array = career.dealer(true).filter(func(row: Dictionary) -> bool: return row["class"] == event["class"])
			stock.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.price) < int(b.price))
			if not require(not stock.is_empty(),"No stock vehicle qualifies for the licensed event"):
				return false
			career.profile.credits = int(stock[0].price) + 5000
			if not require(career.buy_vehicle(stock[0].vehicle,true),"Could not prepare the licensed event vehicle"):
				return false
			var current_race: RR_RaceSession = game.race
			game.enter_event()
			passed = require(game.race == current_race and "Not eligible" in game.status.text,"Career menu allowed entry without the required license") and passed
			if not require(career.grant_license(event.license,10.0,true),"Could not prepare the licensed event fixture"):
				return false
		var instance: String = career.profile.active
		var credits: int = career.profile.credits
		var earned_before: Array = career.profile.achievements.duplicate()
		game.enter_event()
		var race: RR_RaceSession = game.race
		if not require(race.session_context == "career" and race.run_config.event.id == event_id and race.target_laps == event.laps,"Career menu did not launch the scheduled event"):
			return false
		if event.has("mood"):
			passed = require(race.mood == event.mood,"Career event did not apply its authored lighting") and passed
		if event.has("rival"):
			passed = require(race.vehicles.size() == 2 and race.progress[race.vehicles[1].id].name == event.rival,"The head-to-head event loaded the wrong opponent") and passed
		if event.get("spec_race",false):
			for car in race.vehicles:
				passed = require(car.definition.id == race.vehicles[0].definition.id and car.model.stats == race.vehicles[0].model.stats,"Spec entrants did not use the same build") and passed
		var probe := DrivingProbe.new()
		probe.session = race
		install_probe(race,probe)
		var report: Dictionary = await race.completed
		var player: Dictionary = report.rows.filter(func(row: Dictionary) -> bool: return row.player)[0]
		var payout := roundi(float(event.reward)*clampf(1.0-(int(player.place)-1)*0.18,0.12,1.0))
		if RR_VehicleProfile.matches_focus(game.assets.definition(str(player.vehicle)),event):
			payout = roundi(payout*RR_VehicleProfile.SPECIALIST_BONUS)
		# A finish that completes a collection goal also pays that goal's one-time reward.
		for goal in RR_Career.COLLECTIONS:
			if goal in career.profile.achievements and goal not in earned_before:payout += int(RR_Career.COLLECTIONS[goal])
		passed = require(player.status == "FINISHED" and career.profile.credits == credits+payout and career.profile.ledger.has(report.run_id) and not career.settle(report,event,instance),"Career result, payout, or duplicate prevention failed") and passed
		if event.has("rival"):
			var wrong_rival := report.duplicate(true)
			wrong_rival.run_id = report.run_id + "_wrong_rival"
			for row: Dictionary in wrong_rival.rows:
				if not row.player:
					row.name = "Elena Rossi"
			passed = require(not career.settle(wrong_rival,event,instance),"Career accepted a result against the wrong rival") and passed
		print(event_id,": P",player.place,", ",player.status,", laps=",player.laps,", credits=",career.profile.credits-credits)
	var reloaded := RR_Career.new(game.assets,false,path)
	passed = require(reloaded.load_profile() and reloaded.profile.credits == career.profile.credits and reloaded.profile.stats.races == 5,"Career events and credits did not survive reload") and passed
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	return passed

## Pickers list a filtered roster, so find a vehicle by its label rather than its catalog index.
func item_index(picker: OptionButton, text: String) -> int:
	for i in range(picker.item_count):
		if picker.get_item_text(i) == text:
			return i
	return -1
