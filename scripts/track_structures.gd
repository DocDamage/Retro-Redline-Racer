extends Node2D
class_name RR_TrackStructures
## Bridges (raised decks with ramps at both ends) and jump ramps.
##
## A bridge runs along its heading. Cars that enter from either end climb onto the deck (level 1):
## they collide only with deck rails and other deck cars, and draw above the deck. Cars that reach
## the footprint from the side pass underneath (level 0) and are hidden by the deck. A jump ramp
## launches cars that cross its lip along its heading. Data lives in the course's "structures".

const KINDS := ["bridge","ramp"]
const MAX_STRUCTURES := 24
const DECK_Z := 1
const DECK_CAR_Z := 2
const GROUND_LAYERS := {"layer":2,"mask":3}
const DECK_LAYERS := {"layer":4,"mask":12}
const AIR_LAYERS := {"layer":16,"mask":1}
const RAIL_LAYER := 8
const DECK := Color("3b3e47")
const DECK_LINE := Color("c9c3a8")
const RAIL := Color("9aa3ad")
const RAIL_DARK := Color("59616b")
const RAMP := Color("4a4d55")
const CHEVRON := Color("f2c23a")

var bridges: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var deck_layer := Node2D.new()
var shadow_layer := Node2D.new()

static func bridge_shape(entry: Dictionary) -> Dictionary:
	var length := float(entry.get("length",320.0))
	var width := float(entry.get("width",112.0))
	var ramp := clampf(float(entry.get("ramp",96.0)),32.0,length*0.4)
	return {"center":RR_Catalog.vec(entry.p),"heading":float(entry.heading),"half":Vector2(length*0.5,width*0.5),"ramp":ramp}

static func ramp_shape(entry: Dictionary) -> Dictionary:
	return {"center":RR_Catalog.vec(entry.p),"heading":float(entry.heading),"half":Vector2(float(entry.get("length",40.0))*0.5,float(entry.get("width",72.0))*0.5),"lift":clampf(float(entry.get("lift",1.0)),0.3,1.6)}

static func to_shape_local(shape: Dictionary, point: Vector2) -> Vector2:
	return (point-shape.center).rotated(-float(shape.heading))

## Validation shared by shipped and custom courses. Returns an error message or "".
static func validate(data: Dictionary, bounds: Vector2) -> String:
	var entries: Variant = data.get("structures",[])
	if not entries is Array or entries.size() > MAX_STRUCTURES:
		return "Course has too many bridges or ramps."
	for entry in entries:
		if not entry is Dictionary or entry.get("kind") not in KINDS or not RR_TrackLibrary.point(entry.get("p"),bounds) or not RR_TrackLibrary.number(entry.get("heading"),-PI-0.01,PI+0.01):
			return "A bridge or ramp is invalid."
		if entry.kind == "bridge" and (not RR_TrackLibrary.number(entry.get("length",320.0),160.0,960.0) or not RR_TrackLibrary.number(entry.get("width",112.0),48.0,200.0) or not RR_TrackLibrary.number(entry.get("ramp",96.0),32.0,384.0)):
			return "A bridge has invalid dimensions."
		if entry.kind == "ramp" and (not RR_TrackLibrary.number(entry.get("length",40.0),16.0,96.0) or not RR_TrackLibrary.number(entry.get("width",72.0),24.0,200.0) or not RR_TrackLibrary.number(entry.get("lift",1.0),0.3,1.6)):
			return "A jump ramp has invalid dimensions."
	return ""

## A centerline crossing is allowed only under a bridge that carries one of the two sections
## along its axis while the other passes beneath its clear span roughly crosswise.
static func crossing_covered(data: Dictionary, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var closest := Geometry2D.get_closest_points_between_segments(a,b,c,d)
	var middle: Vector2 = (closest[0]+closest[1])*0.5
	for entry in data.get("structures",[]):
		if not entry is Dictionary or entry.get("kind") != "bridge":
			continue
		var shape := bridge_shape(entry)
		var local := to_shape_local(shape,middle)
		var span := float(shape.half.x)-float(shape.ramp)
		if absf(local.x) > span or absf(local.y) > float(shape.half.y):
			continue
		var axis := Vector2.from_angle(float(shape.heading))
		var first := absf((b-a).normalized().dot(axis))
		var second := absf((d-c).normalized().dot(axis))
		if (first > 0.94 and second < 0.5) or (second > 0.94 and first < 0.5):
			return true
	return false

func configure(data: Dictionary) -> void:
	z_index = 0
	shadow_layer.z_index = -1
	deck_layer.z_index = DECK_Z
	add_child(shadow_layer)
	add_child(deck_layer)
	shadow_layer.draw.connect(draw_shadows)
	deck_layer.draw.connect(draw_decks)
	for entry in data.get("structures",[]):
		if entry.get("kind") == "bridge":
			var shape := bridge_shape(entry)
			bridges.append(shape)
			add_bridge_bodies(shape)
		elif entry.get("kind") == "ramp":
			ramps.append(ramp_shape(entry))
	shadow_layer.queue_redraw()
	deck_layer.queue_redraw()

func add_bridge_bodies(shape: Dictionary) -> void:
	var half: Vector2 = shape.half
	var span := half.x-float(shape.ramp)
	# Deck rails along both sides stop deck cars from falling off; only deck cars collide with them.
	for side: float in [-1.0,1.0]:
		add_wall(shape,Vector2(0,side*(half.y+2.0)),Vector2(half.x*2.0,4.0),RAIL_LAYER)
	# Ramp embankments are solid for traffic at ground level; the clear span leaves room underneath.
	for end: float in [-1.0,1.0]:
		var middle: float = end*(span+float(shape.ramp)*0.5)
		for side: float in [-1.0,1.0]:
			add_wall(shape,Vector2(middle,side*(half.y+2.0)),Vector2(float(shape.ramp),4.0),1)
		for side: float in [-1.0,1.0]:
			add_wall(shape,Vector2(end*span,side*(half.y-3.0)),Vector2(6.0,6.0),1)

func add_wall(shape: Dictionary, offset: Vector2, size: Vector2, layer: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = shape.center+offset.rotated(float(shape.heading))
	body.rotation = float(shape.heading)
	var collider := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.add_to_group("bridge_walls")
	add_child(body)

## Index of the bridge whose footprint contains the point, or -1.
func bridge_at(point: Vector2) -> int:
	for index in range(bridges.size()):
		var local := to_shape_local(bridges[index],point)
		if absf(local.x) <= float(bridges[index].half.x) and absf(local.y) <= float(bridges[index].half.y):
			return index
	return -1

## Level after moving from before to after: decks are joined only through their ends.
func next_level(level: int, before: Vector2, after: Vector2) -> int:
	var index := bridge_at(after)
	if index < 0:
		return 0
	if level == 1:
		return 1
	if bridge_at(before) == index:
		return 0
	var local := to_shape_local(bridges[index],before)
	var half: Vector2 = bridges[index].half
	return 1 if absf(local.x) >= half.x-2.0 and absf(local.y) < half.y else 0

## Level for a car placed at a point facing a heading (spawns, resets and replays).
func level_for(point: Vector2, heading: float) -> int:
	var index := bridge_at(point)
	if index < 0:
		return 0
	return 1 if absf(Vector2.from_angle(heading).dot(Vector2.from_angle(float(bridges[index].heading)))) > 0.7 else 0

## Seconds of airtime when the move crosses a ramp lip along its heading at speed; 0 otherwise.
func launch_time(before: Vector2, after: Vector2, speed: float) -> float:
	for shape in ramps:
		var a := to_shape_local(shape,before)
		var b := to_shape_local(shape,after)
		var lip := float(shape.half.x)
		if a.x < lip and b.x >= lip and b.x > a.x and absf(b.y) <= float(shape.half.y) and speed > 8.0:
			return clampf(speed*0.03*float(shape.lift),0.25,1.3)
	return 0.0

func draw_shadows() -> void:
	for shape in bridges:
		var span := float(shape.half.x)-float(shape.ramp)
		draw_box(shadow_layer,shape,Vector2(8,10),Vector2(span,float(shape.half.y)),Color(0,0,0,0.28))
	for shape in ramps:
		draw_box(shadow_layer,shape,Vector2.ZERO,shape.half,RAMP)
		var half: Vector2 = shape.half
		# Two chevrons point the way over the lip.
		for row in range(2):
			var tip := -half.x*0.15+row*half.x*0.8
			for side: float in [-1.0,1.0]:
				var arm := PackedVector2Array([Vector2(tip,0),Vector2(tip-half.x*0.55,side*half.y*0.7),Vector2(tip-half.x*0.95,side*half.y*0.7),Vector2(tip-half.x*0.4,0)])
				shadow_layer.draw_colored_polygon(transform_points(shape,arm),CHEVRON)
		shadow_layer.draw_line(shape.center+Vector2(half.x,-half.y).rotated(float(shape.heading)),shape.center+Vector2(half.x,half.y).rotated(float(shape.heading)),Color.WHITE,2.0)

func draw_decks() -> void:
	for shape in bridges:
		var half: Vector2 = shape.half
		var span := half.x-float(shape.ramp)
		draw_box(deck_layer,shape,Vector2.ZERO,half,DECK)
		for end: float in [-1.0,1.0]:
			# Ramps darken toward the ground so the slope reads at a glance.
			for step in range(4):
				var inner := span+float(shape.ramp)*step/4.0
				var size := Vector2(float(shape.ramp)/8.0,half.y)
				var offset := Vector2(end*(inner+size.x),0)
				draw_box(deck_layer,shape,offset,size,DECK.darkened(0.08*(step+1)))
		var dash := 0.0
		while dash < half.x*2.0-16.0:
			draw_box(deck_layer,shape,Vector2(-half.x+dash+12.0,0),Vector2(6,1.5),DECK_LINE)
			dash += 28.0
		for side: float in [-1.0,1.0]:
			draw_box(deck_layer,shape,Vector2(0,side*(half.y+2.0)),Vector2(half.x,2.5),RAIL)
			draw_box(deck_layer,shape,Vector2(0,side*(half.y+4.0)),Vector2(half.x,1.0),RAIL_DARK)

func draw_box(canvas: CanvasItem, shape: Dictionary, offset: Vector2, half: Vector2, color: Color) -> void:
	var corners := PackedVector2Array([offset-half,offset+Vector2(half.x,-half.y),offset+half,offset+Vector2(-half.x,half.y)])
	canvas.draw_colored_polygon(transform_points(shape,corners),color)

func transform_points(shape: Dictionary, points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(shape.center+point.rotated(float(shape.heading)))
	return out
