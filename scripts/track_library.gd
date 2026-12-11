extends RefCounted
class_name RR_TrackLibrary

const STOCK := ["redline_gp", "redline_gp_reverse", "copper_rally", "copper_rally_reverse", "desert_dunes", "desert_dunes_reverse", "ridge_stage", "quarter_mile", "braking_school", "club_handling", "vehicle_lab"]
const SURFACES := ["asphalt", "dirt", "sand", "grass", "snow", "ice"]
const WEATHER_MODES := ["fixed","clear","rain","random","changing"]
## Modes every suitable course supports without declaring them: police pursuit on closed
## circuits, and the arcade checkpoint run on circuits and stages.
const DERIVED_MODES := ["pursuit","checkpoint"]

static func race_modes(data: Dictionary) -> Array:
	var modes: Array = data.get("modes",[]).duplicate()
	if "circuit" in modes and bool(data.get("closed",false)):
		for mode in DERIVED_MODES:
			if mode not in modes:modes.append(mode)
	elif "rally" in modes and "checkpoint" not in modes:
		modes.append("checkpoint")
	return modes
const ATLASES := ["race_track_1", "race_track_2", "race_track_3", "grass", "grass2", "grass3", "dirt_1", "dirt_2", "sand", "sand_clean", "snow", "ice", "snow_road", "winter_road"]
const BARRIERS := ["red","yellow","white","black","green"]
const HAZARDS := ["oil","puddle"]
const CARDINAL := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const DIAGONAL := [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const MAX_FILE_BYTES := 12 * 1024 * 1024

var assets: RR_Catalog
var directory: String
var custom: Dictionary = {}
var shipped: Array = STOCK.duplicate()
var shipped_names: Dictionary = {}

func _init(catalog: RR_Catalog, path: String = "user://custom_tracks") -> void:
	assets = catalog
	directory = path
	var registry: Variant = RR_Catalog.read_json("res://data/track_registry.json")
	if registry is Dictionary:
		for entry: Dictionary in registry.get("tracks", []):
			shipped_names[entry.id] = entry.name
			if entry.id not in shipped:
				shipped.append(entry.id)

func refresh() -> void:
	custom = registered_courses(directory)

func registered_courses(folder: String) -> Dictionary:
	var courses := {}
	if not DirAccess.dir_exists_absolute(folder):
		return courses
	for filename in DirAccess.get_files_at(folder):
		if filename.get_extension() != "json":
			continue
		var data: Variant = read_course_file(folder.path_join(filename))
		if validate(data).is_empty() and data.id == filename.get_basename() and not is_shipped(data.id):
			if data.get("revision") == revision(data):
				courses[data.id] = data
	return courses

func archive_directory() -> String:
	return directory.path_join("archived")

func archived_courses() -> Dictionary:
	return registered_courses(archive_directory())

func archive_course(id: String) -> Dictionary:
	return move_course(id,directory,archive_directory())

func restore_course(id: String) -> Dictionary:
	return move_course(id,archive_directory(),directory)

func move_course(id: String, from: String, to: String) -> Dictionary:
	if not RR_SaveStore.safe_id(id) or is_shipped(id):
		return {"error":"Choose a saved custom course."}
	var source := from.path_join(id+".json")
	var target := to.path_join(id+".json")
	var data: Variant = read_course_file(source)
	if not data is Dictionary or data.get("id") != id or not validate(data).is_empty() or data.get("revision") != revision(data):
		return {"error":"The saved course is missing or invalid."}
	if FileAccess.file_exists(target):
		return {"error":"A course with this ID already exists at the destination."}
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(target))
	if error != OK:
		return {"error":"Could not move the course. " + error_string(error)}
	if to == directory:
		custom[id] = data
	else:
		custom.erase(id)
	return {"id":id,"name":data.name}

func ids() -> Array:
	var extra := custom.keys()
	extra.sort()
	return shipped + extra

func display_name(id: String) -> String:
	if custom.has(id):return str(custom[id].name)
	return str(shipped_names.get(id,id.capitalize()))

func is_shipped(id: String) -> bool:
	return shipped.any(func(key: String) -> bool: return key.to_lower() == id.to_lower())

func course(id: String) -> Variant:
	if id in shipped:
		return RR_Catalog.read_json("res://data/tracks/%s.json" % id)
	if custom.has(id):
		return custom[id].duplicate(true)
	return null

func import_file(path: String) -> Dictionary:
	var data: Variant = read_course_file(path)
	if not data is Dictionary:
		return {"error":"Choose a Track Studio course export with schema 1."}
	return save_course(data)

func export_directory() -> String:
	return directory.path_join("exports")

func export_course(data: Dictionary) -> Dictionary:
	var error := validate(data)
	if not error.is_empty():
		return {"error":error}
	if is_shipped(data.id):
		return {"error":"Use a custom course ID before exporting."}
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(data,"",true,true))
	snapshot.revision = revision(snapshot)
	var basename := "%s_%s.json" % [snapshot.id,snapshot.revision]
	var path := export_directory().path_join(basename)
	if JSON.stringify(snapshot,"",true,true).to_utf8_buffer().size() > MAX_FILE_BYTES:
		return {"error":"This course is too large to import as JSON."}
	var result := RR_SaveStore.write(path,snapshot,Callable(),"") if read_course_file(path) != snapshot else OK
	return {"path":path} if result == OK else {"error":"Course export failed. " + error_string(result)}

func save_course(data: Dictionary, replace_revision: String = "") -> Dictionary:
	var error := validate(data)
	if not error.is_empty():
		return {"error":error}
	var id: String = data.id
	if is_shipped(id):
		return {"error":"Use a unique custom course ID. Shipped courses cannot be replaced."}
	data = JSON.parse_string(JSON.stringify(data, "", true, true))
	data.revision = revision(data)
	var destination := directory.path_join(id + ".json")
	if FileAccess.file_exists(archive_directory().path_join(id+".json")):
		return {"error":"This course ID is archived. Restore it or use a different ID."}
	var existing: Variant = read_course_file(destination)
	if FileAccess.file_exists(destination) and (not existing is Dictionary or (existing.get("revision") != data.revision and existing.get("revision") != replace_revision)):
		return {"error":"A course already uses this ID. Rename the draft in Track Studio and export again."}
	if not existing is Dictionary or existing.get("revision") != data.revision:
		var result := RR_SaveStore.write(destination, data)
		if result != OK:
			return {"error":"Course save failed: " + error_string(result)}
	custom[id] = data
	return {"id":id}

static func read_course_file(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_BYTES:
		return null
	return JSON.parse_string(file.get_as_text())

static func revision(data: Dictionary) -> String:
	var content := data.duplicate()
	content.erase("revision")
	return JSON.stringify(content, "", true, true).sha256_text().left(16)

static func number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= low and value <= high

static func integer(value: Variant, low: int, high: int) -> bool:
	return number(value, low, high) and float(value) == floorf(float(value))

static func point(value: Variant, limits: Vector2) -> bool:
	return value is Array and value.size() == 2 and number(value[0], 0.0, limits.x - 0.001) and number(value[1], 0.0, limits.y - 0.001)

func validate(data: Variant) -> String:
	if not data is Dictionary or data.get("schema") != 1:
		return "Choose a Track Studio course export with schema 1."
	var id: Variant = data.get("id")
	var title: Variant = data.get("name")
	if not id is String or id != id.to_lower() or not RR_SaveStore.safe_id(id) or not title is String or title.strip_edges().is_empty() or title.length() > 100:
		return "Use a lowercase course ID and a name of up to 100 characters."
	var size: Variant = data.get("size")
	if not size is Array or size.size() != 2 or not integer(size[0], 8, 256) or not integer(size[1], 8, 256):
		return "Course dimensions must be between 8 and 256 tiles per side."
	var bounds := Vector2(size[0], size[1]) * RR_Track.TILE
	if not data.get("closed") is bool or not number(data.get("width"), 48.0, 240.0) or data.get("surface") not in SURFACES or data.get("ground") not in SURFACES:
		return "Course topology, width or surface is invalid."
	if data.get("road_texture") not in ATLASES or data.get("ground_texture") not in ATLASES:
		return "Course uses an unknown terrain atlas."
	var route: Variant = data.get("points")
	if not route is Array or route.size() < (3 if data.closed else 2) or route.size() > 256:
		return "Course needs a valid centerline."
	var path := PackedVector2Array()
	for entry in route:
		if not point(entry, bounds):
			return "A centerline point is outside the course."
		path.append(RR_Catalog.vec(entry))
	var modes: Variant = data.get("modes")
	if not modes is Array or modes.is_empty() or modes.size() > 4:
		return "Course must declare compatible race modes."
	var allowed := ["circuit", "time_trial", "drift", "elimination"] if data.closed else ["rally", "drag"]
	for mode in modes:
		if mode not in allowed or (mode == "drag" and (path.size() != 2 or not number(data.get("length_px"), 2011.67, 2011.69))):
			return "A race mode is incompatible with this course."
	var defaults: Variant = data.get("defaults",{})
	if not defaults is Dictionary or (not defaults.is_empty() and (defaults.get("mode") not in modes or defaults.get("mood") not in ["day","sunset","night"] or not integer(defaults.get("laps"),1,99) or not number(defaults.get("wetness"),0.0,1.0))):
		return "Course defaults must specify an available mode, valid laps and weather."
	if defaults.get("weather_mode","fixed") not in WEATHER_MODES:
		return "Course defaults use an unknown weather mode."
	if data.closed:
		path.append(path[0])
	var total := 0.0
	for index in range(1, path.size()):
		var length := path[index-1].distance_to(path[index])
		if length < 1.0:
			return "Centerline has a zero-length segment."
		total += length
	if not number(data.get("length_px"), total - 0.05, total + 0.05):
		return "Course length does not match the centerline."
	var tiles: Variant = data.get("tiles")
	if not tiles is Array or tiles.is_empty() or tiles.size() > int(size[0]*size[1]):
		return "Course needs a bounded road tile layer."
	var road := {}
	for entry in tiles:
		if not entry is Array or entry.size() != 4 or not integer(entry[0],0,int(size[0])-1) or not integer(entry[1],0,int(size[1])-1) or not integer(entry[2],0,11) or not integer(entry[3],0,3):
			return "A road tile is outside the course or atlas."
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		if road.has(cell):
			return "Course contains duplicate road tiles."
		road[cell] = entry.slice(2)
	if not valid_road(road):
		return "Road tiles do not form one connected, correctly mapped layer."
	for i in range(1, path.size()):
		var steps := ceili(path[i-1].distance_to(path[i]) / (RR_Track.TILE * 0.5))
		for step in range(steps + 1):
			if not road_at(road, path[i-1].lerp(path[i], float(step) / steps)):
				return "Centerline leaves the paved route."
		for j in range(i+2, path.size()):
			if data.closed and i == 1 and j == path.size()-1:
				continue
			var closest := Geometry2D.get_closest_points_between_segments(path[i-1], path[i], path[j-1], path[j])
			if closest[0].distance_to(closest[1]) < float(data.width) * 0.65 and not RR_TrackStructures.crossing_covered(data, path[i-1], path[i], path[j-1], path[j]):
				return "Course has a crossing or shortcut between neighboring sections."
	var error := RR_TrackStructures.validate(data, bounds)
	if not error.is_empty():
		return error
	error = validate_gates(data, path, total, road, bounds)
	if not error.is_empty():
		return error
	return validate_details(data, path, road, bounds)

func valid_road(road: Dictionary) -> bool:
	var origin: Vector2i = road.keys()[0]
	var queue: Array[Vector2i] = [origin]
	var reached := {origin:true}
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for i in range(4):
			var adjacent: Vector2i = cell + CARDINAL[i]
			if road.has(adjacent):
				if not reached.has(adjacent):
					reached[adjacent] = true
					queue.append(adjacent)
		if atlas_cell(road, cell) != road[cell]:
			return false
	return queue.size() == road.size()

func atlas_cell(road: Dictionary, cell: Vector2i) -> Array:
	var mask := 0
	for i in range(4):
		if road.has(cell + CARDINAL[i]):
			mask |= 1 << i
	for i in range(4):
		if (mask & (1 << i)) and (mask & (1 << ((i+1)%4))) and road.has(cell + DIAGONAL[i]):
			mask |= 1 << (i+4)
	return assets.data.road_masks.get(str(mask), [])

static func road_at(road: Dictionary, position: Vector2) -> bool:
	return road.has(Vector2i((position / RR_Track.TILE).floor()))

static func sample(path: PackedVector2Array, distance: float) -> Array:
	for i in range(1, path.size()):
		var offset := path[i] - path[i-1]
		var length := offset.length()
		if distance <= length or i == path.size()-1:
			return [path[i-1] + offset.normalized() * clampf(distance, 0.0, length), offset.angle()]
		distance -= length
	return []

func validate_gates(data: Dictionary, path: PackedVector2Array, total: float, road: Dictionary, bounds: Vector2) -> String:
	var gates: Variant = data.get("gates")
	if not gates is Array or gates.size() < (4 if data.closed else 2) or gates.size() > 24:
		return "Course needs ordered start, sector and finish gates."
	var previous := -1.0
	for index in range(gates.size()):
		var gate: Variant = gates[index]
		if not gate is Dictionary or gate.get("id") != index or not point(gate.get("p"), bounds) or not number(gate.get("heading"), -PI-0.001, PI+0.001) or not number(gate.get("width"), 16.0, float(data.width)):
			return "Gate position, direction, or width is invalid."
		if not number(gate.get("distance"), previous + 1.0, total + 0.05):
			return "Gate distances must increase along the route."
		previous = float(gate.distance)
		var expected := sample(path, previous)
		var center := RR_Catalog.vec(gate.p)
		var heading := float(gate.heading)
		var directions := [expected[1], sample(path, previous - 0.05)[1], sample(path, previous + 0.05)[1]]
		if center.distance_to(expected[0]) > 0.1 or not directions.any(func(direction: float) -> bool: return absf(angle_difference(heading, direction)) <= 0.01):
			return "Gate is not aligned with its centerline segment."
		var edge := Vector2.from_angle(float(gate.heading)).orthogonal() * float(gate.width) * 0.5
		if not road_at(road, center) or not road_at(road, center + edge) or not road_at(road, center - edge):
			return "A gate extends off the road."
	if float(gates[0].distance) != 0.0 or (data.closed and previous >= total-0.05) or (not data.closed and absf(previous - total) > 0.05):
		return "Course gates must start at zero and end at the open route finish."
	return ""

func validate_details(data: Dictionary, path: PackedVector2Array, road: Dictionary, bounds: Vector2) -> String:
	var grid: Variant = data.get("grid")
	if not grid is Array or grid.is_empty() or grid.size() > 16:
		return "Course needs between 1 and 16 starting slots."
	var slots: Array[Vector2] = []
	var footprints: Array[PackedVector2Array] = []
	var half := Vector2.ZERO
	var start := RR_Catalog.vec(data.gates[0].p)
	var forward := Vector2.from_angle(float(data.gates[0].heading))
	for id: String in assets.ids():
		half = half.max(RR_Catalog.vec(assets.definition(id).size_px)*0.5)
	for slot in grid:
		if not slot is Dictionary or not point(slot.get("p"), bounds) or not number(slot.get("heading"), -PI-0.001, PI+0.001):
			return "A starting slot is invalid."
		var position := RR_Catalog.vec(slot.p)
		if not grid_behind_start(data.closed, path, position, start, forward):
			return "Starting slots must stage behind the starting gate."
		if not road_at(road, position) or slots.any(func(other: Vector2) -> bool: return other.distance_to(position) < 28.0):
			return "Starting slots are off-road or overlap."
		var footprint := PackedVector2Array()
		for corner in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]:
			var world: Vector2 = position + corner.rotated(float(slot.heading))
			if not road_at(road, world):
				return "Starting slots leave too little road for the largest car."
			footprint.append(world)
		for other in footprints:
			if not Geometry2D.intersect_polygons(footprint, other).is_empty():
				return "Starting vehicle footprints overlap."
		footprints.append(footprint)
		slots.append(position)
	var props: Variant = data.get("props", [])
	if not props is Array or props.size() > 4096:
		return "Course has too many props."
	for prop in props:
		if not prop is Dictionary or prop.get("kind") not in ["barrier", "tire"] or not point(prop.get("p"), bounds) or not number(prop.get("heading", 0), -TAU, TAU):
			return "A course prop is invalid."
		var prop_position := RR_Catalog.vec(prop.p)
		for i in range(slots.size()):
			var local := (prop_position-slots[i]).rotated(-float(grid[i].heading))
			var radius := 9.0 if prop.kind == "barrier" else 6.0
			var clearance := (local.abs()-half).max(Vector2.ZERO)
			if clearance.length_squared() <= radius*radius:
				return "A prop blocks a starting slot."
		if prop.kind == "barrier":
			if prop.get("variant","red") not in BARRIERS:return "A barrier uses an unknown palette variant."
			for i in range(1, path.size()):
				if prop_position.distance_to(Geometry2D.get_closest_point_to_segment(prop_position, path[i-1], path[i])) < 24.0:
					return "A barrier blocks the driving line."
			if slots.any(func(slot: Vector2) -> bool: return slot.distance_to(prop_position) < 32.0):
				return "A barrier blocks a starting slot."
	var paint: Variant = data.get("paint_cells", [])
	if not paint is Array or paint.size() > int(data.size[0]*data.size[1]):
		return "Course terrain paint exceeds map size."
	for cell in paint:
		if not cell is Array or cell.size() != 3 or not integer(cell[0], 0, int(data.size[0])-1) or not integer(cell[1], 0, int(data.size[1])-1) or cell[2] not in SURFACES:
			return "A terrain paint cell is invalid."
	for key in ["zones", "pits", "hazards"]:
		var areas: Variant = data.get(key, [])
		if not areas is Array or areas.size() > 32:
			return "Course has too many terrain or pit areas."
		for area in areas:
			if not area is Dictionary or not area.get("rect") is Array or area.rect.size() != 4:
				return "A terrain or pit area is invalid."
			var rect: Array = area.rect
			if not point(rect.slice(0,2), bounds) or not number(rect[2], 1.0, bounds.x-float(rect[0])) or not number(rect[3], 1.0, bounds.y-float(rect[1])):
				return "A terrain or pit area extends off the course."
			if key == "zones" and (area.get("texture") not in ATLASES or area.get("surface") not in SURFACES):
				return "A terrain zone uses unknown assets."
			if key == "zones" and (area.get("shape","rect") not in ["rect","patch"] or not area.get("road_only",false) is bool):
				return "A terrain zone shape is invalid."
			if key == "pits" and area.has("heading") and not number(area.heading,-PI,PI):
				return "Pit lane direction is invalid."
			if key == "hazards" and area.get("kind") not in HAZARDS:
				return "Choose oil or puddle for a hazard area."
			if key == "hazards":
				var hazard := Rect2(float(rect[0]),float(rect[1]),float(rect[2]),float(rect[3]))
				if slots.any(func(slot: Vector2)->bool:return hazard.has_point(slot)):
					return "A hazard overlaps a starting slot."
	return ""

static func grid_behind_start(closed: bool, path: PackedVector2Array, position: Vector2, start: Vector2, forward: Vector2) -> bool:
	if not closed:
		var along := (position-start).dot(forward)
		return along < -8.0 and along > -400.0
	var remaining := 0.0
	var nearest := INF
	var nearest_remaining := INF
	for i in range(path.size()-1,0,-1):
		var a := path[i-1]
		var b := path[i]
		var closest := Geometry2D.get_closest_point_to_segment(position,a,b)
		var distance := position.distance_squared_to(closest)
		if distance < nearest:
			nearest = distance
			nearest_remaining = remaining + closest.distance_to(b)
		remaining += a.distance_to(b)
	return nearest_remaining > 8.0 and nearest_remaining < 400.0
