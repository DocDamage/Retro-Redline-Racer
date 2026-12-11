extends Control

## Shell layer 1: the state every screen shares, the menu theme, page switching and the
## small widget helpers the screens are built from.

const INPUT_SETTINGS := "user://settings/controls.json"
const AUDIO_SETTINGS := "user://settings/audio.json"
## Race camera zoom: one view, and each half of split-screen. Closer than the lab default
## so the cars read clearly against the road.
const RACE_ZOOM := 2.4
const SPLIT_ZOOM := 1.6
const FEATURED := "featured"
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
var quick_pack: OptionButton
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
var story_label: Label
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

var ghost_data: RR_Replay
var ghost_sprite: Sprite2D
var ghost_livery: Dictionary = {}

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

## Hooks the later layers override. The base and middle layers call them (page switching
## refreshes the page shown, a result updates the career), so they need a definition here.
func refresh_garage() -> void:
	pass

func refresh_event_details() -> void:
	pass

func refresh_achievements() -> void:
	pass

func refresh_dealer() -> void:
	pass

func refresh_sandbox_tracks() -> void:
	pass

func refresh_custom_course_manager() -> void:
	pass

func refresh_personal_records() -> void:
	pass

func refresh_sandbox_build() -> void:
	pass

func update_mode_setup() -> void:
	pass

func enter_championship() -> void:
	pass

func championship_table(title: String) -> String:
	return ""

func refresh_daily_label() -> void:
	pass
