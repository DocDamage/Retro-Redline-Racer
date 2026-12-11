extends Control
## Local menus and the shared lab, race, and replay presentation.
const INPUT_SETTINGS := "user://settings/controls.json"
const AUDIO_SETTINGS := "user://settings/audio.json"
## Race camera zoom: one view, and each half of split-screen. Closer than the lab default
## so the cars read clearly against the road.
const RACE_ZOOM := 2.4
const SPLIT_ZOOM := 1.6
var assets := RR_Catalog.new()
var career: RR_Career
var sandbox: RR_Career
var race: RR_RaceSession
var views: Array[SubViewport] = []
var cameras: Array[Camera2D] = []
var camera_impact_counts: Array[int] = []
var camera_shake: Array[float] = []
var view_huds: Array[RR_RaceHUD] = []
var rain_layers: Array[RR_RainOverlay] = []
var speed_layers: Array[RR_SpeedOverlay] = []
var grade_layers: Array[ColorRect] = []
var view_containers: Array[SubViewportContainer] = []
var grade_pick: OptionButton
var daily_label: Label
var photo := RR_PhotoMode.new(self)
var pixel_toggle: CheckBox
var speed_fx_toggle: CheckBox
## Real-time end of a hit-pause or photo-finish slow motion, in milliseconds; 0 when none.
var time_warp_until := 0
var photo_finish_seen: Dictionary = {}
var panel: VBoxContainer
var menu_root: VBoxContainer
var pages: Dictionary = {}
var page := "home"
var home_button: Button
var rematch_button: Button
var brand_heading: Label
var page_heading: Label
var backdrop: RR_MenuBackdrop
var last_race_config: Dictionary = {}
var sidebar: VBoxContainer
var menu_scroll: ScrollContainer
var quick_footer: MarginContainer
var quick_start: Button
var screen: HBoxContainer
var status: Label
var telemetry: RichTextLabel
var car_pick: OptionButton
var quick_vehicle_search: LineEdit
var second_vehicle_search: LineEdit
var sandbox_vehicle_search: LineEdit
var livery_pick: OptionButton
var sandbox_pack: OptionButton
var dealer_pack: OptionButton
var dealer_class: OptionButton
var dealer_specialty: OptionButton
var paint_shop: RR_PaintShop
var quick_profile: Label
var dealer_search: LineEdit
var dealer_affordable: CheckBox
var dealer_buy_button: Button
var dealer_test_button: Button
var second_car: OptionButton
var second_livery: OptionButton
var second_car_setup: VBoxContainer
var track_pick: OptionButton
var track_library: RR_TrackLibrary
var course_editor: RR_CourseEditor
var archive: RR_RaceArchive
var audio: RR_RaceAudio
var mode_pick: OptionButton
var first_device: OptionButton
var second_device: OptionButton
var weather: HSlider
var weather_pick: OptionButton
var mood_pick: OptionButton
var effects_pick: OptionButton
var debug_toggle: CheckBox
var residual_toggle: CheckBox
var manual_toggle: CheckBox
var absolute_toggle: CheckBox
var quality: CheckBox
var reduced_motion: CheckBox
var crt_toggle: CheckBox
var atmosphere_toggle: CheckBox
var atmosphere_layers: Array[RR_AtmosphereOverlay] = []
var underglow_pick: OptionButton
var crt_layers: Array[ColorRect] = []
var driving_line: CheckBox
var camera_mode: OptionButton
var quick_laps: SpinBox
var preferred_grid_size := 8
var preferred_drag_grid := 2
var updating_grid_limits := false
var quick_racers: SpinBox
var defaults_track := ""
var active_course_pick: OptionButton
var archive_course_pick: OptionButton
var archive_course_button: Button
var restore_course_button: Button
var applying_course_defaults := false
var rumble_toggle: CheckBox
var binding_profile: OptionButton
var binding_action: OptionButton
var binding_value: Label
var deadzone_sliders: Array[HSlider] = []
var bindings := RR_InputRouter.new()
var pending_binding: Dictionary = {}
var station_pick: OptionButton
var stats_rows: VBoxContainer
var live_sliders: Dictionary = {}
var career_rows: VBoxContainer
var run_event: Dictionary = {}
var run_instance := ""
var selected_event: OptionButton
var event_details: Label
var starter_pick: OptionButton
var dealer_pick: OptionButton
var garage_livery: OptionButton
var garage_tune: Dictionary = {}
var career_summary: Label
var career_statistics: Label
var achievement_rows: Dictionary = {}
var garage_pick: OptionButton
var used_toggle: CheckBox
var part_pick: OptionButton
var preset_pick: OptionButton
var benchmark_button: Button
var replay_state: RR_Replay
var replay_slider: HSlider
var replay_clock: Label
var replay_play_button: Button
var replay_speed_button: Button
var record_mode_pick: OptionButton
var record_pick: OptionButton
var replay_target: OptionButton
var replay_pick: OptionButton
var replay_poses: Dictionary = {}
var info_timer := 0.0
var hud_ms: Array[float] = []
var hud_refresh := 0.0
var paused := false
var recovery_devices: Array[OptionButton] = []
var controller_recovery: VBoxContainer
var career_available := false
var championship_input: LineEdit
var sandbox_car: OptionButton
var sandbox_livery: OptionButton
var sandbox_track: OptionButton
var sandbox_mode: OptionButton
var sandbox_part: OptionButton
var sandbox_laps: SpinBox
var sandbox_grid: SpinBox
var sandbox_tuning: Dictionary = {}
var practice_exit: Button
var display_settings := RR_PlayerSettings.DEFAULTS.duplicate()
var display_controls: Dictionary = {}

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
	add_vehicle_pack_filter(panel,car_pick,quick_vehicle_search,refresh_liveries)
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
	add_vehicle_pack_filter(second_car_setup,second_car,second_vehicle_search,func():fill_liveries(second_car,second_livery))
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
	button(panel,"Events and licenses",func(): show_page("events"))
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

func menu_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font_size = 16
	var typeface := SystemFont.new()
	typeface.font_names = PackedStringArray(["Bahnschrift","Segoe UI","sans-serif"])
	skin.default_font = typeface
	var base := menu_style(Color("1b3141"),Color("365267"),1)
	var hover := menu_style(Color("29495a"),Color("83efd0"),1)
	var focus := menu_style(Color(0,0,0,0),Color("83efd0"),2)
	var pressed := menu_style(Color("214b50"),Color("83efd0"),1)
	for type in ["Button","OptionButton"]:
		skin.set_stylebox("normal",type,base)
		skin.set_stylebox("hover",type,hover)
		skin.set_stylebox("pressed",type,pressed)
		skin.set_stylebox("focus",type,focus)
		skin.set_color("font_color",type,Color("ecf5fa"))
	skin.set_stylebox("focus","CheckBox",focus)
	skin.set_stylebox("panel","PopupMenu",base)
	skin.set_stylebox("hover","PopupMenu",hover)
	skin.set_constant("v_separation","PopupMenu",8)
	return skin

func menu_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

func display_check(key: String, caption: String) -> CheckBox:
	var control := check(panel,caption,bool(display_settings[key]))
	display_controls[key] = control
	return control

func save_display_settings() -> void:
	var next := {}
	for key in display_controls:
		var control: Control = display_controls[key]
		next[key] = control.selected if control is OptionButton else control.button_pressed
	var error := RR_PlayerSettings.write(next)
	if error != OK:
		status.text = "Settings could not be saved: " + error_string(error)
		return
	display_settings = next
	apply_window_settings(display_settings)
	status.text = "Settings saved. Race assists and damage apply at the next start."

func apply_window_settings(settings: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)

func new_page(key: String, title: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation",7)
	group.set_meta("title",title)
	group.hide()
	menu_root.add_child(group)
	pages[key] = group
	return group

func label_for(parent: VBoxContainer, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color",Color("a7bfcc"))
	parent.add_child(label)

func menu_spin(parent: VBoxContainer, caption: String, minimum: int, maximum: int, initial: int) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 1
	spin.value = initial
	row.add_child(spin)
	return spin

func show_page(key: String) -> void:
	if page == "audio" and key != "audio" and is_instance_valid(audio):
		audio.preview_voice.stop()
	if not pages.has(key):return
	page = key
	for name in pages:pages[name].visible = name == key
	page_heading.text = str(pages[key].get_meta("title"))
	brand_heading.visible = key != "home"
	home_button.visible = key != "home"
	quick_footer.visible = key == "quick"
	status.text = ""
	if key == "career":
		refresh_garage()
		status.text = career.load_notice
	if key == "events":refresh_event_details()
	if key == "achievements":refresh_achievements()
	if key == "dealer":refresh_dealer()
	if key == "sandbox":refresh_sandbox_tracks()
	if key == "custom_courses":refresh_custom_course_manager()
	if key == "records":refresh_personal_records()
	if key == "sandbox_build":refresh_sandbox_build()
	if key == "pause":practice_exit.visible = is_instance_valid(race) and race.session_context == "test_drive"
	update_menu_backdrop()
	menu_scroll.scroll_vertical = 0
	call_deferred("focus_page",key)

func focus_page(key: String) -> void:
	if page != key or not menu_scroll.is_visible_in_tree():return
	var control := first_focusable(pages[key])
	if control != null:control.grab_focus()

func first_focusable(group: Control) -> Control:
	for child in group.get_children():
		if not child is Control or not child.is_visible_in_tree():continue
		if child.focus_mode == Control.FOCUS_ALL and (not child is BaseButton or not child.disabled):return child
		var nested := first_focusable(child)
		if nested != null:return nested
	return null

func return_home() -> void:
	clear_world()
	show_menu_backdrop()
	show_page("home")
	audio.set_playlist("menu")

func show_menu_backdrop() -> void:
	if not is_instance_valid(backdrop):
		backdrop = RR_MenuBackdrop.new()
		backdrop.catalog = assets
		screen.add_child(backdrop)
	update_menu_backdrop()

func update_menu_backdrop() -> void:
	if not is_instance_valid(backdrop):return
	backdrop.player_car = selected(car_pick)
	backdrop.selected_livery = selected(livery_pick)
	var data: Variant = track_library.course(selected(track_pick))
	if page in ["sandbox","sandbox_build"]:
		backdrop.player_car = selected(sandbox_car)
		backdrop.selected_livery = selected(sandbox_livery)
		data = track_library.course(selected(sandbox_track))
	elif page == "dealer" and dealer_pick != null and dealer_pick.selected >= 0:
		backdrop.player_car = str(dealer_pick.get_item_metadata(dealer_pick.selected).vehicle)
		backdrop.selected_livery = "default"
	elif page == "garage" and career.profile.owned.has(career.profile.active):
		var instance: Dictionary = career.profile.owned[career.profile.active]
		backdrop.player_car = instance.vehicle
		backdrop.selected_livery = instance.livery
	backdrop.player_cosmetics = paint_shop.look_for(backdrop.player_car) if paint_shop != null else {}
	backdrop.turntable = page in ["garage","dealer","paint_shop","sandbox_build"]
	if is_instance_valid(quick_profile) and page == "quick":
		var definition := assets.definition(selected(car_pick))
		quick_profile.text = "" if definition.is_empty() else RR_VehicleProfile.spec_sheet(definition)
	if page == "paint_shop" and paint_shop != null:
		backdrop.player_car = paint_shop.vehicle
		backdrop.selected_livery = "default"
		backdrop.player_cosmetics = paint_shop.current()
	backdrop.course_name = str(data.name) if data is Dictionary else ""
	backdrop.route = data.get("points",[]) if data is Dictionary and page in ["quick","sandbox","sandbox_build"] else []
	backdrop.route_closed = data.get("closed",false) if data is Dictionary else false
	backdrop.title_screen = page == "home"
	backdrop.queue_redraw()

func open_lab() -> void:
	launch({"mode":"lab"})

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

func option(parent: VBoxContainer,values: Array) -> OptionButton:
	var o:=OptionButton.new()
	o.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for v in values:o.add_item(str(v))
	parent.add_child(o)
	return o

func button(parent: VBoxContainer,label: String,cb: Callable) -> Button:
	var b:=Button.new()
	b.text=label
	b.pressed.connect(func():
		if is_instance_valid(audio):
			audio.play_selection())
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func check(parent: VBoxContainer,label: String,value: bool) -> CheckBox:
	var c:=CheckBox.new()
	c.text=label
	c.button_pressed=value
	parent.add_child(c)
	return c

func slider(parent: VBoxContainer,label: String,low: float,high: float,step: float,value: float) -> HSlider:
	var l:=Label.new()
	l.text=label+"  %.2f"%value
	parent.add_child(l)
	var s:=HSlider.new()
	s.min_value=low
	s.max_value=high
	s.step=step
	s.value=value
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v:float):l.text=label+"  %.2f"%v)
	parent.add_child(s)
	return s

func selected(o: OptionButton) -> String:
	if o.selected < 0:return ""
	var value: Variant = o.get_item_metadata(o.selected)
	return value if value is String else o.get_item_text(o.selected)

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

func make_pack_filter(parent: VBoxContainer) -> OptionButton:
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
	picker.select(0)
	return picker

func in_pack(id: String, pack: String) -> bool:
	return pack.is_empty() or assets.data.vehicles[id].get("source_pack","wheels_in_pixels") == pack

func vehicle_search_field(parent: VBoxContainer) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = "Search vehicles"
	field.clear_button_enabled = true
	parent.add_child(field)
	return field

func add_vehicle_pack_filter(parent: VBoxContainer, vehicles: OptionButton, search: LineEdit, changed: Callable) -> OptionButton:
	var picker := make_pack_filter(parent)
	var refresh := func():
		var previous := selected(vehicles)
		var pack := selected(picker)
		var query := search.text.replace("_"," ").strip_edges().to_lower()
		vehicles.clear()
		var restored := -1
		for id: String in assets.ids():
			if in_pack(id,pack) and (query.is_empty() or query in id.replace("_"," ").to_lower()):
				vehicles.add_item(id)
				if id == previous:
					restored = vehicles.item_count-1
		vehicles.disabled = vehicles.item_count == 0
		vehicles.select(maxi(0,restored) if vehicles.item_count > 0 else -1)
		if selected(vehicles) != previous:
			changed.call()
	picker.item_selected.connect(func(_index: int):refresh.call())
	search.text_changed.connect(func(_query: String):refresh.call())
	return picker

func refresh_devices() -> void:
	var connected := Input.get_connected_joypads()
	for selector in [first_device, second_device]:
		var old: int = selector.get_selected_id()
		var first: bool = selector == first_device
		selector.clear()
		selector.add_item("P1 Keyboard" if first else "P2 Off", 1 if first else 0)
		for device in connected:
			selector.add_item("P%d %s · %d" % [1 if first else 2, Input.get_joy_name(device), device + 1], device + 2)
		selector.select(maxi(0, selector.get_item_index(old)))
	update_mode_setup()
	refresh_controller_recovery()

func refresh_controller_recovery() -> void:
	if not is_instance_valid(race) or race.state == "RESULTS" or controller_recovery == null:
		return
	var connected := race.router.all_connected()
	if connected and not controller_recovery.visible:
		return
	var was_open := controller_recovery.visible
	for slot in range(recovery_devices.size()):
		var selector := recovery_devices[slot]
		selector.visible = slot < race.player_count
		if not selector.visible:
			continue
		var assigned: int = race.router.devices[slot]
		var choice := selector.get_selected_id()-2 if was_open else assigned
		selector.clear()
		selector.add_item("P%d Select a device" % (slot+1),0)
		if slot == 0:
			selector.add_item("P1 Keyboard",1)
		for device in race.router.connected_pads():
			var pad_name := Input.get_joy_name(device)
			selector.add_item("P%d %s · %d" % [slot+1,pad_name if not pad_name.is_empty() else "Controller",device+1],device+2)
		var index := selector.get_item_index(choice+2)
		if index <= 0:
			index = selector.get_item_index(assigned+2)
		selector.select(maxi(0,index))
	controller_recovery.show()
	race.paused = true
	paused = true
	pending_binding.clear()
	sidebar.show()
	if not was_open:
		show_page("pause")
	status.text = "Choose a connected device for each player, then resume." if connected else "Controller disconnected. Reconnect it or choose a replacement."

func selected_devices(allow_second: bool) -> Array[int]:
	var devices: Array[int] = [first_device.get_selected_id() - 2]
	if allow_second and second_device.get_selected_id() >= 2:
		devices.append(second_device.get_selected_id() - 2)
	return devices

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
	for key in ["abs","tcs","damage","steering_assist","launch_control"]:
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
		for key in ["abs","tcs","damage","steering_assist","launch_control"]:last_race_config[key] = cfg[key]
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

func build_binding_controls() -> void:
	binding_profile = option(panel, ["Keyboard bindings", "P1 controller bindings", "P2 controller bindings"])
	binding_action = option(panel, RR_InputRouter.ACTIONS.map(func(action: String) -> String: return action.capitalize()))
	binding_value = Label.new()
	panel.add_child(binding_value)
	binding_profile.item_selected.connect(func(_index: int): refresh_binding_label())
	binding_action.item_selected.connect(func(_index: int): refresh_binding_label())
	button(panel, "Change binding", begin_binding)
	button(panel, "Restore default binding", restore_binding)
	for slot in range(2):
		deadzone_sliders.append(slider(panel, "P%d stick deadzone" % (slot + 1), 0.0, 0.5, 0.01, bindings.pad_deadzones[slot]))
	button(panel, "Save stick deadzones", save_deadzones)
	refresh_binding_label()

func build_audio_controls() -> void:
	audio = RR_RaceAudio.new()
	add_child(audio)
	var saved: Variant = RR_SaveStore.recover(AUDIO_SETTINGS)
	if saved is Dictionary and saved.get("schema") == 1:
		audio.apply_mix(saved.get("mix"))
	for key: String in RR_RaceAudio.DEFAULTS:
		var volume := slider(panel,key.capitalize()+" volume",0,1,0.01,float(audio.mix[key]))
		volume.value_changed.connect(func(value: float):
			var next := audio.mix.duplicate()
			next[key] = value
			audio.apply_mix(next))
	button(panel,"Save audio settings",func():
		var error := RR_SaveStore.write(AUDIO_SETTINGS,{"schema":1,"mix":audio.mix})
		status.text = "Audio settings saved" if error == OK else error_string(error))
	label_for(panel,"Soundtrack")
	var now_playing := Label.new()
	now_playing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(now_playing)
	audio.track_changed.connect(func(title: String):
		now_playing.text = "Now playing · "+title if not title.is_empty() else ""
		now_playing.visible = not title.is_empty())
	now_playing.hide()
	var soundtrack_pick := option(panel,[])
	var titles := audio.soundtrack.keys()
	titles.sort()
	for title: String in titles:
		soundtrack_pick.add_item("%s · %s" % [title,str(audio.soundtrack[title].playlist).capitalize()])
		soundtrack_pick.set_item_metadata(soundtrack_pick.item_count-1,title)
	var play_track_button := button(panel,"Play selected track",func():audio.select_track(selected(soundtrack_pick)))
	play_track_button.disabled = soundtrack_pick.item_count == 0
	button(panel,"Previous music track",audio.previous_track)
	button(panel,"Next music track",audio.next_track)
	button(panel,"Pause / resume music",audio.toggle_music_pause)
	label_for(panel,"Drive & Destroy sound library")
	var library_pick := option(panel,[])
	for path in RR_RaceAudio.sound_library():
		var name := path.get_file().get_basename().trim_prefix("DD_").replace("_"," ")
		library_pick.add_item(name.capitalize())
		library_pick.set_item_metadata(library_pick.item_count-1,path)
	var preview := button(panel,"Preview sound",func():audio.preview_clip(selected(library_pick)))
	preview.disabled = library_pick.item_count == 0
	button(panel,"Stop preview",audio.preview_voice.stop)

func control_settings() -> Dictionary:
	return {"schema": 1, "keyboard": bindings.keyboard_bindings.duplicate(true), "pads": bindings.pad_bindings.duplicate(true), "deadzones": bindings.pad_deadzones.duplicate()}

func refresh_binding_label() -> void:
	var profile := binding_profile.selected
	var action: String = RR_InputRouter.ACTIONS[binding_action.selected]
	if profile == 0 and not bindings.keyboard_bindings.has(action):
		var keys := PackedStringArray()
		for key in RR_InputRouter.KEY_DEFAULTS[action]:
			keys.append(OS.get_keycode_string(key))
		binding_value.text = " / ".join(keys)
		return
	var value: Array = bindings.keyboard_bindings[action] if profile == 0 else bindings.pad_bindings[profile-1].get(action, RR_InputRouter.PAD_DEFAULTS[action])
	match value[0]:
		"key": binding_value.text = OS.get_keycode_string(int(value[1]))
		"button":
			var names := ["A", "B", "X", "Y", "Back", "Guide", "Start", "Left stick", "Right stick", "Left shoulder", "Right shoulder", "D-pad up", "D-pad down", "D-pad left", "D-pad right"]
			var index := int(value[1])
			binding_value.text = names[index] if index < names.size() else "Button %d" % index
		"axis":
			var names := ["Left stick X", "Left stick Y", "Right stick X", "Right stick Y", "Left trigger", "Right trigger"]
			var index := int(value[1])
			var name_text: String = names[index] if index < names.size() else "Axis %d" % index
			binding_value.text = name_text + (" +" if value[2] == 1 else " −")

func begin_binding() -> void:
	var profile := binding_profile.selected
	var device := -1
	if profile > 0:
		var selector := first_device if profile == 1 else second_device
		device = selector.get_selected_id() - 2
		if device < 0:
			status.text = "Select a controller for this player first."
			return
	if is_instance_valid(race) and race.state != "RESULTS":
		race.paused = true
	pending_binding = {"profile":profile, "device":device, "action":RR_InputRouter.ACTIONS[binding_action.selected]}
	status.text = "Press a key. Esc cancels." if profile == 0 else "Press a button or move an axis. Esc cancels."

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

func restore_binding() -> void:
	pending_binding.clear()
	persist_binding(binding_profile.selected, RR_InputRouter.ACTIONS[binding_action.selected], [])

func persist_binding(profile: int, action: String, value: Array) -> void:
	var next := control_settings()
	var profile_bindings: Dictionary = next.keyboard if profile == 0 else next.pads[profile-1]
	if value.is_empty():
		profile_bindings.erase(action)
	else:
		profile_bindings[action] = value
	save_control_settings(next)

func save_deadzones() -> void:
	var next := control_settings()
	for slot in range(2):
		next.deadzones[slot] = deadzone_sliders[slot].value
	save_control_settings(next)

func save_control_settings(next: Dictionary) -> void:
	var error := RR_SaveStore.write(INPUT_SETTINGS, next)
	if error != OK:
		status.text = "Controls could not be saved: " + error_string(error)
		return
	bindings.load_bindings(next)
	refresh_binding_label()
	status.text = "Controls saved. They apply when you start a new session."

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

var ghost_data: RR_Replay
var ghost_sprite: Sprite2D
var ghost_livery: Dictionary = {}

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

func build_career() -> void:
	career_summary=Label.new()
	career_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	career_rows.add_child(career_summary)
	if not career_available:
		career_summary.text=career.last_error
		return
	var garage := new_page("garage","Garage")
	label_for(garage,"Free starter")
	starter_pick=option(garage,RR_Career.STARTERS)
	button(garage,"Choose starter",choose_starter)
	label_for(garage,"Owned vehicles")
	garage_pick=option(garage,[])
	garage_pick.item_selected.connect(func(i:int):
		career.select_instance(str(garage_pick.get_item_metadata(i)))
		refresh_garage()
		update_menu_backdrop())
	label_for(garage,"Owned vehicle livery")
	garage_livery=option(garage,[])
	garage_livery.item_selected.connect(func(_index: int):
		if career.set_livery(str(career.profile.active),selected(garage_livery)):
			update_menu_backdrop()
		else:status.text = "That livery could not be saved.")
	button(garage,"Test drive active vehicle",test_owned_vehicle)
	button(garage,"Customize appearance",func():
		var active: Dictionary = career.profile.owned.get(career.profile.active,{})
		if active.is_empty():status.text = "Choose a starter or an owned vehicle first."
		else:paint_shop.open(str(active.vehicle),"garage"))
	part_pick=option(garage,[])
	for part_id: String in RR_Career.PARTS:
		part_pick.add_item(RR_Career.part_caption(part_id))
		part_pick.set_item_metadata(part_pick.item_count-1,part_id)
	button(garage,"Purchase / equip part",buy_part)
	button(garage,"Remove selected part",func():
		if career.unequip(str(career.profile.active),selected(part_pick)):status.text = "Part removed. It remains in inventory."
		else:status.text = "That part is not installed on this vehicle.")
	add_tuning_sliders(garage,garage_tune)
	button(garage,"Apply garage tuning",func():
		if career.tune(str(career.profile.active),read_tuning(garage_tune)):status.text = "Tuning saved."
		else:status.text = "Select an owned vehicle first.")
	preset_pick=option(garage,["Circuit","Rally","Drift","Drag"])
	button(garage,"Save tuning preset",save_preset)
	button(garage,"Apply tuning preset",apply_preset)
	button(garage,"Compare with Quick Race vehicle",compare_vehicles)
	var dealer := new_page("dealer","Dealership")
	dealer_pack = make_pack_filter(dealer)
	dealer_pack.item_selected.connect(func(_index: int):refresh_dealer())
	dealer_search = LineEdit.new()
	dealer_search.placeholder_text = "Search vehicle or brand"
	dealer.add_child(dealer_search)
	dealer_search.text_changed.connect(func(_query: String):refresh_dealer())
	dealer_class = option(dealer,["All classes","D","C","B","A","S"])
	dealer_class.item_selected.connect(func(_index: int):refresh_dealer())
	dealer_specialty = option(dealer,["All specialties"]+RR_VehicleProfile.SPECIALTIES.values().map(func(info: Dictionary) -> String: return str(info.label)))
	dealer_specialty.item_selected.connect(func(_index: int):refresh_dealer())
	used_toggle=check(dealer,"Used stock",false)
	used_toggle.toggled.connect(func(_value: bool):refresh_dealer())
	dealer_affordable=check(dealer,"Within budget",false)
	dealer_affordable.toggled.connect(func(_value: bool):refresh_dealer())
	dealer_pick=option(dealer,[])
	dealer_pick.item_selected.connect(func(_index: int):show_dealer())
	dealer_buy_button = button(dealer,"Buy selected vehicle",buy_selected)
	dealer_test_button = button(dealer,"Test drive selected vehicle",test_dealer_vehicle)
	var events := new_page("events","Events and licenses")
	selected_event=option(events,RR_Career.EVENTS.map(func(e:Dictionary)->String:return e.name))
	event_details = Label.new()
	event_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	events.add_child(event_details)
	selected_event.item_selected.connect(func(_index: int):refresh_event_details())
	button(events,"Enter selected event",enter_event)
	for license_id: String in RR_Career.LICENSE_TESTS:
		var challenge: Dictionary = RR_Career.LICENSE_TESTS[license_id]
		button(events,str(challenge.name),func():enter_license(license_id))
		label_for(events,"Gold %.1fs · Silver %.1fs · Bronze %.1fs" % challenge.medals)
	var championship := new_page("championship","Championship")
	button(championship,"Start Redline Cup",start_stock_championship)
	championship_input=LineEdit.new()
	championship_input.placeholder_text="Comma-separated closed track IDs"
	championship_input.text="redline_gp,copper_rally,desert_dunes"
	championship.add_child(championship_input)
	button(championship,"Create custom championship",create_championship)
	button(championship,"Continue championship",enter_championship)
	button(championship,"Show standings",show_history)
	refresh_garage()

func refresh_garage() -> void:
	if garage_pick==null:return
	garage_pick.clear()
	for id in career.profile.owned:
		var d: Dictionary=career.profile.owned[id]
		var s:=career.effective(id)
		garage_pick.add_item("%s · %s %d"%[str(d.vehicle).replace("_"," "),RR_Benchmarks.class_name_for(int(s.rating)),int(s.rating)])
		var i:=garage_pick.item_count-1
		garage_pick.set_item_metadata(i,id)
		if id==career.profile.active:garage_pick.select(i)
	career_summary.text="%d credits · %d owned · %d wins"%[career.profile.credits,career.profile.owned.size(),career.profile.stats.wins]
	starter_pick.disabled = not career.profile.owned.is_empty()
	garage_livery.clear()
	var active: Dictionary = career.profile.owned.get(career.profile.active,{})
	if not active.is_empty():
		var definition := assets.definition(str(active.vehicle))
		var keys: Array = definition.liveries.keys()
		keys.sort()
		for key: String in keys:garage_livery.add_item(key)
		garage_livery.select(keys.find(active.livery))
		for key in garage_tune:garage_tune[key].value = active.tuning[key]

func test_owned_vehicle() -> void:
	var id := str(career.profile.active)
	var active: Dictionary = career.profile.owned.get(id,{})
	if active.is_empty():
		status.text = "Choose a starter or an owned vehicle first."
		return
	launch_practice("garage",str(active.vehicle),str(active.livery),career.effective(id),float(active.condition))

func test_dealer_vehicle() -> void:
	if dealer_pick.selected < 0:return
	var item: Dictionary = dealer_pick.get_item_metadata(dealer_pick.selected)
	launch_practice("dealer",str(item.vehicle),"default",assets.definition(str(item.vehicle)).stats,0.85 if item.used else 1.0)

func refresh_event_details() -> void:
	if event_details == null or selected_event.selected < 0:
		return
	var event: Dictionary = RR_Career.EVENTS[selected_event.selected]
	var length := "%d laps" % event.laps if event.mode == "circuit" else "Point-to-point"
	if event.mode == "drift":
		length = "%d s drift trial" % event.max_time
	var lines: PackedStringArray = [track_library.display_name(event.track)+" · "+length,
		"%d credits for first place" % event.reward]
	if event.has("min_score"):
		lines.append("%d points required for a payout" % event.min_score)
	if event.get("class","*") != "*":
		lines.append("Class "+str(event["class"]))
	if event.has("family"):
		lines.append("Vehicle family · "+str(event.family).capitalize())
	if event.has("vehicles"):
		lines.append(" / ".join(event.vehicles.map(func(id: String) -> String: return id.replace("_"," "))))
	if not str(event.license).is_empty():
		lines.append("License · "+str(event.license).replace("_"," "))
	var issue := career.event_entry_issue(event,str(career.profile.active))
	lines.append("Eligible to enter" if issue.is_empty() else issue)
	event_details.text = "\n".join(lines)

func enter_event() -> void:
	var event: Dictionary=RR_Career.EVENTS[selected_event.selected]
	var id:=str(career.profile.active)
	var issue := career.event_entry_issue(event,id)
	if not issue.is_empty():
		status.text="Not eligible · " + issue
		return
	var d: Dictionary=career.profile.owned[id]
	var config := {"weather_mode":event.get("weather_mode","fixed"),"wetness":float(event.get("wetness",0.0)),"context":"career","event":event,"instance":id,"track":event.track,"mode":event.mode,"laps":event.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(id)],"spec_race":event.get("spec_race",false),"eligible_vehicles":eligible_rivals(event),"condition":d.condition,"opponents":[event.rival] if event.has("rival") else [],"count":2 if event.has("rival") else 8,"max_time":900 if event.laps>6 else 360}
	if event.has("max_time"):
		config.max_time = event.max_time
	if event.has("mood"):
		config.mood = event.mood
	launch(config)

func championship_rivals() -> Array:
	return RR_AIDriver.RIVALS.map(func(rival: Dictionary) -> String: return rival.name)

func refresh_achievements() -> void:
	var profile := career.profile
	var stats: Dictionary = profile.stats
	career_statistics.text = "%d races · %d wins · %.1f km\n%d vehicles · %d licenses" % [
		stats.races,stats.wins,float(stats.distance_m)/1000.0,profile.owned.size(),profile.licenses.size()]
	for id in RR_Career.ACHIEVEMENTS:
		var description: Array = RR_Career.ACHIEVEMENTS[id]
		var state := "Earned" if id in profile.achievements else "Locked"
		if id in RR_Career.COLLECTIONS and id not in profile.achievements:
			var progress := RR_Career.collection_progress(profile,id)
			state = "%d / %d" % [mini(int(progress[0]),int(progress[1])),int(progress[1])]
		achievement_rows[id].text = "%s · %s\n%s" % [description[0],state,description[1]]

func start_stock_championship() -> void:
	if career.profile.owned.is_empty():
		status.text = "Choose a starter before entering the Redline Cup."
		return
	var cup: Dictionary = career.profile.championship
	if not cup.is_empty() and int(cup.round) < cup.rounds.size():
		status.text = "Continue the active championship to finish it."
		return
	if career.create_championship("Redline Cup",RR_Career.STOCK_CUP,championship_rivals()):
		enter_championship()
	else:
		status.text = "Could not save the Redline Cup."

func create_championship() -> void:
	var rounds: Array=[]
	for key in championship_input.text.split(",",false):
		var track_id:=key.strip_edges()
		if not RR_SaveStore.safe_id(track_id):status.text="Invalid track ID";return
		var d: Variant=track_library.course(track_id)
		if not d is Dictionary or not d.get("modes",[]).has("circuit"):status.text="Track is not circuit compatible: "+track_id;return
		rounds.append({"track":track_id,"laps":3})
	if career.create_championship("Custom cup",rounds,championship_rivals()):
		refresh_garage()
	else:status.text="Invalid championship configuration"

func enter_championship() -> void:
	var c: Dictionary=career.profile.championship
	if c.is_empty() or int(c.round)>=c.rounds.size() or not career.profile.owned.has(career.profile.active):
		status.text="No pending championship round or no vehicle."
		return
	var r: Dictionary=c.rounds[int(c.round)]
	var d: Dictionary=career.profile.owned[career.profile.active]
	launch({"context":"championship","round":c.round,"track":r.track,"mode":"circuit","laps":r.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(career.profile.active)],"opponents":c.opponents,"count":mini(8,c.opponents.size()+1)})

func show_history() -> void:
	var lines: Array[String]=[]
	for r: Dictionary in career.profile.history.slice(maxi(0,career.profile.history.size()-10)):
		lines.append("%s | %s | P%d | +%d"%[r.event,r.vehicle,r.place,r.payout])
	status.text="Recent races\n"+"\n".join(lines)
	var owned: Dictionary = career.profile.owned.get(career.profile.active,{})
	if not owned.is_empty():
		status.text += "\n\n%s mastery · %d races · %d wins · %.1f km · %.0f%% condition" % [owned.vehicle, owned.races, owned.wins, float(owned.distance_m)/1000.0, float(owned.condition)*100.0]
	if not career.profile.championship.is_empty():
		status.text += "\n\n" + championship_table(str(career.profile.championship.name))

func championship_table(title: String) -> String:
	var lines: PackedStringArray = [title]
	var place := 0
	for row: Dictionary in career.championship_standings():
		place += 1
		lines.append("%d. %s · %d pts · %d wins" % [place, row.name, row.points, row.wins])
	return "\n".join(lines)

func compare_vehicles() -> void:
	var quick := assets.definition(selected(car_pick))
	if quick.is_empty():
		status.text = "Choose a Quick Race vehicle to compare."
		return
	var a:=RR_Benchmarks.measure(quick.stats)
	var b:=career.effective(career.profile.active)
	if b.is_empty():return
	var m:=RR_Benchmarks.measure(b)
	status.text="Quick Race · PR %d\n%.1f km/h · stop %.1f m\n\nGarage · PR %d\n%.1f km/h · stop %.1f m"%[RR_Benchmarks.performance_rating(a),a.peak_kmh,a.brake_distance_m,b.rating,m.peak_kmh,m.brake_distance_m]

func choose_starter() -> void:
	if career.choose_starter(selected(starter_pick)):
		refresh_garage()
		status.text = "Starter added to your garage."
	else:
		status.text="Starter unavailable or already selected."

func buy_selected() -> void:
	var vehicle := "" if dealer_pick.selected < 0 else str(dealer_pick.get_item_metadata(dealer_pick.selected).vehicle)
	if not vehicle.is_empty() and career.buy_vehicle(vehicle,used_toggle.button_pressed):
		refresh_garage()
		refresh_dealer()
		status.text += "\n%s added to your garage." % vehicle.replace("_"," ")
	else:
		status.text="Vehicle purchase rejected. Check funds."

func buy_part() -> void:
	if career.buy_equip(career.profile.active,selected(part_pick)):
		refresh_garage()
	else:
		status.text="Part incompatible or insufficient funds."

func save_preset() -> void:
	var values := read_tuning(garage_tune)
	if career.tune(career.profile.active,values,selected(preset_pick)):
		refresh_garage()

func apply_preset() -> void:
	if career.apply_preset(career.profile.active,selected(preset_pick)):
		refresh_garage()

func enter_license(id: String) -> void:
	if not career.can_enter_license(id):
		status.text="National D required."
		return
	var challenge: Dictionary = RR_Career.LICENSE_TESTS[id]
	var config := {"context":"license","license":id,"track":challenge.track,"mode":challenge.mode,"laps":1,"count":1,
		"vehicle_ids":[challenge.vehicle],"liveries":["default"],"wetness":challenge.wetness,"max_time":float(challenge.medals[2])+25.0,
		"manual":false,"absolute_mode":false,"abs":true,"tcs":true,"damage":true,"steering_assist":false,"launch_control":false}
	if challenge.has("stop_box"):config.stop_box = challenge.stop_box
	launch(config)

func eligible_rivals(event: Dictionary) -> Array:
	var out:=[]
	for id: String in assets.ids():
		var d:=assets.definition(id)
		var rating := 0 if event.get("class","*") == "*" else RR_Benchmarks.build_rating(d.stats)
		if RR_Career.matches_event(event,id,d,rating):out.append(id)
	return out

func show_dealer() -> void:
	var has_offer := dealer_pick.selected >= 0
	dealer_test_button.disabled = not has_offer
	dealer_buy_button.disabled = true
	if not has_offer:
		status.text = "No vehicles match your filters."
		update_menu_backdrop()
		return
	var item: Dictionary = dealer_pick.get_item_metadata(dealer_pick.selected)
	dealer_buy_button.disabled = item.price > career.profile.credits
	status.text="%s · Class %s · PR %d\n%d credits · %d available\n%s"%[item.brand,item["class"],item.rating,item.price,career.profile.credits,RR_VehicleProfile.spec_sheet(assets.definition(str(item.vehicle)))]
	if item.used:status.text += "\n18,000 km · 85% condition"
	update_menu_backdrop()

func refresh_dealer() -> void:
	if dealer_pick == null:return
	var previous := "" if dealer_pick.selected < 0 else str(dealer_pick.get_item_metadata(dealer_pick.selected).vehicle)
	dealer_pick.clear()
	var index := 0
	var entries := career.dealer(used_toggle.button_pressed)
	var pack := selected(dealer_pack)
	var class_filter := dealer_class.get_item_text(dealer_class.selected)
	var query := dealer_search.text.replace("_"," ").strip_edges().to_lower()
	entries.sort_custom(func(a: Dictionary,b: Dictionary)->bool:return a.price < b.price if a.price != b.price else a.vehicle < b.vehicle)
	for item: Dictionary in entries:
		if not in_pack(str(item.vehicle),pack):
			continue
		if dealer_class.selected > 0 and item["class"] != class_filter:
			continue
		if dealer_specialty.selected > 0 and item.specialty != RR_VehicleProfile.SPECIALTIES.keys()[dealer_specialty.selected-1]:
			continue
		if dealer_affordable.button_pressed and item.price > career.profile.credits:
			continue
		var name := str(item.vehicle).replace("_"," ")
		if not query.is_empty() and query not in name.to_lower() and query not in str(item.brand).to_lower():
			continue
		dealer_pick.add_item("%s · %s %s · %s · %d cr" % [name,item["class"],item.tier_label,item.specialty_label,item.price])
		var position := dealer_pick.item_count-1
		dealer_pick.set_item_metadata(position,item)
		if previous == item.vehicle:index = position
	dealer_pick.disabled = dealer_pick.item_count == 0
	dealer_pick.select(index if dealer_pick.item_count > 0 else -1)
	show_dealer()

func simulate_economy() -> void:
	var report:=RR_Economy.simulate(assets,50)
	status.text=JSON.stringify(report,"  ")
