extends "res://scripts/shell/shell_career.gd"

## Local menus and the shared lab, race, and replay presentation. The shell is split by
## responsibility into the layers under scripts/shell/ (base, settings, race, menus,
## career); this top layer builds the pages and routes input.

func _ready() -> void:
	var saved_display: Variant = RR_SaveStore.recover(RR_PlayerSettings.PATH,RR_PlayerSettings.valid)
	display_settings = RR_PlayerSettings.values(saved_display)
	if saved_display is Dictionary:apply_window_settings(display_settings)
	theme = menu_theme()
	var background := ColorRect.new()
	background.color = Color("101e29")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation",0)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layout)
	sidebar = VBoxContainer.new()
	sidebar.custom_minimum_size.x = 356
	sidebar.add_theme_constant_override("separation",0)
	layout.add_child(sidebar)
	var scroll := ScrollContainer.new()
	menu_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	sidebar.add_child(scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:inset.add_theme_constant_override("margin_"+side,18)
	scroll.add_child(inset)
	menu_root=VBoxContainer.new()
	menu_root.add_theme_constant_override("separation",12)
	inset.add_child(menu_root)
	quick_footer = MarginContainer.new()
	quick_footer.add_theme_constant_override("margin_left",18)
	quick_footer.add_theme_constant_override("margin_right",26)
	quick_footer.add_theme_constant_override("margin_top",8)
	quick_footer.add_theme_constant_override("margin_bottom",14)
	sidebar.add_child(quick_footer)
	var actions := VBoxContainer.new()
	quick_footer.add_child(actions)
	quick_start = button(actions,"Start race",func():launch({}))
	quick_footer.hide()
	screen=HBoxContainer.new()
	screen.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(screen)
	var heading:=Label.new()
	brand_heading = heading
	heading.text="RETRO REDLINE"
	heading.add_theme_font_size_override("font_size",29)
	heading.add_theme_color_override("font_color",Color("eff8f5"))
	menu_root.add_child(heading)
	home_button = button(menu_root,"Main menu",return_home)
	page_heading = Label.new()
	page_heading.add_theme_font_size_override("font_size",20)
	page_heading.add_theme_color_override("font_color",Color("83efd0"))
	menu_root.add_child(page_heading)
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",Color("bdcdd2"))
	menu_root.add_child(status)
	if not assets.load_catalog():
		status.text="Asset catalog missing. Run the setup commands in README.md."
		return
	career=RR_Career.new(assets)
	sandbox = RR_Career.unlocked_garage(assets)
	archive = RR_RaceArchive.new(assets)
	career_available=career.load_profile()
	panel = new_page("home","Main menu")
	button(panel,"Quick race",func(): show_page("quick"))
	button(panel,"Career",func(): show_page("career"))
	button(panel,"Sandbox",func(): show_page("sandbox"))
	button(panel,"Vehicle lab",open_lab)
	button(panel,"Course editor",open_editor)
	button(panel,"Replays and records",func(): show_page("replays"))
	button(panel,"Settings",func(): show_page("settings"))
	panel = new_page("quick","Race setup")
	label_for(panel,"P1 vehicle")
	quick_vehicle_search = vehicle_search_field(panel)
	car_pick=option(panel,assets.ids())
	for i in range(car_pick.item_count):
		if car_pick.get_item_text(i)=="Hachiroku_Drifter":car_pick.select(i)
	label_for(panel,"P1 livery")
	livery_pick=option(panel,[])
	car_pick.item_selected.connect(func(_i:int): refresh_liveries())
	livery_pick.item_selected.connect(func(_i:int): update_menu_backdrop())
	quick_profile = Label.new()
	quick_profile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quick_profile.add_theme_color_override("font_color",Color("a7bfcc"))
	panel.add_child(quick_profile)
	button(panel,"Customize P1 appearance",func():
		if not selected(car_pick).is_empty():paint_shop.open(selected(car_pick),"quick"))
	refresh_liveries()
	quick_pack = add_vehicle_pack_filter(panel,car_pick,quick_vehicle_search,refresh_liveries,true)
	track_library = RR_TrackLibrary.new(assets)
	track_library.refresh()
	label_for(panel,"Course and mode")
	track_pick=option(panel,[])
	mode_pick=option(panel,[])
	track_pick.item_selected.connect(func(_index: int): refresh_course_modes())
	refresh_courses("redline_gp")
	button(panel,"Import custom course",open_course_import)
	button(panel,"Manage custom courses",func():show_page("custom_courses"))
	label_for(panel,"Local players")
	first_device=option(panel,["P1 Keyboard"])
	second_device=option(panel,["P2 Off"])
	second_car_setup = VBoxContainer.new()
	panel.add_child(second_car_setup)
	label_for(second_car_setup,"P2 vehicle")
	second_vehicle_search = vehicle_search_field(second_car_setup)
	second_car = option(second_car_setup,assets.ids())
	label_for(second_car_setup,"P2 livery")
	second_livery = option(second_car_setup,[])
	second_car.item_selected.connect(func(_index: int):fill_liveries(second_car,second_livery))
	fill_liveries(second_car,second_livery)
	add_vehicle_pack_filter(second_car_setup,second_car,second_vehicle_search,func():fill_liveries(second_car,second_livery),true)
	button(second_car_setup,"Customize P2 appearance",func():
		if not selected(second_car).is_empty():paint_shop.open(selected(second_car),"quick"))
	second_car_setup.hide()
	refresh_devices()
	Input.joy_connection_changed.connect(func(_id:int,_connected:bool):refresh_devices())
	weather_pick = option(panel,["Fixed wetness","Clear","Rain","Random weather","Changing weather"])
	weather=slider(panel,"Starting wetness",0,1,.05,0)
	weather.value_changed.connect(func(v:float):
		if not applying_course_defaults and is_instance_valid(race) and race.weather_mode == "fixed" and race.mode != "time_trial" and race.session_context != "license":
			if not is_equal_approx(race.weather_target,v):race.records_eligible = false
			race.weather_target=v)
	mood_pick=option(panel,["Day","Sunset","Night"])
	mood_pick.item_selected.connect(func(_index: int):
		if is_instance_valid(race):race.set_mood(selected(mood_pick).to_lower()))
	quick_laps = menu_spin(panel,"Laps",1,99,3)
	quick_racers = menu_spin(panel,"Grid size",1,16,8)
	mode_pick.item_selected.connect(func(_index: int):update_mode_setup())
	second_device.item_selected.connect(func(_index: int):update_mode_setup())
	quick_racers.value_changed.connect(func(value: float):
		if updating_grid_limits:
			return
		if selected(mode_pick) == "drag":
			preferred_drag_grid = int(value)
		else:
			preferred_grid_size = int(value))
	update_mode_setup()
	label_for(panel,"Daily challenge")
	daily_label = Label.new()
	daily_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	daily_label.add_theme_color_override("font_color",Color("ffd54a"))
	panel.add_child(daily_label)
	button(panel,"Start daily challenge",start_daily_challenge)
	refresh_daily_label()
	panel = new_page("custom_courses","Custom courses")
	label_for(panel,"Available courses")
	active_course_pick = option(panel,[])
	archive_course_button = button(panel,"Archive selected course",func():manage_custom_course(false))
	label_for(panel,"Archived courses")
	archive_course_pick = option(panel,[])
	restore_course_button = button(panel,"Restore selected course",func():manage_custom_course(true))
	button(panel,"Back to race setup",func():show_page("quick"))
	panel = new_page("paint_shop","Paint shop")
	paint_shop = RR_PaintShop.new(self)
	paint_shop.build(panel)
	panel = new_page("settings","Settings")
	button(panel,"Controls",func(): show_page("controls"))
	button(panel,"Audio",func(): show_page("audio"))
	button(panel,"Display and driving",func(): show_page("display"))
	button(panel,"Race HUD",func():show_page("hud"))
	panel = new_page("display","Display and driving")
	effects_pick=option(panel,["Effects off","Effects low","Effects high"])
	effects_pick.select(int(display_settings.effects))
	display_controls.effects = effects_pick
	effects_pick.item_selected.connect(func(_index: int):apply_effects_quality())
	debug_toggle=check(panel,"Debug routes / grip / AI",false)
	debug_toggle.toggled.connect(func(v:bool):apply_debug(v))
	residual_toggle=display_check("sprite_residual","Residual sprite rotation")
	residual_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race):
			for_car_residual(v))
	manual_toggle=display_check("manual","Manual transmission")
	manual_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race) and race.mode != "time_trial" and race.session_context != "license":
			if race.router.manual != v:race.records_eligible = false
			race.router.manual=v)
	absolute_toggle=display_check("absolute","Absolute stick heading")
	absolute_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race) and race.mode != "time_trial" and race.session_context != "license":
			if race.router.absolute_mode != v:race.records_eligible = false
			race.router.absolute_mode=v)
	quality=display_check("smoothing","Camera smoothing")
	quality.toggled.connect(func(v:bool):
		for c in cameras:
			c.position_smoothing_enabled=v)
	reduced_motion=display_check("reduced_motion","Reduced camera motion")
	crt_toggle=display_check("crt_scanlines","CRT scanlines")
	crt_toggle.toggled.connect(func(_enabled: bool): update_crt_layers())
	atmosphere_toggle=display_check("atmosphere","Cloud shadows and fog")
	atmosphere_toggle.toggled.connect(func(_enabled: bool): update_crt_layers())
	grade_pick=option(panel,RR_PlayerSettings.GRADE_NAMES)
	grade_pick.select(int(display_settings.color_grade))
	display_controls.color_grade = grade_pick
	grade_pick.item_selected.connect(func(_index: int):update_crt_layers())
	pixel_toggle=display_check("pixel_mode","Low-res pixel mode (needs race restart)")
	speed_fx_toggle=display_check("speed_effects","Speed lines and impact flashes")
	RR_Catalog.smooth_rotation = bool(display_settings.smooth_rotation)
	display_check("smooth_rotation","Smooth car turning: 64 directions (next race)").toggled.connect(func(v:bool):
		RR_Catalog.smooth_rotation = v
		update_menu_backdrop())
	underglow_pick=option(panel,RR_RaceLighting.UNDERGLOW_NAMES)
	underglow_pick.select(int(display_settings.underglow))
	display_controls.underglow = underglow_pick
	underglow_pick.item_selected.connect(func(_index: int):apply_effects_quality())
	driving_line=display_check("guide","Braking line guide")
	driving_line.toggled.connect(func(value: bool):
		if is_instance_valid(race) and race.run_config.get("guide",false) != value:
			race.records_eligible = false)
	camera_mode=option(panel,["Fixed north-up camera","Follow heading camera","Speed zoom camera","Course overview"])
	camera_mode.select(int(display_settings.camera))
	display_controls.camera = camera_mode
	rumble_toggle=display_check("rumble","Controller vibration")
	rumble_toggle.toggled.connect(func(enabled: bool):
		if is_instance_valid(race):
			race.router.rumble_enabled = enabled
			if not enabled:
				race.router.stop_rumble())
	display_check("fullscreen","Fullscreen")
	display_check("vsync","Vertical sync")
	display_check("abs","Anti-lock brakes")
	display_check("tcs","Traction control")
	display_check("damage","Mechanical damage")
	display_check("steering_assist","Steering assist")
	display_check("launch_control","Launch control")
	display_check("catch_up","Catch-up: keep the pack close")
	button(panel,"Save display and driving settings",save_display_settings)
	panel = new_page("hud","Race HUD")
	display_check("hud_position","Position and racer")
	display_check("hud_timing","Lap, sector and race time")
	display_check("hud_instruments","Speed and gear")
	display_check("hud_meters","Boost, tires and condition")
	display_check("hud_minimap","Minimap")
	display_check("hud_rpm","Engine RPM")
	display_check("hud_large_text","Larger HUD text")
	display_check("hud_high_contrast","High-contrast HUD")
	button(panel,"Save HUD settings",save_display_settings)
	panel = new_page("controls","Controls")
	bindings.load_bindings(RR_SaveStore.recover(INPUT_SETTINGS))
	build_binding_controls()
	panel = new_page("audio","Audio")
	build_audio_controls()
	panel = new_page("pause","Race paused")
	controller_recovery = VBoxContainer.new()
	panel.add_child(controller_recovery)
	for slot in range(2):
		recovery_devices.append(option(controller_recovery,[]))
	controller_recovery.hide()
	button(panel,"Resume",toggle_pause)
	button(panel,"Restart race",restart_race)
	button(panel,"Photo mode",func():photo.enter())
	practice_exit = button(panel,"Return from test drive",return_from_practice)
	practice_exit.hide()
	button(panel,"Settings",func(): show_page("settings"))
	panel = new_page("lab","Vehicle lab")
	button(panel,"Change vehicle or devices",func(): show_page("quick"))
	button(panel,"Restart lab",open_lab)
	station_pick=option(panel,["Acceleration straight","Braking straight","Skidpad","Slalom","Dirt","Sand","Grass"])
	button(panel,"Move to lab station",move_station)
	telemetry=RichTextLabel.new()
	telemetry.custom_minimum_size=Vector2(300,190)
	telemetry.fit_content=true
	panel.add_child(telemetry)
	stats_rows=VBoxContainer.new()
	panel.add_child(stats_rows)
	benchmark_button=button(panel,"Benchmark selected vehicle",benchmark)
	button(panel,"Save live tuning to user data",save_tune)
	button(panel,"Load saved live tuning",load_tune)
	panel = new_page("replays","Replays and records")
	replay_clock = Label.new()
	replay_clock.text = "Replay time"
	replay_clock.add_theme_color_override("font_color",Color("a7bfcc"))
	panel.add_child(replay_clock)
	replay_slider = HSlider.new()
	replay_slider.max_value = 1.0
	replay_slider.step = 0.01
	replay_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(replay_slider)
	replay_slider.value_changed.connect(func(v:float):
		if replay_state!=null:
			replay_state.seek(v)
			update_replay_controls())
	replay_target=option(panel,[])
	replay_play_button = button(panel,"Play replay",toggle_replay)
	replay_speed_button = button(panel,"Speed 1×",cycle_replay_speed)
	button(panel,"Save replay",save_replay)
	button(panel,"Photo mode",func():photo.enter())
	button(panel,"Open photos folder",func():photo.open_folder())
	replay_pick=option(panel,[])
	refresh_replays()
	button(panel,"Open saved replay",open_saved_replay)
	button(panel,"Exit replay",exit_replay)
	button(panel,"Show matching personal record",show_record)
	button(panel,"Browse personal records",func():show_page("records"))
	panel = new_page("records","Personal records")
	record_mode_pick = option(panel,["All race modes"])
	for mode in RR_RaceArchive.RECORD_MODES:
		record_mode_pick.add_item(str(mode).replace("_"," ").capitalize())
		record_mode_pick.set_item_metadata(record_mode_pick.item_count-1,mode)
	record_mode_pick.item_selected.connect(func(_index: int):refresh_personal_records())
	record_pick = option(panel,[])
	record_pick.item_selected.connect(func(_index: int):show_selected_record())
	button(panel,"Back to replays",func():show_page("replays"))
	panel = new_page("results","Race results")
	rematch_button = button(panel,"Rematch",restart_race)
	button(panel,"Replay this race",func():
		show_page("replays")
		toggle_replay())
	button(panel,"Save replay",save_replay)
	button(panel,"Show personal record",show_record)
	panel = new_page("editor","Course editor")
	button(panel,"Choose source course",func(): show_page("quick"))
	button(panel,"Return to editor draft",open_editor)
	panel = new_page("practice","Test drive")
	button(panel,"Return from test drive",return_from_practice)
	panel = new_page("career","Career")
	button(panel,"Garage",func(): show_page("garage"))
	button(panel,"Dealership",func(): show_page("dealer"))
	button(panel,"Events and licenses",func():
		refresh_story(true)
		show_page("events"))
	button(panel,"Championship",func(): show_page("championship"))
	button(panel,"History and standings",show_history)
	button(panel,"Achievements and statistics",func():show_page("achievements"))
	career_rows=VBoxContainer.new()
	panel.add_child(career_rows)
	panel = new_page("achievements","Achievements and statistics")
	career_statistics = Label.new()
	career_statistics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(career_statistics)
	for id in RR_Career.ACHIEVEMENTS:
		var badge := Label.new()
		badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(badge)
		achievement_rows[id] = badge
	button(panel,"Back to career",func():show_page("career"))
	build_career()
	build_sandbox()
	show_menu_backdrop()
	show_page("home")
	status.text = ""
	audio.set_playlist("menu")
	if "--verify-content" in OS.get_cmdline_user_args():
		preload("res://scripts/release_check.gd").run.call_deferred(self)
	elif "--capture-visual-review" in OS.get_cmdline_user_args():
		preload("res://scripts/visual_review.gd").run.call_deferred(self)

func return_home() -> void:
	clear_world()
	show_menu_backdrop()
	show_page("home")
	audio.set_playlist("menu")

func _unhandled_input(event: InputEvent) -> void:
	if photo.active:
		if photo.handle(event):get_viewport().set_input_as_handled()
		return
	var keyboard_pause: bool = event is InputEventKey and event.physical_keycode == KEY_ESCAPE and not event.echo
	var pad_pause: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and is_instance_valid(race) and race.router.devices.has(event.device)
	var back: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B
	if event.is_pressed() and (keyboard_pause or pad_pause or (back and sidebar.visible and (not is_instance_valid(race) or race.paused or race.state == "RESULTS"))):
		if is_instance_valid(race) and race.state != "RESULTS":
			if race.paused and page != "pause" and not pad_pause:show_page("pause")
			else:toggle_pause()
		elif replay_state != null:exit_replay()
		elif page in ["controls","audio","display","hud"]:show_page("settings")
		elif page in ["garage","dealer","events","championship"]:show_page("career")
		elif page == "achievements":show_page("career")
		elif page == "sandbox_build":show_page("sandbox")
		elif page == "custom_courses":show_page("quick")
		elif page == "records":show_page("replays")
		else:return_home()
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if pending_binding.is_empty():
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		pending_binding.clear()
		status.text = "Binding change canceled."
		get_viewport().set_input_as_handled()
		return
	var profile := int(pending_binding.profile)
	var binding: Array = []
	if profile == 0 and event is InputEventKey and event.pressed and not event.echo:
		binding = ["key", event.physical_keycode]
	elif profile > 0 and event.device == pending_binding.device:
		if event is InputEventJoypadButton and event.pressed:
			binding = ["button", event.button_index]
		elif event is InputEventJoypadMotion and absf(event.axis_value) >= 0.75:
			binding = ["axis", event.axis, 1 if event.axis_value > 0.0 else -1]
	if binding.is_empty():
		return
	get_viewport().set_input_as_handled()
	var action := str(pending_binding.action)
	if RR_InputRouter.valid_binding(action, binding, profile == 0):
		pending_binding.clear()
		persist_binding(profile, action, binding)
	else:
		status.text = "That control is reserved. Choose another control or press Esc."
