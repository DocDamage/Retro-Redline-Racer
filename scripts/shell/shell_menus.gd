extends "res://scripts/shell/shell_race.gd"

## Shell layer 4: Quick Race setup helpers, vehicle and course pickers, custom courses,
## the course editor entry point and Sandbox.

func open_lab() -> void:
	launch({"mode":"lab"})

func launch_practice(origin: String, vehicle: String, livery: String, stats: Dictionary, condition: float, track_id: String = "vehicle_lab") -> void:
	var frozen: Variant = track_library.course(track_id)
	if not frozen is Dictionary or stats.is_empty():
		status.text = "Choose a vehicle and an available course first."
		return
	launch({"context":"test_drive","mode":"lab","draft":frozen,"return_page":origin,
		"vehicle_ids":[vehicle],"liveries":[livery],"builds":[stats.duplicate(true)],"condition":condition})

func return_from_practice() -> void:
	if not is_instance_valid(race) or race.session_context != "test_drive":return
	var origin := str(race.run_config.get("return_page","editor"))
	if origin == "editor":
		open_editor()
		return
	clear_world()
	show_menu_backdrop()
	show_page(origin if pages.has(origin) else "home")
	audio.set_playlist("menu")

func build_sandbox() -> void:
	var setup := new_page("sandbox","Sandbox")
	label_for(setup,"Vehicle and livery")
	sandbox_vehicle_search = vehicle_search_field(setup)
	sandbox_car = option(setup,assets.ids())
	sandbox_livery = option(setup,[])
	sandbox_car.item_selected.connect(func(_index: int):refresh_sandbox_liveries())
	sandbox_livery.item_selected.connect(func(_index: int):
		sandbox.set_livery(selected(sandbox_car),selected(sandbox_livery))
		update_menu_backdrop())
	sandbox_pack = add_vehicle_pack_filter(setup,sandbox_car,sandbox_vehicle_search,refresh_sandbox_liveries)
	label_for(setup,"Course and mode")
	sandbox_track = option(setup,[])
	sandbox_mode = option(setup,[])
	sandbox_track.item_selected.connect(func(_index: int):refresh_sandbox_modes())
	sandbox_laps = menu_spin(setup,"Laps",1,99,3)
	sandbox_grid = menu_spin(setup,"Grid size",1,16,8)
	button(setup,"Start sandbox race",start_sandbox)
	button(setup,"Free drive on selected course",func():
		var vehicle := selected(sandbox_car)
		launch_practice("sandbox",vehicle,selected(sandbox_livery),sandbox.effective(vehicle),1.0,selected(sandbox_track)))
	button(setup,"Customize appearance",func():
		if not selected(sandbox_car).is_empty():paint_shop.open(selected(sandbox_car),"sandbox"))
	button(setup,"Parts and tuning",func():
		if selected(sandbox_car).is_empty():
			status.text = "Choose a vehicle before changing its build."
			return
		show_page("sandbox_build"))
	var build := new_page("sandbox_build","Sandbox parts and tuning")
	sandbox_part = option(build,[])
	button(build,"Equip part",func():change_sandbox_part(true))
	button(build,"Remove part",func():change_sandbox_part(false))
	add_tuning_sliders(build,sandbox_tuning)
	button(build,"Apply sandbox tuning",func():
		if sandbox.tune(selected(sandbox_car),read_tuning(sandbox_tuning)):
			status.text = "Sandbox tuning applied."
			refresh_sandbox_build())
	button(build,"Back to sandbox",func():show_page("sandbox"))
	refresh_sandbox_liveries()
	refresh_sandbox_tracks()

func add_tuning_sliders(target: VBoxContainer, controls: Dictionary) -> void:
	controls.brake_bias = slider(target,"Front brake bias",0.35,0.75,0.01,0.62)
	controls.final_drive = slider(target,"Final drive",0.85,1.15,0.01,1.0)
	controls.steering = slider(target,"Steering response",0.75,1.25,0.01,1.0)

func read_tuning(controls: Dictionary) -> Dictionary:
	var values := {}
	for key in controls:values[key] = controls[key].value
	return values

func refresh_sandbox_liveries() -> void:
	var id := selected(sandbox_car)
	var definition := assets.definition(id)
	sandbox_livery.clear()
	if definition.is_empty():
		update_menu_backdrop()
		return
	var keys: Array = definition.liveries.keys()
	keys.sort()
	for key: String in keys:sandbox_livery.add_item(key)
	sandbox_livery.select(maxi(0,keys.find(sandbox.profile.owned[id].livery)))
	update_menu_backdrop()

func refresh_sandbox_tracks() -> void:
	var old := selected(sandbox_track)
	var ids := track_library.ids()
	sandbox_track.clear()
	for id: String in ids:
		sandbox_track.add_item(track_library.display_name(id))
		sandbox_track.set_item_metadata(sandbox_track.item_count-1,id)
	sandbox_track.select(maxi(0,ids.find(old)))
	refresh_sandbox_modes()

func refresh_sandbox_modes() -> void:
	var old := selected(sandbox_mode)
	var id := selected(sandbox_track)
	var data: Variant = track_library.course(id)
	sandbox_mode.clear()
	if not data is Dictionary:return
	var modes: Array = [] if id == "vehicle_lab" else data.modes
	for mode: String in modes:sandbox_mode.add_item(mode)
	if not modes.is_empty():sandbox_mode.select(maxi(0,modes.find(old)))
	update_menu_backdrop()

func refresh_sandbox_build() -> void:
	var id := selected(sandbox_car)
	var model: Dictionary = sandbox.profile.owned[id]
	var previous := selected(sandbox_part)
	sandbox_part.clear()
	for part: String in RR_Career.PARTS:
		if sandbox.compatible(id,part):
			sandbox_part.add_item(RR_Career.part_caption(part))
			sandbox_part.set_item_metadata(sandbox_part.item_count-1,part)
			if part == previous:sandbox_part.select(sandbox_part.item_count-1)
	for key in sandbox_tuning:sandbox_tuning[key].value = model.tuning[key]
	var equipped: Array = model.parts.values()
	status.text = "Stock build" if equipped.is_empty() else "Equipped: " + ", ".join(equipped)

func change_sandbox_part(equip: bool) -> void:
	var id := selected(sandbox_car)
	var part := selected(sandbox_part)
	var changed := sandbox.buy_equip(id,part) if equip else sandbox.unequip(id,part)
	if changed:refresh_sandbox_build()
	else:status.text = "That part is unavailable or not installed."

func start_sandbox() -> void:
	var mode := selected(sandbox_mode)
	if mode.is_empty():
		status.text = "Choose a race course or use Free Drive for the lab."
		return
	var vehicle := selected(sandbox_car)
	launch({"context":"sandbox","mode":mode,"track":selected(sandbox_track),"vehicle_ids":[vehicle],
		"liveries":[selected(sandbox_livery)],"builds":[sandbox.effective(vehicle)],"laps":int(sandbox_laps.value),"count":int(sandbox_grid.value)})

func refresh_liveries() -> void:
	fill_liveries(car_pick,livery_pick)
	update_menu_backdrop()

func fill_liveries(vehicle: OptionButton, liveries: OptionButton) -> void:
	liveries.clear()
	var definition := assets.definition(selected(vehicle))
	if definition.is_empty():
		return
	var keys: Array = definition.liveries.keys()
	keys.sort()
	for key: String in keys:
		liveries.add_item(key)
	liveries.select(keys.find("default"))

## Vehicle pack picker. "Featured cars" (last item) shows the hero roster; a search typed
## while it is selected looks through every pack, so any car can still be found.
func make_pack_filter(parent: VBoxContainer, featured_default: bool = false) -> OptionButton:
	var picker := option(parent,[])
	picker.add_item("All vehicle packs")
	picker.set_item_metadata(0,"")
	var titles := {"wheels_in_pixels":"Wheels in Pixels","top_down_500":"Top-Down Cars 500+","iconic_cars":"Iconic Cars"}
	var installed := {}
	for entry: Dictionary in assets.data.vehicles.values():
		installed[str(entry.get("source_pack","wheels_in_pixels"))] = true
	for pack: String in titles:
		if installed.has(pack):
			picker.add_item(titles[pack])
			picker.set_item_metadata(picker.item_count-1,pack)
	picker.add_item("Featured cars")
	picker.set_item_metadata(picker.item_count-1,FEATURED)
	picker.select(picker.item_count-1 if featured_default else 0)
	return picker

func in_pack(id: String, pack: String, query: String = "") -> bool:
	if pack == FEATURED:
		return not query.is_empty() or assets.is_featured(id)
	return pack.is_empty() or assets.data.vehicles[id].get("source_pack","wheels_in_pixels") == pack

func vehicle_search_field(parent: VBoxContainer) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = "Search vehicles"
	field.clear_button_enabled = true
	parent.add_child(field)
	return field

func add_vehicle_pack_filter(parent: VBoxContainer, vehicles: OptionButton, search: LineEdit, changed: Callable, featured_default: bool = false) -> OptionButton:
	var picker := make_pack_filter(parent,featured_default)
	var refresh := func():
		var previous := selected(vehicles)
		var pack := selected(picker)
		var query := search.text.replace("_"," ").strip_edges().to_lower()
		vehicles.clear()
		var restored := -1
		for id: String in assets.ids():
			if in_pack(id,pack,query) and (query.is_empty() or query in id.replace("_"," ").to_lower()):
				vehicles.add_item(id)
				if id == previous:
					restored = vehicles.item_count-1
		vehicles.disabled = vehicles.item_count == 0
		vehicles.select(maxi(0,restored) if vehicles.item_count > 0 else -1)
		if selected(vehicles) != previous:
			changed.call()
	picker.item_selected.connect(func(_index: int):refresh.call())
	search.text_changed.connect(func(_query: String):refresh.call())
	if featured_default:refresh.call()
	return picker

func refresh_courses(selected_id: String) -> void:
	track_pick.clear()
	var ids := track_library.ids()
	for id: String in ids:
		track_pick.add_item(track_library.display_name(id))
		track_pick.set_item_metadata(track_pick.item_count-1,id)
	track_pick.select(maxi(0, ids.find(selected_id)))
	refresh_course_modes()

func refresh_course_modes() -> void:
	var previous := selected(mode_pick)
	var id := selected(track_pick)
	var data: Variant = track_library.course(id)
	mode_pick.clear()
	if not data is Dictionary:
		return
	var modes: Array = ["lab"] if id == "vehicle_lab" else RR_TrackLibrary.race_modes(data)
	for mode: String in modes:
		if mode == "elimination" and data.grid.size() < 2:
			continue
		mode_pick.add_item(mode)
	var defaults: Dictionary = data.get("defaults",{})
	if defaults_track != id and not defaults.is_empty() and weather != null and quick_laps != null:
		applying_course_defaults = true
		previous = str(defaults.mode)
		weather.value = float(defaults.wetness)
		weather_pick.select(RR_TrackLibrary.WEATHER_MODES.find(defaults.get("weather_mode","fixed")))
		mood_pick.select(["day","sunset","night"].find(defaults.mood))
		quick_laps.value = int(defaults.laps)
		applying_course_defaults = false
	defaults_track = id
	if mode_pick.item_count > 0:
		mode_pick.select(0)
	for index in range(mode_pick.item_count):
		if mode_pick.get_item_text(index) == previous:
			mode_pick.select(index)
			break
	update_mode_setup()
	update_menu_backdrop()

func refresh_daily_label() -> void:
	if daily_label == null:return
	var key := RR_DailyChallenge.today()
	var config := RR_DailyChallenge.challenge(key,track_library,assets)
	daily_label.text = "%s\n%s\n%s" % [key,RR_DailyChallenge.describe(config,assets,track_library),RR_DailyChallenge.board_text(key)]

func start_daily_challenge() -> void:
	var config := RR_DailyChallenge.challenge(RR_DailyChallenge.today(),track_library,assets)
	if config.is_empty():
		status.text = "No daily challenge is available for this build."
		return
	config.devices = selected_devices(false)
	launch(config)

func update_mode_setup() -> void:
	if quick_racers == null or quick_laps == null:
		return
	var mode := selected(mode_pick)
	var drag_selected := mode == "drag"
	var course: Variant = track_library.course(selected(track_pick))
	if not course is Dictionary:
		return
	var solo := mode in ["time_trial","lab","checkpoint"]
	second_car_setup.visible = not solo and second_device.get_selected_id() >= 2
	var maximum := 1 if solo else mini(course.grid.size(),2 if drag_selected else 16)
	var minimum := 2 if not solo and (mode == "elimination" or second_device.get_selected_id() >= 2) else 1
	updating_grid_limits = true
	quick_laps.get_parent().visible = mode not in ["drag","elimination","rally","lab"]
	quick_racers.get_parent().visible = not solo
	quick_racers.min_value = 1
	quick_racers.max_value = maximum
	quick_racers.min_value = mini(maximum,minimum)
	quick_racers.set_value_no_signal(preferred_drag_grid if drag_selected else preferred_grid_size)
	updating_grid_limits = false

func open_course_import() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Import custom course"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.json", "Custom course")
	add_child(dialog)
	dialog.file_selected.connect(func(path: String):
		import_course(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.65)

func import_course(path: String) -> void:
	var imported := track_library.import_file(path)
	if imported.has("error"):
		status.text = str(imported.error)
		return
	refresh_courses(str(imported.id))
	status.text = "Course imported. Choose a supported mode and start a race."

func refresh_custom_course_manager() -> void:
	var archived := track_library.archived_courses()
	var available := track_library.custom.keys()
	var archived_ids := archived.keys()
	available.sort()
	archived_ids.sort()
	active_course_pick.clear()
	archive_course_pick.clear()
	for id: String in available:
		active_course_pick.add_item(track_library.display_name(id))
		active_course_pick.set_item_metadata(active_course_pick.item_count-1,id)
	for id: String in archived_ids:
		archive_course_pick.add_item(str(archived[id].name))
		archive_course_pick.set_item_metadata(archive_course_pick.item_count-1,id)
	active_course_pick.disabled = available.is_empty()
	archive_course_pick.disabled = archived_ids.is_empty()
	archive_course_button.disabled = available.is_empty()
	restore_course_button.disabled = archived_ids.is_empty()

func manage_custom_course(restore: bool) -> void:
	var id := selected(archive_course_pick if restore else active_course_pick)
	var result := track_library.restore_course(id) if restore else track_library.archive_course(id)
	if result.has("error"):
		status.text = str(result.error)
		return
	var current := selected(track_pick)
	refresh_courses(id if restore else current)
	refresh_custom_course_manager()
	status.text = "%s restored." % result.name if restore else "%s archived." % result.name

func open_editor() -> void:
	if is_instance_valid(course_editor) and course_editor.get_parent() == screen:
		show_page("editor")
		return
	clear_world()
	audio.set_playlist("menu")
	if not is_instance_valid(course_editor):
		var id := selected(track_pick)
		var initial: Variant = track_library.course("redline_gp" if id == "vehicle_lab" else id)
		if not initial is Dictionary:
			status.text = "Choose an available course before opening the editor."
			return
		course_editor = RR_CourseEditor.new()
		screen.add_child(course_editor)
		course_editor.setup(track_library, initial)
		course_editor.course_saved.connect(refresh_courses)
		course_editor.load_requested.connect(load_selected_course_into_editor)
		course_editor.test_requested.connect(func(snapshot: Dictionary):
			launch({"context":"test_drive", "mode":"lab", "draft":snapshot,"return_page":"editor"}))
	else:
		screen.add_child(course_editor)
	show_page("editor")
	status.text = "Drag route points, right-click to delete, and use the wheel to zoom."

func load_selected_course_into_editor() -> void:
	var id := selected(track_pick)
	var data: Variant = track_library.course("redline_gp" if id == "vehicle_lab" else id)
	if data is Dictionary:
		course_editor.load_course(data)
		course_editor.fit_course()
