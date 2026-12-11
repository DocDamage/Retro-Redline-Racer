extends Node2D
class_name RR_TrackScenery
## Dresses a course the way real venues are dressed, from its route geometry.
##
## Circuits get a pit building and grandstands on the start straight, an overhead start gantry,
## gravel traps and tire walls outside the corners, brake marker boards, marshal posts, sponsor
## boards along the straights, light and camera towers, and trees behind. Rally stages get hay
## bales and spectators at the corners and forest close to the road; desert courses get rocks and
## cacti; winter courses get snowbanks and snowy pines. Placement is deterministic per course, keeps
## clear of the road, starting grid, pits, hazards and bridges, and only solid props well off the
## road collide. Courses can set "scenery" to "none", "circuit", "rally", "desert" or "winter".
## The props are drawn by tools/make_props.py with Aseprite.

const PROP_PATH := "res://assets/generated/props/"
const THEMES := ["none","circuit","rally","desert","winter"]
const TILE := RR_Track.TILE
const SHADOW := Color(0,0,0,0.28)
const KERB_ROADS := ["race_track_2","winter_road"]

var track: RR_Track
var theme := "none"
var rng := RandomNumberGenerator.new()
var blocked: Dictionary = {}
var gravel: Dictionary = {}
var half_width := 0.0
var shadows := Node2D.new()
var props := Node2D.new()
var overhead := Node2D.new()
var ground_marks := Node2D.new()
var kerbs: Array[PackedVector2Array] = []
var placed: Array[Dictionary] = []
var gravel_texture: Texture2D

static func theme_for(data: Dictionary) -> String:
	var requested := str(data.get("scenery",""))
	if requested in THEMES:return requested
	var surfaces := [str(data.get("surface","")),str(data.get("ground",""))]
	if "snow" in surfaces or "ice" in surfaces:return "winter"
	if data.get("ground") == "sand" or data.get("surface") == "sand":return "desert"
	if not bool(data.get("closed",true)) and data.get("surface") == "asphalt" and data.get("points",[]).size() == 2:return "circuit"
	if data.get("surface") != "asphalt" or not bool(data.get("closed",true)):return "rally"
	return "circuit"

func dress(owner: RR_Track) -> void:
	track = owner
	theme = theme_for(track.spec)
	if theme == "none" or track.points.size() < 2:return
	rng.seed = hash(str(track.spec.get("id","course")))
	half_width = float(track.spec.width)*0.5
	z_index = 1
	ground_marks.z_index = -3
	shadows.z_index = -2
	overhead.z_index = 2
	for node in [ground_marks,shadows,props,overhead]:add_child(node)
	ground_marks.draw.connect(draw_ground)
	gravel_texture = texture("gravel")
	block_reserved()
	match theme:
		"circuit":dress_circuit()
		"rally":dress_rally()
		"desert":dress_desert()
		"winter":dress_winter()
	ground_marks.queue_redraw()

## Gravel traps behave as loose gravel (sand grip and drag) under the tires.
func surface_at(q: Vector2) -> String:
	return "sand" if gravel.has(Vector2i(floori(q.x/TILE),floori(q.y/TILE))) else ""

func texture(name: String) -> Texture2D:
	var path := PROP_PATH+name+".png"
	return load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null

# --- Space bookkeeping -------------------------------------------------------------------------

func block_reserved() -> void:
	for slot: Dictionary in track.spec.grid:
		block_rect(Rect2(RR_Catalog.vec(slot.p)-Vector2(24,24),Vector2(48,48)))
	for key in ["pits","hazards","zones"]:
		for area: Dictionary in track.spec.get(key,[]):
			var r: Array = area.rect
			if key == "zones":continue
			block_rect(Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3])).grow(16))
	for shape in track.structures.bridges + track.structures.ramps:
		var reach := maxf(float(shape.half.x),float(shape.half.y))+48.0
		block_rect(Rect2(Vector2(shape.center)-Vector2(reach,reach),Vector2(reach,reach)*2.0))
	for prop: Dictionary in track.spec.get("props",[]):
		block_rect(Rect2(RR_Catalog.vec(prop.p)-Vector2(12,12),Vector2(24,24)))
	if track.pit_lane != null:
		# The strip between the track and the pit lane belongs to the pit wall.
		var lane := track.pit_lane
		var t := 0.0
		var length := lane.wall_a.distance_to(lane.wall_b)
		while t <= length:
			block_rect(Rect2(lane.wall_a.lerp(lane.wall_b,t/maxf(length,1.0))-Vector2(16,16),Vector2(32,32)))
			t += 16.0
	for cell in track.painted:blocked[cell] = true
	for zone: Dictionary in track.zones:
		for cell in zone.cells:blocked[cell] = true

func block_rect(rect: Rect2) -> void:
	for y in range(floori(rect.position.y/TILE),ceili(rect.end.y/TILE)):
		for x in range(floori(rect.position.x/TILE),ceili(rect.end.x/TILE)):
			blocked[Vector2i(x,y)] = true

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < int(track.spec.size[0]) and cell.y < int(track.spec.size[1])

## True when a rectangle (expanded by a clearance in pixels) is off the road and unclaimed.
func fits(rect: Rect2, clearance: float) -> bool:
	var area := rect.grow(clearance)
	for y in range(floori(area.position.y/TILE),ceili(area.end.y/TILE)):
		for x in range(floori(area.position.x/TILE),ceili(area.end.x/TILE)):
			var cell := Vector2i(x,y)
			if not in_bounds(cell) or track.road.has(cell) or gravel.has(cell):return false
	for y in range(floori(rect.position.y/TILE),ceili(rect.end.y/TILE)):
		for x in range(floori(rect.position.x/TILE),ceili(rect.end.x/TILE)):
			if blocked.has(Vector2i(x,y)):return false
	return true

func route_distance(p: Vector2) -> float:
	var best := INF
	for i in range(track.points.size()-1):
		best = minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,track.points[i],track.points[i+1])))
	return best

# --- Placement ---------------------------------------------------------------------------------

## Places one prop centred at a point. Solid props get a static body on the wall layer.
func place(name: String, center: Vector2, angle: float, solid: bool, clearance: float = 0.0, high: bool = false) -> bool:
	var tex := texture(name)
	if tex == null:return false
	center = center.round()
	var size := tex.get_size()
	var bounds := Rect2(center-size*0.5,size)
	var turned := Transform2D(angle,center)*Rect2(-size*0.5,size)
	if not fits(turned,clearance):return false
	block_rect(turned)
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = center
	sprite.rotation = angle
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	(overhead if high else props).add_child(sprite)
	var shade := Sprite2D.new()
	shade.texture = tex
	shade.position = center+Vector2(2,3)*(2.0 if high else 1.0)
	shade.rotation = angle
	shade.modulate = SHADOW
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadows.add_child(shade)
	if solid:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.rotation = angle
		body.add_to_group("scenery")
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = (size-Vector2(2,2))*0.85
		shape.shape = box
		body.add_child(shape)
		var occluder := LightOccluder2D.new()
		occluder.occluder = OccluderPolygon2D.new()
		var h := box.size*0.5
		occluder.occluder.polygon = PackedVector2Array([-h,Vector2(h.x,-h.y),h,Vector2(-h.x,h.y)])
		body.add_child(occluder)
		add_child(body)
	placed.append({"name":name,"p":center,"solid":solid,"bounds":bounds})
	return true

## Tries a prop at points stepped along a line and then further back, keeping the first that fits.
func place_near(name: String, origin: Vector2, along_dir: Vector2, back: Vector2, angle: float, solid: bool) -> bool:
	for depth in [0.0,24.0,48.0,80.0]:
		for shift in [0.0,60.0,-60.0,120.0,-120.0,180.0,-180.0]:
			if place(name,origin+along_dir*shift+back*depth,angle,solid,6.0):return true
	return false

## Rotation so a sprite's bottom edge (its front) faces a direction; near-axis angles snap square.
static func facing(direction: Vector2) -> float:
	var angle := direction.angle()-PI*0.5
	var snapped := snappedf(angle,PI*0.5)
	return snapped if absf(wrapf(angle-snapped,-PI,PI)) < 0.21 else angle

static func along(direction: Vector2) -> float:
	var angle := direction.angle()
	var snapped := snappedf(angle,PI*0.5)
	return snapped if absf(wrapf(angle-snapped,-PI,PI)) < 0.21 else angle

func segments() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in range(track.points.size()-1):
		var a := track.points[i]
		var b := track.points[i+1]
		var d := (b-a).normalized()
		rows.append({"a":a,"b":b,"dir":d,"right":Vector2(-d.y,d.x),"length":a.distance_to(b)})
	return rows

## Corners: route vertices with their turn and the side the corner's outside is on.
func corners() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var segs := segments()
	var closed := bool(track.spec.closed)
	for i in range(segs.size()):
		if i == 0 and not closed:continue
		var before: Dictionary = segs[i-1] if i > 0 else segs[segs.size()-1]
		var after: Dictionary = segs[i]
		var turn := wrapf(after.dir.angle()-before.dir.angle(),-PI,PI)
		var bisector: Vector2 = (after.right+before.right).normalized()
		if bisector == Vector2.ZERO:bisector = after.right
		# Positive turns go right, so the outside is to the left.
		var outside := -bisector if turn > 0.0 else bisector
		rows.append({"p":after.a,"turn":turn,"outside":outside,"in":before,"out":after})
	return rows

func centroid() -> Vector2:
	var sum := Vector2.ZERO
	for p in track.points:sum += p
	return sum/float(track.points.size())

# --- Shared features ---------------------------------------------------------------------------

func scatter(names: Array, spacing: float, chance: float, min_offset: float, solid_reach: float) -> void:
	var size := Vector2(float(track.spec.size[0]),float(track.spec.size[1]))*TILE
	var y := spacing*0.5
	while y < size.y:
		var x := spacing*0.5
		while x < size.x:
			if rng.randf() < chance:
				var p := Vector2(x,y)+Vector2(rng.randf_range(-0.4,0.4),rng.randf_range(-0.4,0.4))*spacing
				var distance := route_distance(p)
				if distance > half_width+min_offset:
					var name: String = names[rng.randi_range(0,names.size()-1)]
					place(name,p,0.0,distance < half_width+solid_reach,0.0,name in ["tree","tree_autumn","pine","pine_snow"])
			x += spacing
		y += spacing

func gravel_trap(corner: Dictionary, reach: float) -> void:
	var p: Vector2 = corner.p
	var outside: Vector2 = corner.outside
	var radius := half_width+reach
	for y in range(floori((p.y-radius)/TILE),ceili((p.y+radius)/TILE)):
		for x in range(floori((p.x-radius)/TILE),ceili((p.x+radius)/TILE)):
			var cell := Vector2i(x,y)
			var c := Vector2(cell*TILE)+Vector2.ONE*TILE*0.5
			if not in_bounds(cell) or track.road.has(cell) or blocked.has(cell):continue
			if c.distance_to(p) > radius or (c-p).dot(outside) < half_width*0.5:continue
			if route_distance(c) < half_width+2.0:continue
			gravel[cell] = true

func tire_wall(corner: Dictionary, radius: float, belt: String) -> void:
	var outside: Vector2 = corner.outside
	var r := half_width+radius
	var steps := int(r*1.6/16.0)
	for k in range(-steps/2,steps/2+1):
		var angle := outside.angle()+float(k)*16.0/r
		var p: Vector2 = corner.p+Vector2.from_angle(angle)*r
		if route_distance(p) > half_width+radius*0.6:
			place(belt,p,angle+PI*0.5,true,2.0)

func start_gantry() -> void:
	var a := track.points[0]
	var forward := (track.points[1]-a).normalized()
	var right := Vector2(-forward.y,forward.x)
	var beam := Line2D.new()
	beam.points = PackedVector2Array([a-right*(half_width+10),a+right*(half_width+10)])
	beam.width = 4.0
	beam.default_color = Color("3a3f48")
	overhead.add_child(beam)
	var lights := texture("start_lights")
	if lights != null:
		var sprite := Sprite2D.new()
		sprite.texture = lights
		sprite.position = a.round()
		sprite.rotation = along(right)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		overhead.add_child(sprite)
	for side in [-1.0,1.0]:
		place("light_tower",a+right*side*(half_width+14),0.0,true,0.0)

## Red and white kerbs on the inside of corners for roads whose tiles have none.
func apex_kerbs(corner: Dictionary) -> void:
	if str(track.spec.road_texture) not in KERB_ROADS or absf(float(corner.turn)) < 0.35:return
	# Paved courses get full rumble kerbs from RR_RoadMarkings instead.
	if track.markings != null and track.markings.paved:return
	var inside := -Vector2(corner.outside)
	for seg: Dictionary in [corner.in,corner.out]:
		var dir: Vector2 = seg.dir
		var reach := minf(80.0,float(seg.length)*0.3)
		var start: Vector2 = corner.p-dir*reach if seg == corner.in else corner.p
		var side: Vector2 = Vector2(-dir.y,dir.x)
		var sign := 1.0 if side.dot(inside) > 0.0 else -1.0
		var edge := side*sign*(half_width-4.0)
		var t := 0.0
		while t < reach:
			var a: Vector2 = start+dir*t+edge
			var b: Vector2 = start+dir*minf(reach,t+8.0)+edge
			var depth: Vector2 = side*sign*5.0
			kerbs.append(PackedVector2Array([a-depth*0.5,b-depth*0.5,b+depth*0.5,a+depth*0.5]))
			t += 8.0

func draw_ground() -> void:
	if gravel_texture != null:
		for cell: Vector2i in gravel:
			# The tile's 1-pixel transparent border is skipped so the trap has no seams.
			var region := Rect2(1+posmod(cell.x*TILE,32),1+posmod(cell.y*TILE,32),TILE,TILE)
			ground_marks.draw_texture_rect_region(gravel_texture,Rect2(Vector2(cell*TILE),Vector2(TILE,TILE)),region)
	for index in range(kerbs.size()):
		ground_marks.draw_colored_polygon(kerbs[index],Color("d23a32") if index % 2 == 0 else Color("f2f0ea"))

# --- Themes ------------------------------------------------------------------------------------

func dress_circuit() -> void:
	# Kerbs and gravel sit with the road, above the ground but below cars.
	ground_marks.z_index = -2
	var segs := segments()
	var middle := centroid()
	var first: Dictionary = segs[0]
	var away: Vector2 = first.right if (Vector2(first.a)-middle).dot(first.right) > 0.0 else -Vector2(first.right)
	var start: Vector2 = Vector2(first.a)+Vector2(first.dir)*minf(90.0,float(first.length)*0.35)
	var dir: Vector2 = first.dir
	# The pit building goes behind the pit lane where there is one, otherwise beside the straight.
	var pits: Array = track.spec.get("pits",[])
	var pit_side := away
	if not pits.is_empty():
		var r: Array = pits[0].rect
		var pit_center := Vector2(float(r[0])+float(r[2])*0.5,float(r[1])+float(r[3])*0.5)
		pit_side = Vector2(first.right) if (pit_center-Vector2(first.a)).dot(first.right) > 0.0 else -Vector2(first.right)
		start = Geometry2D.get_closest_point_to_segment(pit_center,first.a,first.b)
	if track.pit_lane != null:
		# Garages face the working lane, right behind the service boxes.
		var lane := track.pit_lane
		pit_side = lane.side
		var r: Array = pits[0].rect
		var box_centre := Vector2(float(r[0])+float(r[2])*0.5,float(r[1])+float(r[3])*0.5)
		var behind := box_centre+pit_side*(lane.width*0.25+50.0)
		place_near("pit_building",behind,lane.forward,pit_side,facing(-pit_side),true)
		start = Geometry2D.get_closest_point_to_segment(box_centre,first.a,first.b)
	else:
		place_near("pit_building",start+pit_side*(half_width+40),dir,pit_side,facing(-pit_side),true)
	place_near("grandstand",start-pit_side*(half_width+44),dir,-pit_side,facing(pit_side),true)
	place_near("grandstand_small",start-pit_side*(half_width+44)+dir*130.0,dir,-pit_side,facing(pit_side),true)
	start_gantry()
	var sharp: Array[Dictionary] = []
	for corner in corners():
		apex_kerbs(corner)
		if absf(float(corner.turn)) < 0.45:continue
		sharp.append(corner)
		gravel_trap(corner,72.0)
		tire_wall(corner,92.0,"tire_wall_blue" if rng.randf() < 0.5 else "tire_wall_red")
		var incoming: Dictionary = corner.in
		if float(incoming.length) > 220.0:
			var outside_side: Vector2 = incoming.right if Vector2(incoming.right).dot(corner.outside) > 0.0 else -Vector2(incoming.right)
			for n in [3,2,1]:
				place("brake_board_%d" % n,Vector2(corner.p)-Vector2(incoming.dir)*(50.0*n+70.0)+outside_side*(half_width+12),along(incoming.dir),false)
		var outgoing: Dictionary = corner.out
		var exit_side: Vector2 = outgoing.right if Vector2(outgoing.right).dot(corner.outside) > 0.0 else -Vector2(outgoing.right)
		place("marshal_post",Vector2(corner.p)+Vector2(outgoing.dir)*70.0+exit_side*(half_width+26),0.0,false)
	sharp.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a.turn)) > absf(float(b.turn)))
	for corner in sharp.slice(0,2):
		place("grandstand",Vector2(corner.p)+Vector2(corner.outside)*(half_width+140),facing(-Vector2(corner.outside)),true,4.0)
	for corner in sharp.slice(2,4):
		place("camera_tower",Vector2(corner.p)-Vector2(corner.outside)*(half_width+40),0.0,true,4.0)
	var boards := ["billboard_red","billboard_blue","billboard_yellow","billboard_black"]
	for seg in segs:
		if float(seg.length) < 260.0:continue
		var t := 90.0
		var side := 1.0
		while t < float(seg.length)-90.0:
			var p: Vector2 = Vector2(seg.a)+Vector2(seg.dir)*t
			place(boards[rng.randi_range(0,3)],p+Vector2(seg.right)*side*(half_width+12),along(seg.dir),false)
			if int(t) % 400 < 140:
				place("light_tower",p+Vector2(seg.right)*-side*(half_width+52),0.0,true,2.0)
			side = -side
			t += 140.0
	scatter(["tree","tree","tree","bush","tree_autumn"],44.0,0.42,64.0,220.0)

func corner_crowds(barrier: String, spectator_offset: float) -> void:
	for corner in corners():
		if absf(float(corner.turn)) < 0.4:continue
		var outside: Vector2 = corner.outside
		var tangent := Vector2(-outside.y,outside.x)
		for k in [-1,0,1]:
			place(barrier,Vector2(corner.p)+outside*(half_width+22)+tangent*16.0*k,along(tangent),barrier == "hay_bale",0.0)
		for k in [-1,1]:
			place("spectators" if rng.randf() < 0.6 else "spectators_small",Vector2(corner.p)+outside*(half_width+spectator_offset)+tangent*22.0*k,along(tangent),false)

func stage_start() -> void:
	var a := track.points[0]
	var forward := (track.points[1]-a).normalized()
	var right := Vector2(-forward.y,forward.x)
	for side in [-1.0,1.0]:
		place("cone",a+right*side*(half_width+6),0.0,false)
		place("cone",a+right*side*(half_width+6)+forward*24.0,0.0,false)
	place("grandstand_small",a-forward*60.0+right*(half_width+40),facing(-right),true,6.0)

func dress_rally() -> void:
	stage_start()
	corner_crowds("hay_bale",46.0)
	scatter(["pine","pine","tree","bush","rock_small"],32.0,0.5,40.0,160.0)

func dress_desert() -> void:
	stage_start()
	corner_crowds("tire_wall_red",44.0)
	scatter(["rock","rock_small","cactus","cactus","bush"],48.0,0.26,40.0,140.0)

func dress_winter() -> void:
	stage_start()
	for seg in segments():
		var t := 40.0
		while t < float(seg.length)-40.0:
			for side in [-1.0,1.0]:
				if rng.randf() < 0.55:
					place("snowbank",Vector2(seg.a)+Vector2(seg.dir)*t+Vector2(seg.right)*side*(half_width+12),along(seg.dir),false)
			t += 70.0
	corner_crowds("hay_bale",48.0)
	scatter(["pine_snow","pine_snow","pine_snow","pine","rock_small"],34.0,0.48,44.0,160.0)
