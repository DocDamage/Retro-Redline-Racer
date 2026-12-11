extends RefCounted
class_name RR_Catalog

const PATH = "res://data/asset_catalog.json"
var data: Dictionary = {}
var textures: Dictionary = {}
## Use the 64-direction companion sheets from tools/smooth_rotations.py when they exist.
static var smooth_rotation := true
static var companion_exists: Dictionary = {}

const HERO_PATH := "res://data/hero_roster.json"
var featured_cache: Array = []

func load_catalog() -> bool:
	var value: Variant = read_json(PATH)
	if not value is Dictionary or value.get("schema", 0) != 1:
		push_error("Run tools/import_assets.py against the supplied ZIP first.")
		return false
	data = value
	return true

static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

## Featured ("hero") vehicles from tools/pick_hero_roster.py: the hand-drawn cars plus a
## few representatives per tier. Empty when the file is missing, which means "all".
func featured_ids() -> Array:
	if featured_cache.is_empty():
		var value: Variant = read_json(HERO_PATH)
		var listed: Array = value.get("vehicles",[]) if value is Dictionary and value.get("schema",0) == 1 else []
		for id: Variant in listed:
			if id is String and data.get("vehicles",{}).has(id):featured_cache.append(id)
		if featured_cache.is_empty():featured_cache = ids()
	return featured_cache

func is_featured(id: String) -> bool:
	return featured_ids().has(id)

func ids() -> Array:
	var keys: Array = data.get("vehicles", {}).keys()
	keys.sort()
	return keys

func definition(id: String) -> Dictionary:
	var d: Dictionary = data.get("vehicles", {}).get(id, {}).duplicate(true)
	if smooth_rotation and d.has("liveries"):
		for key in d.liveries:d.liveries[key] = directional(d.liveries[key])
	return d

## A livery switched to its 64-direction sheet when one was generated; otherwise unchanged.
## The 16-frame sheet stays the reference artwork, so every fourth frame matches it exactly.
static func directional(livery: Dictionary) -> Dictionary:
	if int(livery.get("frames",16)) != 16:return livery
	var path := str(livery.path)
	var companion := path.get_basename()+"_dir64.png"
	if not companion_exists.has(companion):
		companion_exists[companion] = ResourceLoader.exists(companion,"Texture2D")
	if not companion_exists[companion]:return livery
	var next := livery.duplicate(true)
	next.source_path = path
	next.path = companion
	next.frames = 64
	next.right_frame = int(livery.right_frame)*4
	return next

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		if not ResourceLoader.exists(path, "Texture2D"):
			push_error("Missing texture: " + path)
			return null
		textures[path] = load(path) as Texture2D
	return textures[path]

static func vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func verify_all() -> PackedStringArray:
	var errors := PackedStringArray()
	for id: String in ids():
		var d := definition(id)
		for l: Dictionary in d.liveries.values():
			var tex := texture(l.path)
			if tex == null or tex.get_width() != int(l.frame_size[0]) * int(l.get("frames",16)) or tex.get_height() != int(l.frame_size[1]):
				errors.append(id + ": " + str(l.path))
	return errors

func verify_manifest_textures() -> PackedStringArray:
	var errors := PackedStringArray()
	var entries: Variant = data.get("textures")
	if not entries is Dictionary or entries.size() != data.get("counts",{}).get("textures"):
		errors.append("Texture inventory does not match the asset manifest count.")
		return errors
	for entry: Variant in entries.values():
		if not entry is Dictionary or not entry.get("path") is String or not entry.get("size") is Array or entry.size.size() != 2:
			errors.append("Invalid texture manifest entry.")
			continue
		var resource := texture(entry.path)
		if resource == null or resource.get_size() != vec(entry.size):
			errors.append("Missing or incorrect packaged texture: " + entry.path)
	return errors
