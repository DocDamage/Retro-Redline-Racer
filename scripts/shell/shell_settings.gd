extends "res://scripts/shell/shell_base.gd"

## Shell layer 2: display, audio, control-binding and controller-device settings.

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
