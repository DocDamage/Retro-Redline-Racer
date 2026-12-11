extends RefCounted
class_name RR_Customs
## Free cosmetic customization for any vehicle, saved per vehicle model and recorded in replays.
## Performance upgrades are separate: they are bought per owned car in RR_Career.PARTS.

const PATH := "user://settings/customs.json"
const OPTIONS := {
	"paint":["Factory paint","Red","Orange","Yellow","Lime","Green","Teal","Cyan","Blue","Violet","Magenta","Pink","Midnight black","Pearl white","Gunmetal"],
	"finish":["Factory finish","Gloss","Metallic","Pearl","Matte","Chrome"],
	"stripes":["No stripes","Center stripe","Twin stripes","Side stripes","Hood band","Two-tone"],
	"stripe_color":["White stripes","Black stripes","Red stripes","Gold stripes","Cyan stripes","Lime stripes"],
	"wing":["No wing","Ducktail spoiler","GT wing","Tall wing"],
	"roundel":["No roundel","White roundel","Yellow roundel","Black roundel"],
	"light_bar":["No light bar","Roof light bar"],
	"underglow":["Underglow from display setting","Cyan underglow","Magenta underglow","Lime underglow","Amber underglow"],
	"smoke":["White tire smoke","Black tire smoke","Red tire smoke","Blue tire smoke","Green tire smoke","Purple tire smoke","Yellow tire smoke"],
	"nitro":["Stock nitro flame","Blue nitro flame","Purple nitro flame","Green nitro flame","Red nitro flame"],
	"headlights":["Halogen headlights","Xenon headlights","Amber headlights"],
}
const PAINT_HUES := [0.0,0.0,0.07,0.15,0.25,0.33,0.45,0.52,0.62,0.74,0.83,0.92]
const STRIPE_COLORS := [Color("f4f1e8"),Color("17171c"),Color("e0393b"),Color("e8b33a"),Color("3fd6f0"),Color("8fe04a")]
const SMOKE_COLORS := [Color(0.86,0.86,0.88,0.7),Color(0.16,0.16,0.18,0.72),Color(0.93,0.3,0.3,0.7),Color(0.35,0.55,0.98,0.7),Color(0.4,0.9,0.45,0.7),Color(0.7,0.4,0.95,0.7),Color(0.98,0.88,0.35,0.7)]
const NITRO_COLORS := [Color.WHITE,Color(0.55,0.75,1.0),Color(0.85,0.55,1.0),Color(0.6,1.0,0.6),Color(1.0,0.5,0.45)]
const HEADLIGHT_COLORS := [Color("fff0c7"),Color("dcecff"),Color("ffc966")]

static func defaults() -> Dictionary:
	var out := {}
	for key in OPTIONS:
		out[key] = 0
	return out

## Unknown keys are dropped and out-of-range values reset, so saved files and replays cannot break a car.
static func normalize(data: Variant) -> Dictionary:
	var out := defaults()
	if not data is Dictionary:
		return out
	for key in OPTIONS:
		var value: Variant = data.get(key)
		if (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and int(value) >= 0 and int(value) < OPTIONS[key].size():
			out[key] = int(value)
	return out

static func is_stock(cosmetics: Dictionary) -> bool:
	return normalize(cosmetics) == defaults()

static func describe(cosmetics: Dictionary) -> String:
	var look := normalize(cosmetics)
	var parts := PackedStringArray()
	for key in OPTIONS:
		if look[key] > 0:
			parts.append(str(OPTIONS[key][look[key]]))
	return "Stock appearance" if parts.is_empty() else ", ".join(parts)

static func valid_store(data: Variant) -> bool:
	return data is Dictionary and data.get("schema") == 1 and data.get("vehicles") is Dictionary

static func read_store(path: String = PATH) -> Dictionary:
	var data: Variant = RR_SaveStore.recover(path,valid_store)
	var out := {}
	if valid_store(data):
		for id: Variant in data.vehicles:
			if id is String and RR_SaveStore.safe_id(id):
				out[id] = normalize(data.vehicles[id])
	return out

static func write_store(store: Dictionary, path: String = PATH) -> Error:
	var vehicles := {}
	for id: String in store:
		if RR_SaveStore.safe_id(id) and not is_stock(store[id]):
			vehicles[id] = normalize(store[id])
	return RR_SaveStore.write(path,{"schema":1,"vehicles":vehicles},valid_store)

## Pushes the paint, finish and stripe choice into a vehicle_finish material.
static func apply_material(material: ShaderMaterial, cosmetics: Dictionary, half_size: Vector2) -> void:
	var look := normalize(cosmetics)
	material.set_shader_parameter("paint",look.paint)
	material.set_shader_parameter("paint_hue",PAINT_HUES[look.paint] if look.paint < PAINT_HUES.size() else 0.0)
	material.set_shader_parameter("finish",look.finish)
	material.set_shader_parameter("stripes",look.stripes)
	material.set_shader_parameter("stripe_color",STRIPE_COLORS[look.stripe_color])
	material.set_shader_parameter("body_half",half_size)

static func smoke_color(cosmetics: Dictionary) -> Color:
	return SMOKE_COLORS[normalize(cosmetics).smoke]

static func nitro_color(cosmetics: Dictionary) -> Color:
	return NITRO_COLORS[normalize(cosmetics).nitro]

static func headlight_color(cosmetics: Dictionary) -> Color:
	return HEADLIGHT_COLORS[normalize(cosmetics).headlights]
