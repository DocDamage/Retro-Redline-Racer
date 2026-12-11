extends Node2D
class_name RR_PitLane
## The pit lane built by tools/track_author.py beside the start/finish straight (`spec.pit_lane`).
## The lane itself is road tiles; this node adds the pit wall (solid), the painted furniture and
## the rules: a speed limiter between the limit lines, and start/finish crossings inside the lane
## that count like crossings on the track.
##
## Layout, as at real circuits: the entry ramp leaves the track before the straight and the exit
## ramp blends back after it, each edged by a solid white blend line; a concrete pit wall
## separates the lane from the track; the lane has a fast lane on the wall side and a working
## lane on the garage side holding the service boxes; limit lines mark where the limiter starts
## and ends.

## 60 km/h, in m/s.
const SPEED_LIMIT := 16.7
const WALL_THICKNESS := 6.0
const PAINT := Color(0.95,0.95,0.92,0.85)
const BOX_PAINT := Color(0.98,0.82,0.22,0.85)

var track: RR_Track
var data: Dictionary
var start := Vector2.ZERO
var entry := Vector2.ZERO
var exit_point := Vector2.ZERO
var finish := Vector2.ZERO
var width := 56.0
var side := Vector2.UP
var forward := Vector2.RIGHT
var wall_a := Vector2.ZERO
var wall_b := Vector2.ZERO
var boxes := Vector2.ZERO
var paint_mesh: ArrayMesh

func build(owner: RR_Track, lane: Dictionary) -> void:
	track = owner
	data = lane
	start = RR_Catalog.vec(lane.start)
	entry = RR_Catalog.vec(lane.entry)
	exit_point = RR_Catalog.vec(lane.exit)
	finish = RR_Catalog.vec(lane.end)
	width = float(lane.width)
	side = RR_Catalog.vec(lane.side).normalized()
	forward = (exit_point-entry).normalized()
	wall_a = RR_Catalog.vec(lane.wall[0])
	wall_b = RR_Catalog.vec(lane.wall[1])
	boxes = RR_Catalog.vec(lane.boxes)
	z_index = -1
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_wall_body()
	queue_redraw()

func add_wall_body() -> void:
	var body := StaticBody2D.new()
	body.add_to_group("race_barriers")
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = (wall_a+wall_b)*0.5
	body.rotation = (wall_b-wall_a).angle()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(wall_a.distance_to(wall_b),WALL_THICKNESS)
	shape.shape = rect
	body.add_child(shape)
	add_child(body)
	# The wall stands above the cars' shadows but under the cars.
	var wall := Node2D.new()
	wall.z_index = 0
	wall.z_as_relative = false
	wall.draw.connect(draw_wall.bind(wall))
	add_child(wall)

## Distance along the straight from the lane's first end, and offset toward the garages.
func local(p: Vector2) -> Vector2:
	var d := p-entry
	return Vector2(d.dot(forward),d.dot(side))

## Distance from the track's centre line toward the garages.
func track_offset(p: Vector2) -> float:
	return (p-entry).dot(side)+float(data.offset)

## True anywhere on the lane or its ramps.
func contains(p: Vector2) -> bool:
	for pair: Array in [[start,entry],[entry,exit_point],[exit_point,finish]]:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,pair[0],pair[1])) <= width*0.5+2.0:
			return true
	return false

## True on lane tarmac that is not also the racing surface: where a start/finish crossing
## counts although it is outside the gate.
func off_track(p: Vector2) -> bool:
	return contains(p) and track_offset(p) > float(track.spec.width)*0.5+2.0

## True between the two limit lines, where the limiter holds the car to SPEED_LIMIT.
func limited(p: Vector2) -> bool:
	var q := local(p)
	return q.x >= 0.0 and q.x <= entry.distance_to(exit_point) and absf(q.y) <= width*0.5+2.0

func draw_wall(canvas: Node2D) -> void:
	var dir := (wall_b-wall_a).normalized()
	var across := Vector2(-dir.y,dir.x)*WALL_THICKNESS*0.5
	canvas.draw_colored_polygon(PackedVector2Array([wall_a-across+Vector2(2,3),wall_b-across+Vector2(2,3),wall_b+across+Vector2(2,3),wall_a+across+Vector2(2,3)]),Color(0,0,0,0.3))
	canvas.draw_colored_polygon(PackedVector2Array([wall_a-across,wall_b-across,wall_b+across,wall_a+across]),Color("9aa1a8"))
	# Lighter capping on top and short sponsor panels along the track face.
	canvas.draw_line(wall_a,wall_b,Color("c9ced3"),2.0)
	var length := wall_a.distance_to(wall_b)
	var t := 24.0
	var toward_track := -side*(WALL_THICKNESS*0.5-0.5)
	while t < length-24.0:
		var p := wall_a+dir*t+toward_track
		canvas.draw_line(p,p+dir*22.0,Color("d23a32") if int(t/48.0) % 2 == 0 else Color("2c6fb8"),1.0)
		t += 48.0

func _draw() -> void:
	if paint_mesh == null:build_paint_mesh()
	if paint_mesh != null:draw_mesh(paint_mesh,null)
	# Painted PIT and the limit at both ends of the lane, reading in the direction of travel.
	for end: Array in [[entry,forward],[exit_point,-forward]]:
		var at: Vector2 = end[0]+Vector2(end[1])*22.0
		draw_set_transform(at,Vector2(end[1]).angle()+PI*0.5,Vector2.ONE)
		RR_PixelFont.draw_centred(self,Vector2(0,-6),"PIT 60",1.0,Color(1,1,1,0.75))
		draw_set_transform(Vector2.ZERO)

var points := PackedVector2Array()
var colors := PackedColorArray()

func quad(a: Vector2, b: Vector2, thickness: float, color: Color) -> void:
	var n := (b-a).orthogonal().normalized()*thickness*0.5
	for p: Vector2 in [a-n,b-n,b+n,a-n,b+n,a+n]:
		points.append(p)
		colors.append(color)

func build_paint_mesh() -> void:
	points.clear()
	colors.clear()
	var half := width*0.5
	# Blend lines: solid white along the track side of each ramp, carried a little along the
	# track edge, which drivers must not cross when leaving the pits.
	for ramp: Array in [[start,entry,-1.0],[finish,exit_point,1.0]]:
		var a: Vector2 = ramp[0]
		var b: Vector2 = ramp[1]
		var dir := (b-a).normalized()
		var normal := Vector2(-dir.y,dir.x)
		if normal.dot(side) > 0.0:normal = -normal
		# Only where the ramp has left the track: the line never crosses the racing surface.
		var p0 := a+normal*(half-2.0)
		var p1 := b+normal*(half-2.0)
		var o0 := track_offset(p0)
		var o1 := track_offset(p1)
		var edge := float(track.spec.width)*0.5
		if o1 > edge and o1 > o0:
			p0 = p0.lerp(p1,clampf((edge-o0)/(o1-o0),0.0,1.0))
			quad(p0,p1,2.0,PAINT)
		# Garage-side edge of the ramp.
		quad(a-normal*(half-2.0),b-normal*(half-2.0),1.0,Color(PAINT,0.5))
	# Limit lines across the lane at both ends.
	for p: Vector2 in [entry,exit_point]:
		quad(p-side*(half-1.0),p+side*(half-1.0),3.0,PAINT)
	# Fast lane / working lane divider, dashed.
	var length := entry.distance_to(exit_point)
	var t := 8.0
	while t < length-8.0:
		var a := entry+forward*t
		quad(a,a+forward*minf(10.0,length-8.0-t),1.0,Color(PAINT,0.6))
		t += 20.0
	# Service boxes in the working lane, each with a yellow outline and a stop bar.
	var box_from := boxes.x
	var box_to := boxes.y
	var count := maxi(1,int((box_to-box_from)/44.0))
	var box_length := (box_to-box_from)/float(count)
	var inner := side*2.0
	var outer := side*(half-2.0)
	for k in range(count):
		# Box distances are measured along the lane from the entry limit line.
		var origin := entry+forward*(box_from+box_length*k)
		var b := origin+forward*(box_length-4.0)
		quad(origin+inner,b+inner,1.0,BOX_PAINT)
		quad(origin+outer,b+outer,1.0,BOX_PAINT)
		quad(origin+inner,origin+outer,1.0,BOX_PAINT)
		quad(b+inner,b+outer,1.0,BOX_PAINT)
		quad(origin+forward*(box_length*0.5-2.0)+side*4.0,origin+forward*(box_length*0.5-2.0)+side*(half-4.0),2.0,Color(PAINT,0.7))
	if points.is_empty():return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	paint_mesh = ArrayMesh.new()
	paint_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
