extends Node2D
class_name RR_RoadMarkings
## Painted road furniture drawn from the route: a chequered start/finish line, grid boxes,
## red-and-white rumble kerbs on both sides of corners, white track-limit lines along
## circuit straights, a dashed centre line on open asphalt stages, and a worn verge
## where the grass meets the road.
##
## It also owns the racing line. Rubber is laid down along it as a race goes on
## (`rubber`, 0..1): the line darkens on screen and grips a little better, while the
## marbles thrown off it make the outside of the road slightly slippery. Rain washes
## the rubber away. `zone_at()` is a cell lookup so the grip query stays cheap.

const TILE := RR_Track.TILE
const KERB_RED := Color("d23a32")
const KERB_WHITE := Color("f2f0ea")
const PAINT := Color(0.93,0.94,0.9,0.78)
const LINE_CELL := 2
const NEAR_CELL := 1

var track: RR_Track
var verge := Node2D.new()
var rubber_layer := Node2D.new()
var half_width := 0.0
var racing_line := PackedVector2Array()
var line_cells: Dictionary = {}
var paved := false
var circuit := false
## 0..1, how much rubber is on the racing line. Drawn and felt.
var rubber := 0.0
var drawn_rubber := -1.0
var kerbs: Array[PackedVector2Array] = []
var limit_lines: Array[PackedVector2Array] = []
var centre_dashes: Array[PackedVector2Array] = []

func build(owner: RR_Track) -> void:
	track = owner
	half_width = float(track.spec.get("width",96))*0.5
	paved = str(track.spec.get("surface","")) == "asphalt"
	circuit = bool(track.spec.get("closed",false))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The worn verge sits on the ground layer, under the road tiles.
	verge.z_index = -3
	verge.z_as_relative = false
	verge.draw.connect(draw_verge)
	add_child(verge)
	rubber_layer.z_index = -1
	rubber_layer.z_as_relative = false
	rubber_layer.draw.connect(draw_rubber)
	add_child(rubber_layer)
	z_index = -1
	z_as_relative = false
	if track.points.size() < 2:return
	racing_line = compute_racing_line(track.points,circuit,half_width)
	rasterize_line()
	if paved:
		build_kerbs()
		if circuit:build_limit_lines()
		else:build_centre_dashes()
	queue_redraw()
	verge.queue_redraw()

## A racing line from the route: each corner's vertex pulled toward the inside by an amount
## that grows with how sharp it is, then smoothed so the line flows out to the edges.
static func compute_racing_line(route: PackedVector2Array, closed: bool, half: float) -> PackedVector2Array:
	var count := route.size()-(1 if closed else 0)
	if count < 2:return route.duplicate()
	var pulled := PackedVector2Array()
	for i in range(count):
		var p := route[i]
		if not closed and (i == 0 or i == count-1):
			pulled.append(p)
			continue
		var before := route[posmod(i-1,count)]
		var after := route[(i+1)%count]
		var a := (p-before).normalized()
		var b := (after-p).normalized()
		var turn := wrapf(b.angle()-a.angle(),-PI,PI)
		var inside := (Vector2(-a.y,a.x)+Vector2(-b.y,b.x)).normalized()
		if turn < 0.0:inside = -inside
		var amount := clampf(absf(turn)/1.2,0.0,1.0)*half*0.55
		pulled.append(p+inside*amount)
	# Densify then run Chaikin smoothing twice.
	var dense := PackedVector2Array()
	var segments := count if closed else count-1
	for i in range(segments):
		var a := pulled[i]
		var b := pulled[(i+1)%count]
		var steps := maxi(1,ceili(a.distance_to(b)/24.0))
		for s in range(steps):dense.append(a.lerp(b,float(s)/steps))
	if not closed:dense.append(pulled[count-1])
	for pass_index in range(2):
		var smooth := PackedVector2Array()
		var n := dense.size()
		if n < 3:break
		if not closed:smooth.append(dense[0])
		for i in range(n if closed else n-1):
			var a := dense[i]
			var b := dense[(i+1)%n]
			smooth.append(a.lerp(b,0.25))
			smooth.append(a.lerp(b,0.75))
		if not closed:smooth.append(dense[n-1])
		dense = smooth
	if closed and dense.size() > 0:dense.append(dense[0])
	return dense

func rasterize_line() -> void:
	line_cells.clear()
	for i in range(racing_line.size()-1):
		var a := racing_line[i]
		var b := racing_line[i+1]
		var steps := maxi(1,ceili(a.distance_to(b)/6.0))
		for s in range(steps+1):
			var p := a.lerp(b,float(s)/steps)
			var c := Vector2i(floori(p.x/TILE),floori(p.y/TILE))
			for dy in range(-2,3):
				for dx in range(-2,3):
					var cell := c+Vector2i(dx,dy)
					var value := LINE_CELL if absi(dx) <= 0 and absi(dy) <= 0 else NEAR_CELL
					if absi(dx) == 2 or absi(dy) == 2:value = NEAR_CELL
					if int(line_cells.get(cell,0)) < value:line_cells[cell] = value

func on_road(p: Vector2) -> bool:
	return track.road.has(Vector2i(floori(p.x/TILE),floori(p.y/TILE)))

## 2 on the racing line, 1 near it, 0 off it.
func zone_at(local: Vector2) -> int:
	return int(line_cells.get(Vector2i(floori(local.x/TILE),floori(local.y/TILE)),0))

## Grip multiplier from rubber on the line and marbles off it. 1.0 with no rubber.
func grip_at(local: Vector2) -> float:
	if rubber <= 0.0 or not paved:return 1.0
	var zone := zone_at(local)
	if zone == LINE_CELL:return 1.0+0.035*rubber
	if zone == NEAR_CELL:return 1.0
	return 1.0-0.03*rubber

func set_rubber(value: float) -> void:
	rubber = clampf(value,0.0,1.0)
	if absf(rubber-drawn_rubber) >= 0.04 or (rubber == 0.0 and drawn_rubber != 0.0):
		drawn_rubber = rubber
		rubber_layer.queue_redraw()

func segments() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in range(track.points.size()-1):
		var a := track.points[i]
		var b := track.points[i+1]
		if a.distance_to(b) < 1.0:continue
		var d := (b-a).normalized()
		rows.append({"a":a,"b":b,"dir":d,"right":Vector2(-d.y,d.x),"length":a.distance_to(b),"index":i})
	return rows

func corner_turn(index: int) -> float:
	var count := track.points.size()-(1 if circuit else 0)
	if not circuit and (index <= 0 or index >= count-1):return 0.0
	var p := track.points[posmod(index,count)]
	var a := (p-track.points[posmod(index-1,count)]).normalized()
	var b := (track.points[(index+1)%count]-p).normalized()
	return wrapf(b.angle()-a.angle(),-PI,PI)

## Rumble kerbs on both edges through each corner, longest on the outside of the exit.
func build_kerbs() -> void:
	var count := track.points.size()-(1 if circuit else 0)
	for i in range(count):
		var turn := corner_turn(i)
		if absf(turn) < 0.3:continue
		var p := track.points[i]
		var before := track.points[posmod(i-1,count)]
		var after := track.points[(i+1)%count]
		for pair in [[before,p,true],[p,after,false]]:
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			var incoming: bool = pair[2]
			var dir := (b-a).normalized()
			var side := Vector2(-dir.y,dir.x)
			var length := a.distance_to(b)
			var reach := minf(96.0,length*0.32)
			var start := b-dir*reach if incoming else a
			for sign: float in [-1.0,1.0]:
				var t := 0.0
				while t < reach-0.5:
					var u := minf(reach,t+8.0)
					# Kerbs hug the real tarmac edge. Where the road tiles spread wider or narrower
					# than the nominal width (corner fills, hairpins, junctions) a kerb would float
					# inside the lane or cut across it, so that stretch gets none.
					var centre := start+dir*(t+u)*0.5
					if edge_matches(centre,side*sign):
						var edge := side*sign*(half_width-3.0)
						var depth := side*sign*6.0
						var q0 := start+dir*t+edge
						var q1 := start+dir*u+edge
						kerbs.append(PackedVector2Array([q0-depth*0.5,q1-depth*0.5,q1+depth*0.5,q0+depth*0.5]))
					t = u

## Distance from a centre-line point to where the tarmac ends, probing outward.
func edge_distance(centre: Vector2, outward: Vector2) -> float:
	var limit := half_width+48.0
	var d := 0.0
	while d < limit:
		if not on_road(centre+outward*d):return d
		d += 2.0
	return limit

## True when the road edge on this side sits where the nominal width puts it, and no other
## stretch of road continues beyond it.
func edge_matches(centre: Vector2, outward: Vector2) -> bool:
	if not on_road(centre):return false
	var edge := edge_distance(centre,outward)
	# The kerb's outer edge sits 0..3 px inside the nominal edge, so the tarmac must reach it.
	if edge < half_width-1.0 or edge > half_width+10.0:return false
	for extra in [6.0,14.0,22.0]:
		if on_road(centre+outward*(edge+extra)):return false
	return true

## White lines a few pixels inside each edge of the straights.
func build_limit_lines() -> void:
	for seg in segments():
		if float(seg.length) < 120.0:continue
		var a: Vector2 = Vector2(seg.a)+Vector2(seg.dir)*40.0
		var b: Vector2 = Vector2(seg.b)-Vector2(seg.dir)*40.0
		var length := a.distance_to(b)
		for sign: float in [-1.0,1.0]:
			var edge: Vector2 = Vector2(seg.right)*sign*(half_width-9.0)
			var w: Vector2 = Vector2(seg.right)*1.0
			var t := 0.0
			while t < length:
				var u := minf(length,t+8.0)
				var p0: Vector2 = a+Vector2(seg.dir)*t+edge
				var p1: Vector2 = a+Vector2(seg.dir)*u+edge
				var centre: Vector2 = a+Vector2(seg.dir)*(t+u)*0.5
				if edge_matches(centre,Vector2(seg.right)*sign):
					limit_lines.append(PackedVector2Array([p0-w,p1-w,p1+w,p0+w]))
				t = u

func build_centre_dashes() -> void:
	for seg in segments():
		var t := 12.0
		while t < float(seg.length)-12.0:
			var a: Vector2 = Vector2(seg.a)+Vector2(seg.dir)*t
			var b: Vector2 = Vector2(seg.a)+Vector2(seg.dir)*minf(t+14.0,float(seg.length)-4.0)
			var w: Vector2 = Vector2(seg.right)*1.0
			centre_dashes.append(PackedVector2Array([a-w,b-w,b+w,a+w]))
			t += 32.0

func draw_verge() -> void:
	# Worn, darker grass along both shoulders of the road.
	if track.points.size() < 2:return
	var ground := str(track.spec.get("ground",""))
	if ground not in ["grass","dirt","sand"]:return
	var tint := Color(0.16,0.12,0.06,0.22) if ground == "grass" else Color(0.0,0.0,0.0,0.12)
	verge.draw_polyline(track.points,tint,half_width*2.0+18.0,true)
	verge.draw_polyline(track.points,Color(tint,tint.a*0.8),half_width*2.0+8.0,true)

func draw_rubber() -> void:
	if racing_line.size() < 2 or rubber <= 0.01 or not paved:return
	# Layered soft strokes read as a dark, polished groove.
	rubber_layer.draw_polyline(racing_line,Color(0.0,0.0,0.0,0.06*rubber),26.0,true)
	rubber_layer.draw_polyline(racing_line,Color(0.0,0.0,0.0,0.08*rubber),16.0,true)
	rubber_layer.draw_polyline(racing_line,Color(0.02,0.01,0.03,0.1*rubber),8.0,true)

## All paint is one prebuilt mesh: one draw call instead of one per kerb block and dash.
var paint_mesh: ArrayMesh
var mesh_points := PackedVector2Array()
var mesh_colors := PackedColorArray()

func _draw() -> void:
	if not paved:return
	if paint_mesh == null:build_paint_mesh()
	if paint_mesh != null:draw_mesh(paint_mesh,null)

func add_polygon(poly: PackedVector2Array, color: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(poly)
	for index in triangles:
		mesh_points.append(poly[index])
		mesh_colors.append(color)

func add_line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var side := (b-a).orthogonal().normalized()*width*0.5
	add_polygon(PackedVector2Array([a-side,b-side,b+side,a+side]),color)

func build_paint_mesh() -> void:
	mesh_points.clear()
	mesh_colors.clear()
	for index in range(kerbs.size()):
		add_polygon(kerbs[index],KERB_RED if index % 2 == 0 else KERB_WHITE)
	for line in limit_lines:add_polygon(line,PAINT)
	for dash in centre_dashes:add_polygon(dash,Color(0.98,0.86,0.36,0.75))
	add_start_line()
	add_grid_boxes()
	if mesh_points.is_empty():return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mesh_points
	arrays[Mesh.ARRAY_COLOR] = mesh_colors
	paint_mesh = ArrayMesh.new()
	paint_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

func add_start_line() -> void:
	var gates: Array = track.spec.get("gates",[])
	if gates.is_empty():return
	var g: Dictionary = gates[0]
	var center := RR_Catalog.vec(g.p)
	var forward := Vector2.from_angle(float(g.heading))
	var across := Vector2(-forward.y,forward.x)
	var width := minf(float(g.get("width",half_width*2.0)),half_width*2.0)
	var check := 4.0
	var columns := int(width/check)
	for row in range(3):
		for col in range(columns):
			var o := center+across*(-width*0.5+col*check)+forward*(row-1.5)*check
			var poly := PackedVector2Array([o,o+across*check,o+across*check+forward*check,o+forward*check])
			add_polygon(poly,Color(0.96,0.96,0.94,0.9) if (row+col) % 2 == 0 else Color(0.06,0.06,0.08,0.9))

func add_grid_boxes() -> void:
	for slot: Dictionary in track.spec.get("grid",[]):
		var p := RR_Catalog.vec(slot.p)
		var forward := Vector2.from_angle(float(slot.heading))
		var across := Vector2(-forward.y,forward.x)
		# A bracket open toward the rear: front bar plus two short side legs.
		var front := p+forward*14.0
		var w := 10.0
		add_line(front-across*(w+1.0),front+across*(w+1.0),PAINT,2.0)
		add_line(front-across*w,front-across*w-forward*8.0,PAINT,2.0)
		add_line(front+across*w,front+across*w-forward*8.0,PAINT,2.0)
