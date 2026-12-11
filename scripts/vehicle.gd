extends CharacterBody2D
class_name RR_Vehicle
const FRAME_ANGLE := TAU/16.0
var model: RR_VehicleModel
var definition: Dictionary
var livery: Dictionary
var track: RR_Track
var sprite := Sprite2D.new()
var id := ""
var enabled := true
var damage_enabled := true
var debug := false
var residual := false
var impacts := 0
## Speed change of the last impact in m/s, for camera kick and hit-pause.
var last_hit := 0.0
var impact_cue := "impact"
var last_position := Vector2.ZERO
var previous_position := Vector2.ZERO
var odometer_m := 0.0
var spawn_count := 0
var contact_tick: Dictionary = {}
## Drop shadow in the car's own silhouette, with a fainter, larger copy for a soft edge.
var shadow := Sprite2D.new()
var penumbra := Sprite2D.new()
var paint_material: ShaderMaterial
var cosmetics: Dictionary = RR_Customs.defaults()
var kit := RR_CarKit.new()
## 0 on the ground, 1 on a bridge deck.
var level := 0
var air := 0.0
var air_total := 0.0
var jumps := 0

func setup(d: Dictionary, livery_id: String, assets: RR_Catalog, course: RR_Track, racer_id: String) -> bool:
	definition=d.duplicate(true)
	id=racer_id
	track=course
	if not definition.liveries.has(livery_id):
		return false
	livery=definition.liveries[livery_id]
	var tex := assets.texture(livery.path)
	if tex==null:
		return false
	model=RR_VehicleModel.new(definition.stats)
	collision_layer=2
	collision_mask=3
	motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var shape := RectangleShape2D.new()
	shape.size=RR_Catalog.vec(definition.size_px)
	var col := CollisionShape2D.new()
	col.shape=shape
	add_child(col)
	var atlas := AtlasTexture.new()
	atlas.atlas=tex
	atlas.filter_clip=true
	atlas.region=Rect2(0,0,int(livery.frame_size[0]),int(livery.frame_size[1]))
	sprite.texture=atlas
	shadow.texture=atlas
	shadow.modulate=Color(0,0,0,.34)
	shadow.position=Vector2(2,3)
	penumbra.texture=atlas
	penumbra.modulate=Color(0,0,0,.14)
	penumbra.scale=Vector2.ONE*1.14
	shadow.add_child(penumbra)
	add_child(shadow)
	add_child(sprite)
	paint_material=ShaderMaterial.new()
	paint_material.shader=preload("res://shaders/vehicle_finish.gdshader")
	sprite.material=paint_material
	add_child(kit)
	set_cosmetics(cosmetics)
	return true

## Applies free cosmetic choices: shader paint/finish/stripes plus the bolt-on kit.
func set_cosmetics(value: Dictionary) -> void:
	cosmetics = RR_Customs.normalize(value)
	var half := RR_Catalog.vec(definition.size_px)*0.55
	RR_Customs.apply_material(paint_material,cosmetics,half)
	kit.configure(cosmetics,RR_Catalog.vec(definition.size_px)*0.5)
	if model != null:
		refresh_art()

func spawn(p: Vector2, angle: float, full: bool = true) -> void:
	spawn_count += 1
	position=p
	model.reset(angle,full)
	rotation=angle
	velocity=Vector2.ZERO
	last_position=p
	previous_position=p
	air = 0.0
	air_total = 0.0
	set_level(track.structures.level_for(track.to_local(p),angle) if track != null else 0)
	refresh_art()

func set_livery(key: String, assets: RR_Catalog) -> bool:
	if not definition.liveries.has(key):
		return false
	var next: Dictionary = definition.liveries[key]
	var tex := assets.texture(next.path)
	if tex==null:
		return false
	livery=next
	(sprite.texture as AtlasTexture).atlas=tex
	refresh_art()
	return true

func drive(intent: Dictionary, dt: float, draft: float = 0.0) -> void:
	previous_position=position
	if not enabled:
		return
	var front := world_anchor("front_axle")
	var rear := world_anchor("rear_axle")
	var front_grip := track.grip_scale_at(front,level)
	var rear_grip := track.grip_scale_at(rear,level)
	var displacement: Vector2
	if air > 0.0:
		displacement = model.coast(dt)
	else:
		displacement = model.step(intent,track.surface_at(front,level),track.surface_at(rear,level),track.wetness,dt,draft,front_grip,rear_grip)
	model.telemetry.hazard = air <= 0.0 and minf(front_grip,rear_grip) < 0.99
	var old_angle := rotation
	# A rotated rectangle can overlap a nearby wall; revert angular motion if new orientation overlaps.
	rotation=model.heading
	if test_move(global_transform,Vector2.ZERO,null,0.08,true):
		rotation=old_angle
		model.heading=old_angle
		model.yaw*=0.4
	var collision := move_and_collide(displacement)
	if collision!=null:
		var other := collision.get_collider() as RR_Vehicle
		var tick := Engine.get_physics_frames()
		var key := str(other.get_instance_id()) if other!=null else str(collision.get_collider_id())
		if int(contact_tick.get(key,-1))!=tick:
			contact_tick[key]=tick
			var lever := (collision.get_position()-global_position)/RR_VehicleModel.PPM
			var impulse := model.impact(collision.get_normal(),other.model.velocity if other!=null else Vector2.ZERO,lever,float(other.model.stats.mass) if other!=null else INF,damage_enabled)
			if impulse.length_squared()>1:
				impacts+=1
				last_hit = impulse.length()/float(model.stats.mass)
				var obstacle := collision.get_collider() as Node
				var hard_hit := impulse.length()/float(model.stats.mass) >= 4.5
				impact_cue = "barrier_impact" if hard_hit and obstacle != null and obstacle.is_in_group("race_barriers") else "impact"
				if other!=null:
					other.contact_tick[str(get_instance_id())]=tick
					other.model.velocity+=impulse/float(other.model.stats.mass)
					var other_arm := (collision.get_position()-other.global_position)/RR_VehicleModel.PPM
					other.model.yaw=clampf(other.model.yaw+other_arm.cross(impulse)/(float(other.model.stats.mass)*pow(float(other.model.stats.wheelbase),2)*.29),-3.8,3.8)
					if other.damage_enabled:
						other.model.health=maxf(.35,other.model.health-maxf(0.0,impulse.length()/float(other.model.stats.mass)-3.0)*.013)
					other.impacts+=1
					other.impact_cue = "impact"
		var remaining := collision.get_remainder().slide(collision.get_normal())*.65
		if remaining.length_squared()>.01:
			move_and_collide(remaining)
	velocity=model.velocity*RR_VehicleModel.PPM
	update_elevation(dt)

## Bridge level and jump state after a movement step.
func update_elevation(dt: float) -> void:
	var before := track.to_local(previous_position)
	var after := track.to_local(position)
	if air > 0.0:
		air = maxf(0.0,air-dt)
		if air == 0.0:
			land()
	else:
		var launch := track.structures.launch_time(before,after,model.velocity.length())
		if launch > 0.0:
			air = launch
			air_total = launch
			jumps += 1
			apply_layers()
	var next := track.structures.next_level(level,before,after)
	if next != level:
		set_level(next)
	update_lift()

func land() -> void:
	air_total = 0.0
	# Long jumps cost a little speed and, with damage on, a little condition.
	model.velocity *= 0.97
	if damage_enabled:
		model.health = maxf(0.35,model.health-0.01)
	set_level(track.structures.level_for(track.to_local(position),model.heading) if level == 0 else level)
	settle_landing()

## A car that lands on top of another slides to the nearest clear spot instead of
## wedging into it, which would otherwise register a long series of contacts.
func settle_landing() -> void:
	if not test_move(global_transform,Vector2.ZERO,null,0.08,true):
		return
	var side := Vector2.from_angle(model.heading).orthogonal()
	var forward := Vector2.from_angle(model.heading)
	for step in [8.0,16.0,24.0,32.0,40.0]:
		for direction: Vector2 in [side,-side,forward,-forward]:
			var shifted := global_transform.translated(direction*step)
			if not test_move(shifted,Vector2.ZERO,null,0.08,true):
				global_position += direction*step
				previous_position = position
				return

func set_level(value: int) -> void:
	level = value
	apply_layers()

func apply_layers() -> void:
	if not enabled:
		return
	var layers: Dictionary = RR_TrackStructures.AIR_LAYERS if air > 0.0 else (RR_TrackStructures.DECK_LAYERS if level == 1 else RR_TrackStructures.GROUND_LAYERS)
	collision_layer = int(layers.layer)
	collision_mask = int(layers.mask)
	z_index = RR_TrackStructures.DECK_CAR_Z if level == 1 or air > 0.0 else 0

## Height in pixels during a jump: a parabola that peaks mid-flight.
func lift_height() -> float:
	if air <= 0.0 or air_total <= 0.0:
		return 0.0
	var t := 1.0-air/air_total
	return 4.0*t*(1.0-t)*minf(14.0,air_total*16.0)

func update_lift() -> void:
	var height := lift_height()
	var up := Vector2(0,-height).rotated(-rotation)
	sprite.position = up
	kit.position = up
	sprite.scale = Vector2.ONE*(1.0+height*0.012)
	kit.scale = sprite.scale
	# The sun is fixed in the world, so the offset turns against the car body.
	shadow.position = (Vector2(2,3)+Vector2(height*0.3,height*0.5)).rotated(-rotation)
	shadow.scale = sprite.scale
	odometer_m+=position.distance_to(last_position)/RR_VehicleModel.PPM
	last_position=position
	refresh_art()

func refresh_art() -> void:
	var index := frame_index(livery,model.heading)
	(sprite.texture as AtlasTexture).region = frame_region(livery,index)
	sprite.rotation = -rotation+(frame_residual(livery,model.heading,index) if residual else 0.0)
	shadow.rotation = sprite.rotation
	var body_angle := deg_to_rad(float(livery.zero_deg))+frame_angle(livery)*float(livery.step_sign)*index
	paint_material.set_shader_parameter("body_angle",body_angle)
	kit.rotation = sprite.rotation+body_angle
	if track != null:
		paint_material.set_shader_parameter("wetness",track.wetness)
	# Condition runs from 1.0 down to 0.35; damage shows from the first knocks.
	paint_material.set_shader_parameter("damage",clampf((0.97-model.health)/0.62,0.0,1.0) if damage_enabled else 0.0)
	if debug:
		queue_redraw()

func world_anchor(name: String) -> Vector2:
	return global_position+RR_Catalog.vec(definition.anchors[name]).rotated(model.heading)

## Directions in a sheet: 16 in the original artwork, 64 in the generated companions.
static func frame_count(frame: Dictionary) -> int:
	return int(frame.get("frames",16))

static func frame_angle(frame: Dictionary) -> float:
	return TAU/float(frame_count(frame))

static func frame_index(frame: Dictionary, heading: float) -> int:
	var zero := deg_to_rad(float(frame.zero_deg))
	return posmod(roundi(wrapf(heading-zero,-PI,PI)/(frame_angle(frame)*float(frame.step_sign))),frame_count(frame))

static func frame_region(frame: Dictionary, index: int) -> Rect2:
	var size := RR_Catalog.vec(frame.frame_size)
	return Rect2(Vector2(index*size.x,0),size)

static func frame_residual(frame: Dictionary, heading: float, index: int) -> float:
	var snapped := deg_to_rad(float(frame.zero_deg))+frame_angle(frame)*float(frame.step_sign)*index
	return wrapf(heading-snapped,-PI,PI)

func _draw() -> void:
	if not debug or model==null or model.telemetry.is_empty():
		return
	var half := RR_Catalog.vec(definition.size_px)*.5
	draw_rect(Rect2(-half,half*2),Color.YELLOW,false,1)
	var wheel := float(model.stats.wheelbase)*RR_VehicleModel.PPM*.5
	var f: Vector2 = model.telemetry.front_force
	var r: Vector2 = model.telemetry.rear_force
	draw_line(Vector2(wheel,0),Vector2(wheel,0)+f/float(model.stats.mass)*4,Color.CYAN,2)
	draw_line(Vector2(-wheel,0),Vector2(-wheel,0)+r/float(model.stats.mass)*4,Color.ORANGE,2)
