extends RefCounted
## Opt-in smoke check for the same package players launch.

static func run(game: Node) -> void:
	var tree := game.get_tree()
	var directory := "user://qa/release_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var source := directory.path_join("course.json")
	var imports := directory.path_join("custom")
	game.track_library = RR_TrackLibrary.new(game.assets,imports)
	var inventory_ok := check_inventory(game)
	game.show_page("quick")
	game.refresh_courses("redline_gp")
	var stock_ok := await start_and_check(game,"redline_gp","TopDown_001")
	var custom_ok := false
	var course: Variant = game.track_library.course("redline_gp_reverse")
	if course is Dictionary:
		course.id = "release_check"
		course.name = "Release check circuit"
		course.paint_cells = [[36,14,"dirt"]]
		if RR_SaveStore.write(source,course) == OK:
			game.import_course(source)
			game.track_library = RR_TrackLibrary.new(game.assets,imports)
			game.track_library.refresh()
			game.refresh_courses(course.id)
			if course.id in game.track_library.ids():
				custom_ok = await start_and_check(game,course.id,"Iconic_05")
				if custom_ok:
					custom_ok = game.race.track.surface_at(Vector2(584,232)) == "dirt"
	for path in [imports.path_join("release_check.json"),source,imports,directory]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var supplied := {}
	var expected := {}
	for cue: String in RR_RaceAudio.CLIPS:
		for path in RR_RaceAudio.clip_paths(cue):
			expected[path] = true
		for clip: AudioStream in RR_RaceAudio.effect_streams(cue):
			if clip.resource_path.begins_with(RR_RaceAudio.CLIP_DIR):
				supplied[clip.resource_path] = true
	print("Retro Redline supplied one-shots: %d/%d" % [supplied.size(),expected.size()])
	var has_wind := RR_RaceAudio.load_wav_loop(RR_RaceAudio.WIND_PATH) != null
	print("Retro Redline wind ambience: ",has_wind)
	var library_count := RR_RaceAudio.sound_library().size()
	print("Retro Redline sound library: ",library_count," WAVs")
	print("Retro Redline soundtrack: %d tracks, sedan loops: %d/4" % [RR_RaceAudio.soundtrack_index().size(),RR_RaceAudio.load_sedan_loops().size()])
	print("Retro Redline content check: stock=",stock_ok,", custom=",custom_ok)
	tree.quit(0 if inventory_ok and stock_ok and custom_ok and has_wind and library_count == 27 and supplied.size() == expected.size() else 1)

static func check_inventory(game: Node) -> bool:
	var assets: RR_Catalog = game.assets
	var errors := assets.verify_manifest_textures()
	errors.append_array(assets.verify_all())
	var livery_count := 0
	for id: String in assets.ids():
		livery_count += assets.definition(id).liveries.size()
	var inventory: Dictionary = assets.data.get("counts",{})
	if assets.ids().size() != inventory.get("vehicles") or livery_count != inventory.get("liveries"):
		errors.append("Vehicle inventory does not match the asset manifest count.")
	var registry: Variant = RR_Catalog.read_json("res://data/track_registry.json")
	if not registry is Dictionary or registry.get("schema") != 1 or not registry.get("tracks") is Array:
		errors.append("Missing packaged course registry.")
	else:
		var seen := {}
		for entry: Variant in registry.tracks:
			if not entry is Dictionary or not entry.get("id") is String or seen.has(entry.id):
				errors.append("Invalid or duplicate course registry entry.")
				continue
			seen[entry.id] = true
			var spec: Variant = game.track_library.course(entry.id)
			if not spec is Dictionary or spec.get("revision") != entry.get("revision") or spec.get("modes") != entry.get("modes"):
				errors.append("Missing or outdated packaged course: " + entry.id)
				continue
			var track := RR_Track.new()
			game.add_child(track)
			if not track.setup(spec,assets):
				errors.append("Cannot instantiate packaged course: " + entry.id)
			track.free()
		if seen.size() != game.track_library.shipped.size():
			errors.append("Stock course inventory does not match the registry.")
	if not errors.is_empty():
		for issue in errors:
			printerr(issue)
		return false
	print("Retro Redline packaged inventory: %d vehicles, %d textures, %d liveries, %d courses" % [assets.ids().size(),inventory.textures,livery_count,registry.tracks.size()])
	return true

static func start_and_check(game: Node, course_id: String, vehicle_id: String) -> bool:
	game.launch({"mode":"circuit","laps":3,"count":8,"fast_start":true,"vehicle_ids":[vehicle_id],"liveries":["default"]})
	var race: RR_RaceSession = game.race
	if not is_instance_valid(race) or race.track.spec.id != course_id or race.vehicles.size() != 8 or race.vehicles[0].definition.id != vehicle_id:
		return false
	var start := race.vehicles[1].position
	for frame in range(90):
		await game.get_tree().physics_frame
	return race.timer > 0.5 and race.vehicles[1].position.distance_to(start) > 8.0
