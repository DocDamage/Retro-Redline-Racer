extends RefCounted
class_name RR_TrackBuilder

const ROAD_TEXTURES := {"asphalt":"race_track_1", "dirt":"race_track_3", "sand":"sand_clean", "grass":"grass", "snow":"snow_road", "ice":"ice"}
const GROUND_TEXTURES := {"asphalt":"race_track_2", "dirt":"dirt_1", "sand":"sand", "grass":"grass", "snow":"snow", "ice":"ice"}

var library: RR_TrackLibrary

func _init(courses: RR_TrackLibrary) -> void:
	library = courses

func build(author: Dictionary) -> Dictionary:
	var size: Variant = author.get("size")
	if not size is Array or size.size() != 2 or not RR_TrackLibrary.integer(size[0],8,256) or not RR_TrackLibrary.integer(size[1],8,256):
		return {"error":"Course dimensions must be 8–256 tiles."}
	var tiles_size := Vector2i(int(size[0]), int(size[1]))
	var bounds := Vector2(tiles_size * RR_Track.TILE)
	var points: Variant = author.get("points")
	var closed: bool = author.get("closed", true) == true
	var width: Variant = author.get("road_width")
	if not RR_TrackLibrary.number(width,48,240) or not points is Array or points.size() < (3 if closed else 2) or points.size() > 256:
		return {"error":"Add enough route points and set a road width of 48–240 px."}
	var path := PackedVector2Array()
	var margin := float(width) * 0.5 + RR_Track.TILE
	for point in points:
		if not RR_TrackLibrary.point(point, bounds) or point[0] < margin or point[1] < margin or point[0] > bounds.x-margin or point[1] > bounds.y-margin:
			return {"error":"Leave room for the full road around each route point."}
		path.append(RR_Catalog.vec(point))
	if closed:
		path.append(path[0])
	var total := 0.0
	var road := {}
	for index in range(1, path.size()):
		var length := path[index-1].distance_to(path[index])
		if length < 1.0:
			return {"error":"Separate overlapping route points."}
		total += length
		add_segment(road, tiles_size, path[index-1], path[index], float(width)*0.5)
	var count: Variant = author.get("grid_count", 8)
	if not RR_TrackLibrary.integer(count, 1, 16) or (closed and total <= 32 + (int(count)-1)/2 * 38):
		return {"error":"Choose 1–16 grid slots and leave room behind the starting gate."}
	var grid := []
	var first_direction := (path[1]-path[0]).normalized()
	var last_direction := (path[-1]-path[-2]).normalized()
	if not closed:
		add_segment(road, tiles_size, path[0]-first_direction*(50+floori(float(count)/2.0)*38), path[0], float(width)*0.5)
		add_segment(road, tiles_size, path[-1], path[-1]+last_direction*64.0, float(width)*0.5)
	for i in range(int(count)):
		var back := 32 + floori(i/2.0)*38
		var route_sample := RR_TrackLibrary.sample(path,total-back) if closed else [path[0]-first_direction*back, first_direction.angle()]
		var heading: float = route_sample[1]
		var across := Vector2(-sin(heading), cos(heading))
		var position: Vector2 = route_sample[0] + across * (20.0 if i % 2 else -20.0)
		grid.append({"p":[position.x,position.y],"heading":heading})
	var manual_grid: Variant = author.get("manual_grid", {})
	if not manual_grid is Dictionary:
		return {"error":"Manual grid settings are invalid."}
	for key in manual_grid:
		if not str(key).is_valid_int() or int(key) < 0 or int(key) >= grid.size() or not manual_grid[key] is Dictionary:
			return {"error":"A manual grid slot exceeds the configured slot count."}
		grid[int(key)] = manual_grid[key].duplicate(true)
	var gates := []
	var gate_count := clampi(floori(total/140.0) + int(not closed),4 if closed else 2,24)
	var settings: Variant = author.get("manual_gates", [])
	if not settings is Array or settings.size() > 24:
		return {"error":"Manual gate settings are invalid."}
	if settings.is_empty():
		settings = []
		for i in range(gate_count):
			settings.append({"fraction":float(i)/(gate_count if closed else gate_count-1),"width":float(width)*0.84})
	for i in range(settings.size()):
		var setting: Variant = settings[i]
		if not setting is Dictionary or not RR_TrackLibrary.number(setting.get("fraction"),0,1) or not RR_TrackLibrary.number(setting.get("width"),16,width):
			return {"error":"Gate width and route position must be valid."}
		var distance := total * float(setting.fraction)
		var route_sample := RR_TrackLibrary.sample(path, distance)
		var position: Vector2 = route_sample[0]
		gates.append({"id":i,"p":[position.x,position.y],"heading":route_sample[1],"width":setting.width,"distance":distance})
	var road_edits: Variant = author.get("road_edits",[])
	if not road_edits is Array or road_edits.size() > tiles_size.x*tiles_size.y:
		return {"error":"Road brush overrides exceed the course bounds."}
	for edit in road_edits:
		if not edit is Array or edit.size() != 3 or not RR_TrackLibrary.integer(edit[0],0,tiles_size.x-1) or not RR_TrackLibrary.integer(edit[1],0,tiles_size.y-1) or not edit[2] is bool:
			return {"error":"Invalid road brush cell."}
		var cell := Vector2i(int(edit[0]),int(edit[1]))
		if edit[2]:road[cell] = true
		else:road.erase(cell)
	var coordinates := road.keys()
	coordinates.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	var tiles := []
	for cell: Vector2i in coordinates:
		tiles.append([cell.x,cell.y]+library.atlas_cell(road,cell))
	var surface: Variant = author.get("surface","asphalt")
	var ground: Variant = author.get("ground","grass")
	if not ROAD_TEXTURES.has(surface) or not GROUND_TEXTURES.has(ground):
		return {"error":"Unknown road or terrain surface."}
	var props := []
	for barrier in author.get("barriers", []):
		if not barrier is Array or barrier.size() not in [3,4]:
			return {"error":"Invalid barrier."}
		props.append({"kind":"barrier","p":barrier.slice(0,2),"heading":barrier[2],"variant":barrier[3] if barrier.size()==4 else "red"})
	for tire in author.get("tires", []):
		props.append({"kind":"tire","p":tire})
	var course := {"schema":1,"id":author.get("id"),"name":author.get("name"),"size":size,"closed":closed,
		"width":width,"surface":surface,"ground":ground,"road_texture":author.get("road_texture", ROAD_TEXTURES[surface]),
		"ground_texture":author.get("ground_texture",GROUND_TEXTURES[ground]),"points":points,"length_px":total,
		"gates":gates,"grid":grid,"tiles":tiles,"props":props,"paint_cells":author.get("paint_cells",[]),
		"modes":author.get("modes",["circuit","time_trial","drift","elimination"] if closed else ["rally"]),
		"pits":author.get("pits",[]),"zones":author.get("zones",[]),"hazards":author.get("hazards",[]),"defaults":author.get("defaults",{}),"author_spec":author.duplicate(true)}
	if not author.get("structures",[]).is_empty():
		course.structures = author.structures.duplicate(true)
	var error := library.validate(course)
	if not error.is_empty():
		return {"error":error}
	course.revision = RR_TrackLibrary.revision(course)
	return {"course":course}

static func nearest_route(author: Dictionary, position: Vector2) -> Dictionary:
	var path: Array = author.points.duplicate()
	if author.closed and not path.is_empty():
		path.append(path[0])
	var total := 0.0
	var best := INF
	var result := {"distance":0.0,"heading":0.0,"fraction":0.0}
	for i in range(1,path.size()):
		var a := RR_Catalog.vec(path[i-1])
		var b := RR_Catalog.vec(path[i])
		var segment := b-a
		if segment.is_zero_approx():
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(position,a,b)
		var error := position.distance_squared_to(nearest)
		if error < best:
			best = error
			result.distance = total + a.distance_to(nearest)
			result.heading = segment.angle()
		total += segment.length()
	if total > 0.0:
		result.fraction = float(result.distance)/total
	return result

static func add_segment(road: Dictionary, size: Vector2i, a: Vector2, b: Vector2, radius: float) -> void:
	var low := Vector2i(((a.min(b)-Vector2.ONE*radius)/RR_Track.TILE).floor()).max(Vector2i.ZERO)
	var high := Vector2i(((a.max(b)+Vector2.ONE*radius)/RR_Track.TILE).ceil()).min(size-Vector2i.ONE)
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var center := Vector2(x+0.5,y+0.5)*RR_Track.TILE
			if center.distance_squared_to(Geometry2D.get_closest_point_to_segment(center,a,b)) <= radius*radius:
				road[Vector2i(x,y)] = true
