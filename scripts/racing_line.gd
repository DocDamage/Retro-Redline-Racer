extends RefCounted
class_name RR_RacingLine
## The line the AI drives: a lateral offset from the route centreline at every STEP px
## of route distance. It starts on the centreline and is relaxed toward the midpoint of
## its neighbours, clamped inside the road. That converges on a short, smooth path that
## runs wide on entry, clips the apex and drifts back out on exit.
##
## Lookups are array indexes, so the AI can sample it many times a frame. Distances are
## route distances (`s`), the same coordinate `RR_Track.sample` and `project` use.

const STEP := 16.0
const ITERATIONS := 240
## Room left between the line and the road edge, in px.
const EDGE_MARGIN := 14.0
## Room left inside each checkpoint gate's half-width, in px.
const GATE_MARGIN := 16.0

var closed := false
var route_length := 0.0
var offsets := PackedFloat32Array()
var centre := PackedVector2Array()
var normals := PackedVector2Array()
var points := PackedVector2Array()
var limit := 0.0
## Usable half-width at each sample: the nominal limit, less where the road narrows.
var room := PackedFloat32Array()

func build(track: RR_Track) -> void:
	closed = bool(track.spec.get("closed",false))
	route_length = track.route_length
	limit = maxf(0.0,float(track.spec.get("width",96))*0.5-EDGE_MARGIN)
	var count := maxi(2,ceili(route_length/STEP)+(0 if closed else 1))
	centre.resize(count)
	normals.resize(count)
	offsets.resize(count)
	for i in range(count):
		var s := minf(i*STEP,route_length)
		var here: Dictionary = track.sample(s)
		centre[i] = here.p
		offsets[i] = 0.0
	# Normals from the neighbouring samples, so they turn smoothly through route vertices.
	for i in range(count):
		var before := centre[posmod(i-1,count)] if closed or i > 0 else centre[i]
		var after := centre[(i+1)%count] if closed or i < count-1 else centre[i]
		var tangent := (after-before).normalized()
		if tangent == Vector2.ZERO:tangent = Vector2.RIGHT
		normals[i] = Vector2(-tangent.y,tangent.x)
	relax(track)
	points.resize(count)
	for i in range(count):
		points[i] = centre[i]+normals[i]*offsets[i]

## Laplacian relaxation of the offsets, kept inside the road. Bridges and hazards keep the
## full width; pits and narrow spots are handled by the road check below.
func relax(track: RR_Track) -> void:
	var count := offsets.size()
	room.resize(count)
	for i in range(count):
		room[i] = limit
		# Shrink the band where the painted road is narrower than the nominal width.
		for side: float in [1.0,-1.0]:
			var probe := limit
			while probe > 0.0 and not track.road.has(cell(centre[i]+normals[i]*side*(probe+EDGE_MARGIN*0.5))):
				probe -= 8.0
			room[i] = minf(room[i],maxf(0.0,probe))
		# Narrow toward each gate, so the line and any passing lane cross it well inside.
		for gate: Dictionary in track.spec.get("gates",[]):
			var gap := i*STEP-float(gate.distance)
			if closed:gap = wrapf(gap,-route_length*0.5,route_length*0.5)
			var near := 1.0-smoothstep(30.0,100.0,absf(gap))
			if near > 0.0:
				room[i] = lerpf(room[i],minf(room[i],maxf(0.0,float(gate.width)*0.5-GATE_MARGIN)),near)
	for _pass in range(ITERATIONS):
		for i in range(count):
			if not closed and (i == 0 or i == count-1):
				continue
			var a := centre[posmod(i-1,count)]+normals[posmod(i-1,count)]*offsets[posmod(i-1,count)]
			var b := centre[(i+1)%count]+normals[(i+1)%count]*offsets[(i+1)%count]
			var wanted := ((a+b)*0.5-centre[i]).dot(normals[i])
			offsets[i] = clampf(lerpf(offsets[i],wanted,0.5),-room[i],room[i])

static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x/RR_Track.TILE),floori(p.y/RR_Track.TILE))

func index_for(s: float) -> float:
	if closed:
		s = fposmod(s,route_length)
	else:
		s = clampf(s,0.0,route_length)
	return s/STEP

func point_at(s: float) -> Vector2:
	var f := index_for(s)
	var count := points.size()
	var i := floori(f)
	var j := (i+1)%count if closed else mini(i+1,count-1)
	return points[mini(i,count-1)].lerp(points[j],f-float(i))

func offset_at(s: float) -> float:
	var f := index_for(s)
	var count := offsets.size()
	var i := floori(f)
	var j := (i+1)%count if closed else mini(i+1,count-1)
	return lerpf(offsets[mini(i,count-1)],offsets[j],f-float(i))

func normal_at(s: float) -> Vector2:
	return normals[mini(roundi(index_for(s)),normals.size()-1) % normals.size()]

## Direction of travel along the line at route distance s.
func heading_at(s: float) -> float:
	return (point_at(s+STEP)-point_at(s-STEP)).angle()

## Turn of the line, in radians per metre, averaged over a window of `span` px.
func curvature(s: float, span: float = 75.0) -> float:
	var turn := absf(wrapf(heading_at(s+span*0.5)-heading_at(s-span*0.5),-PI,PI))
	return turn/(span/RR_VehicleModel.PPM)

## Usable half-width at route distance s.
func room_at(s: float) -> float:
	return room[mini(roundi(index_for(s)),room.size()-1) % room.size()]

## Route centreline at route distance s.
func centre_at(s: float) -> Vector2:
	return point_at(s)-normal_at(s)*offset_at(s)

## Where a world point sits relative to the route, starting from a nearby route distance:
## {"s": route distance, "offset": px from the centreline along the normal}.
func locate(p: Vector2, near_s: float) -> Dictionary:
	var s := near_s
	for _i in range(2):
		var tangent := normal_at(s).orthogonal()
		s += (p-centre_at(s)).dot(tangent)
	return {"s":s,"offset":(p-centre_at(s)).dot(normal_at(s))}
