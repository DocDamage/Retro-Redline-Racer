extends ColorRect
class_name RR_AtmosphereOverlay
## Optional per-view cloud shadow / fog layer drawn above the world and below rain, CRT and HUD.

const DRIFT := Vector2(9.0,-4.0)
var quality := 2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://shaders/atmosphere.gdshader")
	material = shader_material
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Day and sunset get drifting cloud shadows; rain and night get a cool ground fog that thickens with rain.
static func profile(mood: String, rain: float) -> Dictionary:
	var wet := clampf(rain,0.0,1.0)
	if mood == "night" or wet >= 0.3:
		var tint := Color(0.55,0.62,0.72) if mood != "night" else Color(0.32,0.38,0.5)
		return {"kind":"fog","tint":tint,"strength":0.14+0.14*wet,"coverage":0.5+0.25*wet,"feature_size":180.0}
	var shade := Color(0.08,0.07,0.12) if mood == "sunset" else Color(0.06,0.09,0.14)
	return {"kind":"clouds","tint":shade,"strength":0.26,"coverage":0.42,"feature_size":220.0}

## canvas is the viewport's world-to-screen transform; seconds drives the deterministic drift.
func update_view(canvas: Transform2D, view_size: Vector2, seconds: float, settings: Dictionary) -> void:
	var inverse := canvas.affine_inverse()
	var shader_material := material as ShaderMaterial
	shader_material.set_shader_parameter("view_size",view_size)
	shader_material.set_shader_parameter("world_origin",inverse.origin)
	shader_material.set_shader_parameter("world_x",inverse.x)
	shader_material.set_shader_parameter("world_y",inverse.y)
	shader_material.set_shader_parameter("drift",DRIFT*seconds)
	shader_material.set_shader_parameter("tint",settings.tint)
	shader_material.set_shader_parameter("strength",settings.strength)
	shader_material.set_shader_parameter("coverage",settings.coverage)
	shader_material.set_shader_parameter("feature_size",settings.feature_size)
	shader_material.set_shader_parameter("octaves",3 if quality == 2 else 1)

func parameter(key: String) -> Variant:
	return (material as ShaderMaterial).get_shader_parameter(key)
