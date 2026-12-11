extends RefCounted
class_name RR_PlayerSettings

const PATH := "user://settings/display.json"
const DEFAULTS := {"fullscreen":false,"vsync":true,"effects":2,"camera":0,"smoothing":true,"reduced_motion":false,"sprite_residual":false,"crt_scanlines":false,"atmosphere":false,"underglow":0,
	"manual":false,"absolute":false,"rumble":true,"abs":true,"tcs":true,"damage":true,"steering_assist":false,"catch_up":false,
	"launch_control":false,"guide":false,"hud_position":true,"hud_timing":true,"hud_instruments":true,
	"hud_meters":true,"hud_minimap":true,"hud_rpm":false,"hud_large_text":false,"hud_high_contrast":false,
	"color_grade":0,"pixel_mode":false,"speed_effects":true,"smooth_rotation":true}
## Colour grade choices; Auto picks one from the time of day and weather.
const GRADE_NAMES := ["Colour grade off","Colour grade: auto","Colour grade: arcade","Colour grade: warm","Colour grade: cool","Colour grade: rain wash"]

static func values(data: Variant) -> Dictionary:
	var normalized := DEFAULTS.duplicate()
	if not data is Dictionary or data.get("schema") != 1 or not data.get("values") is Dictionary:
		return normalized
	for key in normalized:
		var value: Variant = data.values.get(key)
		if normalized[key] is bool:
			if value is bool:normalized[key] = value
		elif RR_TrackLibrary.integer(value,0,maximum(key)):
			normalized[key] = int(value)
	return normalized

static func maximum(key: String) -> int:
	return {"camera":3,"underglow":RR_RaceLighting.UNDERGLOW_COLORS.size()-1,"color_grade":5}.get(key,2)

static func valid(data: Variant) -> bool:
	return data is Dictionary and data.get("schema") == 1 and data.get("values") is Dictionary

static func read(path: String = PATH) -> Dictionary:
	return values(RR_SaveStore.recover(path,valid))

static func write(settings: Dictionary, path: String = PATH) -> Error:
	return RR_SaveStore.write(path,{"schema":1,"values":values({"schema":1,"values":settings})},valid)
