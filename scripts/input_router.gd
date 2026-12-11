extends RefCounted
class_name RR_InputRouter
## Per-device snapshots. Sample once per player per physics tick.
const ACTIONS := ["throttle", "brake", "left", "right", "handbrake", "boost", "shift_up", "shift_down", "reset"]
const KEY_DEFAULTS := {
	"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE], "boost": [KEY_SHIFT], "shift_up": [KEY_E],
	"shift_down": [KEY_Q], "reset": [KEY_R],
}
const PAD_DEFAULTS := {
	"throttle": ["axis", JOY_AXIS_TRIGGER_RIGHT, 1], "brake": ["axis", JOY_AXIS_TRIGGER_LEFT, 1],
	"left": ["axis", JOY_AXIS_LEFT_X, -1], "right": ["axis", JOY_AXIS_LEFT_X, 1],
	"handbrake": ["button", JOY_BUTTON_A], "boost": ["button", JOY_BUTTON_B],
	"shift_up": ["button", JOY_BUTTON_RIGHT_SHOULDER], "shift_down": ["button", JOY_BUTTON_LEFT_SHOULDER],
	"reset": ["button", JOY_BUTTON_Y],
}
var devices: Array[int] = [-1]
var keyboard_bindings: Dictionary = {}
var pad_bindings: Array[Dictionary] = [{}, {}]
var pad_deadzones: Array[float] = [0.18, 0.18]
var previous_shift: Dictionary = {}
var previous_reset: Dictionary = {}
var absolute_mode := false
var manual := false
var abs_enabled := true
var tcs_enabled := true
var rumble_enabled := true

func assign(ids: Array[int]) -> bool:
	if ids.is_empty() or ids.size() > 2:
		return false
	var seen := {}
	var connected := connected_pads()
	for id in ids:
		if id < -1 or seen.has(id) or (id == -1 and not seen.is_empty()) or (id >= 0 and not connected.has(id)):
			return false
		seen[id]=true
	stop_rumble()
	devices=ids.duplicate()
	previous_shift.clear()
	previous_reset.clear()
	return true

func connected_pads() -> Array[int]:
	return Input.get_connected_joypads()

func pad_button_pressed(device: int, button: JoyButton) -> bool:
	return Input.is_joy_button_pressed(device, button)

func pad_axis(device: int, axis: JoyAxis) -> float:
	return Input.get_joy_axis(device, axis)

func keyboard_pressed(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)

static func valid_binding(action: String, binding: Variant, keyboard: bool) -> bool:
	if action not in ACTIONS or not binding is Array or binding.size() < 2:
		return false
	var code: Variant = binding[1]
	if not (code is int or code is float) or not is_finite(float(code)) or float(code) != floorf(float(code)):
		return false
	if keyboard:
		return binding.size() == 2 and binding[0] == "key" and code > 0 and code < KEY_UNKNOWN and code != KEY_ESCAPE
	if binding[0] == "button":
		return binding.size() == 2 and code >= 0 and code < JOY_BUTTON_MAX and code != JOY_BUTTON_START
	if binding[0] != "axis" or binding.size() != 3 or code < 0 or code >= JOY_AXIS_MAX:
		return false
	var direction: Variant = binding[2]
	return (direction is float or direction is int) and absf(float(direction)) == 1.0

func load_bindings(settings: Variant) -> void:
	keyboard_bindings.clear()
	pad_bindings = [{}, {}]
	pad_deadzones = [0.18, 0.18]
	if not settings is Dictionary or settings.get("schema") != 1:
		return
	keyboard_bindings = validated_bindings(settings.get("keyboard"), true)
	var pads: Variant = settings.get("pads")
	if pads is Array and pads.size() == 2:
		for slot in range(2):
			pad_bindings[slot] = validated_bindings(pads[slot], false)
	var deadzones: Variant = settings.get("deadzones")
	if deadzones is Array and deadzones.size() == 2:
		for slot in range(2):
			var value: Variant = deadzones[slot]
			if (value is float or value is int) and is_finite(float(value)):
				pad_deadzones[slot] = clampf(float(value), 0.0, 0.5)

static func validated_bindings(value: Variant, keyboard: bool) -> Dictionary:
	var accepted := {}
	if value is Dictionary:
		for action: String in ACTIONS:
			if valid_binding(action, value.get(action), keyboard):
				accepted[action] = value[action].duplicate()
	return accepted

func strength(action: String, slot: int, id: int) -> float:
	if id < 0:
		var fallback: Array = KEY_DEFAULTS[action]
		var keys := [int(keyboard_bindings[action][1])] if keyboard_bindings.has(action) else fallback
		for key in keys:
			if keyboard_pressed(key):
				return 1.0
		return 0.0
	var binding: Array = pad_bindings[slot].get(action, PAD_DEFAULTS[action])
	if binding[0] == "button":
		return float(pad_button_pressed(id, int(binding[1])))
	var value := clampf(pad_axis(id, int(binding[1])) * float(binding[2]), 0.0, 1.0)
	var threshold := pad_deadzones[slot] if int(binding[1]) < JOY_AXIS_TRIGGER_LEFT else 0.0
	return value if value > threshold else 0.0

func all_connected() -> bool:
	var connected := connected_pads()
	for id in devices:
		if id >= 0 and not connected.has(id):
			return false
	return true

func rumble_impact(slot: int) -> void:
	if rumble_enabled and slot >= 0 and slot < devices.size():
		var id := devices[slot]
		if id >= 0 and connected_pads().has(id):
			Input.start_joy_vibration(id, 0.45, 0.24, 0.15)

func stop_rumble() -> void:
	for id in devices:
		if id >= 0:
			Input.stop_joy_vibration(id)

func sample(slot: int) -> Dictionary:
	var result := RR_VehicleModel.intent()
	result.manual=manual
	result.abs=abs_enabled
	result.tcs=tcs_enabled
	result.reset=false
	if slot < 0 or slot>=devices.size():
		return result
	var id := devices[slot]
	if id >= 0 and not connected_pads().has(id):
		previous_shift.erase(slot)
		previous_reset.erase(slot)
		return result
	result.throttle = strength("throttle", slot, id)
	result.brake = strength("brake", slot, id)
	result.steer = strength("right", slot, id) - strength("left", slot, id)
	if id >= 0 and absolute_mode:
		var stick := Vector2(result.steer, pad_axis(id, JOY_AXIS_LEFT_Y))
		if stick.length() > pad_deadzones[slot]:
			result.absolute = true
			result.angle = stick.angle()
	result.handbrake = strength("handbrake", slot, id) > 0.5
	result.boost = strength("boost", slot, id) > 0.5
	var up := strength("shift_up", slot, id) > 0.5
	var down := strength("shift_down", slot, id) > 0.5
	var reset := strength("reset", slot, id) > 0.5
	var shift := int(up)-int(down)
	result.shift=shift if shift!=int(previous_shift.get(slot,0)) else 0
	previous_shift[slot]=shift
	result.reset=reset and not previous_reset.get(slot,false)
	previous_reset[slot]=reset
	return result
