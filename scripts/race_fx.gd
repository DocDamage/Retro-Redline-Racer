extends Node2D
class_name RR_RaceFX

const MAX_MARKS := 1800
const MAX_MARKS_PER_CAR := 240
const MARK_LIFETIME := 14.0
const MAX_PARTICLES := 640
const SPRAY_RESERVE := 64
const SMOKE_PATH := "res://assets/Wheels_in_pixels/VFX/Smoke/Smoke-Sheet.png"
const NITRO_PATH := "res://assets/Wheels_in_pixels/VFX/Nitro/nitroVFX-Sheet.png"
const NITRO_ROWS := [4,2,6,3,5,1,7,0]
const NITRO_ANCHORS := [Vector2(32.5,31),Vector2(31.5,31),Vector2(32.5,33),Vector2(31.5,33),Vector2(40,29.5),Vector2(24,29.5),Vector2(29.5,40),Vector2(29.5,24)]
const TIRE_COLORS := {"asphalt":Color(0.12,0.10,0.13,0.56),"dirt":Color(0.30,0.20,0.15,0.57),"grass":Color(0.23,0.31,0.21,0.54),"sand":Color(0.53,0.40,0.28,0.57),"snow":Color(0.62,0.66,0.74,0.5),"ice":Color(0.78,0.88,0.95,0.42),"mud":Color(0.22,0.14,0.08,0.66)}

class Trail:
	var entries: Array[Dictionary] = []
	var head := 0
	var size := 0
	## Expired marks are handed to this list, which bakes them into the persistent layer.
	var sink: Array = []
	var baking := false

	func _init() -> void:
		for index in range(MAX_MARKS_PER_CAR):
			entries.append({})

	func at(index: int) -> Dictionary:
		return entries[(head+index)%entries.size()]

	func discard_oldest() -> void:
		if baking:
			var old := entries[head]
			sink.append([old.a,old.b,old.color])
		head = (head+1)%entries.size()
		size -= 1

	func trim(limit: int, now: float) -> void:
		while size > 0 and (size > limit or now-float(at(0).time) >= MARK_LIFETIME):
			discard_oldest()

	func add(a: Vector2, b: Vector2, color: Color, now: float, limit: int) -> void:
		trim(limit-1,now)
		var entry := at(size)
		entry.a = a
		entry.b = b
		entry.color = color
		entry.time = now
		size += 1

var trails: Dictionary = {}
## Rubber that stays on the road for the whole race: expired skid marks, faded, redrawn
## only every BAKE_INTERVAL so the cost does not grow with the count.
const MAX_BAKED := 6000
const BAKE_INTERVAL := 0.75
var baked: Array = []
## Bits of bodywork and glass left on the road after heavy contact.
const MAX_DEBRIS := 400
var debris: Array = []
var baked_layer := Node2D.new()
var bake_clock := 0.0
var bake_dirty := false
var marks_per_car := MAX_MARKS_PER_CAR
var particles: Array[Dictionary] = []
var last: Dictionary = {}
var impact_counts: Dictionary = {}
var enabled := true
var quality := 2
var clock := 0.0
var tick := 0
var smoke: Texture2D
var nitro: Texture2D
var rng := RandomNumberGenerator.new()
const WATER := Color(0.78,0.86,0.95,0.85)
const MUD := Color(0.30,0.19,0.10,0.95)
const POWDER := Color(0.94,0.96,1.0,0.6)
const POWDER_SHADOW := Color(0.40,0.46,0.62,0.6)
## Cars that were in a puddle on the previous frame, for one splash ring on entry.
var splashed: Dictionary = {}

func configure(catalog: RR_Catalog) -> void:
	smoke = catalog.texture(SMOKE_PATH)
	nitro = catalog.texture(NITRO_PATH)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 15781
	baked_layer.show_behind_parent = true
	baked_layer.draw.connect(draw_baked)
	add_child(baked_layer)

static func is_skidding(car: RR_Vehicle) -> bool:
	return absf(float(car.model.telemetry.get("rear_slip",0.0))) > 0.18 and car.model.velocity.length() > 5.0

func show_replay_frame(cars: Array[RR_Vehicle], poses: Dictionary, time: float) -> void:
	clear_replay_effects()
	if not enabled or quality == 0:
		return
	for car in cars:
		var pose: Dictionary = poses.get(car.id,{})
		if pose.is_empty() or not pose.visible:
			continue
		var forward := Vector2.from_angle(pose.angle)
		if pose.skidding:
			var age := fposmod(time,0.40)/0.40
			var tint := RR_Customs.smoke_color(car.cosmetics) if pose.surface == "asphalt" else Color(0.90,0.70,0.47,0.76)
			emit_particle("smoke",to_local(car.world_anchor("rear_axle"))-forward*age*9.0,Vector2.ZERO,1.0,tint,1 if pose.surface == "asphalt" else 4,age)
		if pose.surface in ["mud","snow"] and float(pose.get("speed",10.0)) > 3.0:
			var spray_age := fposmod(time,0.30)/0.30
			if pose.surface == "mud":
				var rear := to_local(car.world_anchor("rear_axle"))
				var side := Vector2(-forward.y,forward.x)*float(car.definition.size_px[1])*0.4
				emit_particle("clod",rear-forward*spray_age*10.0,Vector2.ZERO,1.0,MUD,0,spray_age)
				if quality == 2:
					for flip: float in [1.0,-1.0]:
						emit_particle("clod",rear+side*flip-forward*spray_age*14.0+side*flip*spray_age*0.6,Vector2.ZERO,1.0,MUD,0,spray_age)
			else:
				emit_particle("powder",to_local(car.world_anchor("rear_axle"))-forward*spray_age*9.0,Vector2.ZERO,1.0,POWDER,1,spray_age)
		if pose.boosting:
			var age := fposmod(time,0.20)/0.20
			var direction := posmod(roundi(float(pose.angle)/(PI/4.0)),8)
			emit_particle("nitro",to_local(car.world_anchor("exhaust"))-forward*age*5.0,Vector2.ZERO,1.0,RR_Customs.nitro_color(car.cosmetics),NITRO_ROWS[direction],age)

func clear_replay_effects() -> void:
	trails.clear()
	if not baked.is_empty() or not debris.is_empty():
		baked.clear()
		debris.clear()
		baked_layer.queue_redraw()
	particles.clear()
	last.clear()
	queue_redraw()

func update_effects(cars: Array[RR_Vehicle],dt: float) -> void:
	if not enabled or quality == 0:
		if not trails.is_empty() or not particles.is_empty() or not last.is_empty():
			trails.clear()
			particles.clear()
			last.clear()
			queue_redraw()
		return
	clock += dt
	marks_per_car = mini(MAX_MARKS_PER_CAR,(MAX_MARKS if quality == 2 else 500)/maxi(1,cars.size()))
	tick += 1
	for i in range(particles.size()-1,-1,-1):
		var particle := particles[i]
		particle.life -= dt
		particle.p += Vector2(particle.v)*dt
		if particle.kind in ["drop","clod","flake","chip"]:particle.v = Vector2(particle.v)*(1.0-3.0*dt)
		elif particle.kind == "dust":particle.v = Vector2(particle.v)*(1.0-1.6*dt)
		if particle.life <= 0.0:
			if particle.kind == "chip":
				debris.append([Vector2(particle.p).floor(),particle.color])
				if debris.size() > MAX_DEBRIS:debris.pop_front()
				baked_layer.queue_redraw()
			particles.remove_at(i)
	for car in cars:
		if not car.enabled or car.model.telemetry.is_empty():continue
		var telem := car.model.telemetry
		var forward := Vector2.from_angle(car.model.heading)
		var rear := to_local(car.world_anchor("rear_axle"))
		var exhaust := to_local(car.world_anchor("exhaust"))
		var skid := is_skidding(car)
		update_marks(car,rear,forward,skid)
		if skid and tick % (4 if quality == 2 else 8) == 0:
			var tint := RR_Customs.smoke_color(car.cosmetics) if telem.surface == "asphalt" else Color(0.90,0.70,0.47,0.76)
			emit_particle("smoke",rear,-forward*14.0,0.48,tint,1 if telem.surface == "asphalt" else 4)
		emit_spray(car,rear,forward)
		if telem.get("boosting",false) and tick % (5 if quality == 2 else 8) == 0:
			var direction := posmod(roundi(car.model.heading/(PI/4.0)),8)
			emit_particle("nitro",exhaust,-forward*26.0,0.30,RR_Customs.nitro_color(car.cosmetics),NITRO_ROWS[direction])
		if quality == 2:
			if car.model.health < 0.7 and tick % 14 == 0:
				emit_particle("smoke",exhaust,-forward*16.0,0.65,Color(0.52,0.49,0.48,0.8),0)
			if car.impacts > int(impact_counts.get(car.id,0)):
				# More sparks for harder hits, and on a heavy one, bits of the car left on the road.
				var hard := clampf(car.last_hit/9.0,0.0,1.0)
				for i in range(4+int(hard*12.0)):
					var velocity := Vector2.from_angle(rng.randf_range(0.0,TAU))*rng.randf_range(35.0,105.0+hard*90.0)
					emit_particle("spark",car.position+forward*6.0,velocity,rng.randf_range(0.16,0.3),Color(1.0,lerpf(0.72,0.9,rng.randf()),0.37,0.95),0)
				if car.last_hit >= 5.0:
					for i in range(3+int(hard*5.0)):
						var chip := Color(0.75,0.82,0.9,0.9) if i % 3 == 0 else Color(0.18,0.18,0.2,0.95)
						emit_particle("chip",car.position,Vector2.from_angle(rng.randf_range(0.0,TAU))*rng.randf_range(30.0,90.0),rng.randf_range(0.35,0.6),chip,0)
		impact_counts[car.id] = car.impacts
	for trail: Trail in trails.values():
		trail.trim(marks_per_car,clock)
	bake_clock += dt
	if bake_clock >= BAKE_INTERVAL:
		bake_clock = 0.0
		if baked.size() > MAX_BAKED:baked = baked.slice(baked.size()-MAX_BAKED)
		if baked.size() != int(baked_layer.get_meta("drawn",-1)):
			for trail: Trail in trails.values():trail.sink = baked
			baked_layer.set_meta("drawn",baked.size())
			baked_layer.queue_redraw()
	queue_redraw()

func draw_baked() -> void:
	if not enabled or quality == 0:return
	for mark: Array in baked:
		var color: Color = mark[2]
		color.a *= 0.42
		baked_layer.draw_line(mark[0],mark[1],color,1.5)
	for bit: Array in debris:
		baked_layer.draw_rect(Rect2(bit[0],Vector2(2,1)),bit[1])

## Water thrown off the tires through puddles, mud clods, snow powder, and road mist in heavy rain.
func emit_spray(car: RR_Vehicle, rear: Vector2, forward: Vector2) -> void:
	if car.air > 0.0:return
	var speed := car.model.velocity.length()
	var puddle := car.track.puddle_at(car.world_anchor("rear_axle"),car.level)
	var surface := str(car.model.telemetry.get("surface",""))
	var side := Vector2(-forward.y,forward.x)
	var width := float(car.definition.size_px[1])*0.4
	var dense := quality == 2
	# Dry dirt, sand and gravel throw a dust cloud that hangs in the air behind the car.
	if puddle == "" and surface in ["dirt","sand","grass"] and car.track.wetness < 0.3 and speed > 9.0 and tick % (5 if dense else 10) == 0:
		var dust := Color(0.82,0.68,0.5,0.5) if surface != "grass" else Color(0.6,0.62,0.45,0.32)
		emit_spray_particle("dust",rear+side*rng.randf_range(-width,width),-forward*speed*0.9+side*rng.randf_range(-8.0,8.0),rng.randf_range(1.3,1.9),dust,4)
	if puddle == "water" and not splashed.get(car.id,false) and speed > 3.0:
		emit_particle("ring",rear,Vector2.ZERO,0.45,WATER,0)
		if dense:
			# Entry splash: a burst fanned out to both sides.
			for n in range(8):
				var out := side*(1.0 if n % 2 == 0 else -1.0)
				emit_spray_particle("drop",rear+out*width,out*rng.randf_range(50.0,110.0)-forward*speed*RR_VehicleModel.PPM*rng.randf_range(0.05,0.2),rng.randf_range(0.25,0.45),WATER,0)
	splashed[car.id] = puddle == "water"
	if puddle == "water" and speed > 4.0:
		# Faster cars throw more water: 4 to 8 drops a tick on High.
		var count := clampi(4+int(speed/10.0),4,8) if dense else 1
		for n in range(count):
			var flip := 1.0 if n % 2 == 0 else -1.0
			var wheel := rear+side*width*flip+forward*rng.randf_range(-2.0,2.0)
			var throw := -forward*speed*RR_VehicleModel.PPM*rng.randf_range(0.12,0.45)+side*flip*rng.randf_range(20.0,80.0)
			emit_spray_particle("drop",wheel,throw,rng.randf_range(0.3,0.6),WATER,0)
		if dense and speed > 12.0 and tick % 3 == 0:
			var plume := WATER
			plume.a = 0.35
			emit_spray_particle("smoke",rear,-forward*speed*1.8,0.55,plume,1)
	elif surface == "mud" and speed > 3.0 and tick % (1 if dense else 3) == 0:
		for n in range(4 if dense else 2):
			var flip := 1.0 if n % 2 == 0 else -1.0
			var wheel := rear+side*width*flip+forward*rng.randf_range(-2.0,2.0)
			var throw := -forward*speed*RR_VehicleModel.PPM*rng.randf_range(0.08,0.35)+side*flip*rng.randf_range(8.0,50.0)
			emit_spray_particle("clod",wheel,throw,rng.randf_range(0.4,0.75),MUD,0)
		if dense and speed > 8.0 and tick % 5 == 0:
			var haze := MUD
			haze.a = 0.3
			emit_spray_particle("smoke",rear,-forward*speed*1.2,0.5,haze,4)
	elif surface == "snow" and speed > 6.0:
		if tick % (2 if dense else 6) == 0:
			# Rooster tails: puffs alternate between the rear wheels and drift out past the bodywork.
			var wheel_side := (1.0 if tick % 4 == 0 else -1.0) if dense else 0.0
			emit_spray_particle("powder",rear+side*width*wheel_side,-forward*speed*2.0+side*wheel_side*rng.randf_range(10.0,24.0),0.7,POWDER,1)
		if dense:
			# Loose flakes kicked off both wheels.
			for n in range(3):
				var flip := 1.0 if n % 2 == 0 else -1.0
				emit_spray_particle("flake",rear+side*width*flip,-forward*speed*RR_VehicleModel.PPM*rng.randf_range(0.2,0.5)+side*flip*rng.randf_range(20.0,60.0),rng.randf_range(0.3,0.55),POWDER,0)
	elif surface == "asphalt" and car.track.wetness > 0.4 and speed > 18.0 and tick % (2 if dense else 8) == 0:
		var mist := POWDER
		mist.a = 0.22*car.track.wetness
		emit_spray_particle("smoke",rear+side*width*rng.randf_range(-1.0,1.0),-forward*speed*1.5,0.5,mist,1)

## Spray stops short of the cap so nitro, sparks and impact smoke always have room.
func emit_spray_particle(kind: String, position: Vector2, velocity: Vector2, lifetime: float, color: Color, row: int) -> void:
	if quality < 2 or particles.size() < MAX_PARTICLES-SPRAY_RESERVE:
		emit_particle(kind,position,velocity,lifetime,color,row)

func update_marks(car: RR_Vehicle, rear: Vector2, forward: Vector2, skid: bool) -> void:
	var right := Vector2(-forward.y,forward.x)*float(car.definition.size_px[1])*0.32
	var rolling := car.model.velocity.length() > 2.0 and car.air <= 0.0
	for i in range(1 if car.model.stats.bike else 2):
		var key := "%s_%d" % [car.id,i]
		var position := rear if car.model.stats.bike else rear+right*(-1 if i == 0 else 1)
		var surface: String = car.track.surface_at(to_global(position),car.level)
		# Soft surfaces take ruts even without a slide.
		if not skid and not (rolling and surface in ["mud","snow"]):
			last.erase(key)
			continue
		var before: Dictionary = last.get(key,{})
		if not before.is_empty() and before.surface == surface and before.spawn == car.spawn_count:
			var distance := position.distance_to(before.p)
			if distance > 1.5 and distance < 25.0:
				if not trails.has(car.id):
					trails[car.id] = Trail.new()
					trails[car.id].sink = baked
					trails[car.id].baking = quality > 0
				trails[car.id].add(before.p,position,TIRE_COLORS.get(surface,TIRE_COLORS.asphalt),clock,marks_per_car)
			elif distance <= 1.5:
				continue
		last[key] = {"p":position,"surface":surface,"spawn":car.spawn_count}

func emit_particle(kind: String, position: Vector2, velocity: Vector2, lifetime: float, color: Color, row: int, age: float = 0.0) -> void:
	if particles.size() < (MAX_PARTICLES if quality == 2 else 96):
		particles.append({"kind":kind,"p":position,"v":velocity,"life":lifetime*(1.0-age),"duration":lifetime,"color":color,"row":row})

func _draw() -> void:
	if not enabled or quality == 0:return
	for trail: Trail in trails.values():
		for index in range(trail.size):
			var mark := trail.at(index)
			var color: Color = mark.color
			color.a *= 1.0-smoothstep(9.0,MARK_LIFETIME,clock-float(mark.time))
			draw_line(mark.a,mark.b,color,1.5)
	for particle in particles:
		var age := 1.0-float(particle.life)/float(particle.duration)
		var color: Color = particle.color
		color.a *= 1.0-age
		match particle.kind:
			"nitro":
				if nitro == null:continue
				var column := clampi(int(age*7),0,6)
				var anchor: Vector2 = NITRO_ANCHORS[particle.row]
				draw_texture_rect_region(nitro,Rect2(Vector2(particle.p)-anchor*0.84,Vector2.ONE*53.76),Rect2(column*64,int(particle.row)*64,64,64),color)
			"smoke":
				if smoke == null:continue
				var column := clampi(int(age*6),0,5)
				var size_px := Vector2.ONE*lerpf(26.0,43.0,age)
				draw_texture_rect_region(smoke,Rect2(Vector2(particle.p)-size_px*0.5,size_px),Rect2(column*32,int(particle.row)*32,32,32),color)
			"powder":
				# Snow on snow: a cool shadow under each puff keeps it readable against the ground.
				if smoke == null:continue
				var column := clampi(int(age*6),0,5)
				var size_px := Vector2.ONE*lerpf(22.0,40.0,age)
				var region := Rect2(column*32,int(particle.row)*32,32,32)
				# Powder stays dense for most of its life, then thins out.
				var fade := 1.0-smoothstep(0.55,1.0,age)
				var under := Color(POWDER_SHADOW,POWDER_SHADOW.a*fade)
				var puff := Color(POWDER,minf(1.0,0.95*fade))
				draw_texture_rect_region(smoke,Rect2(Vector2(particle.p)-size_px*0.5+Vector2(3,4),size_px),region,under)
				draw_texture_rect_region(smoke,Rect2(Vector2(particle.p)-size_px*0.5,size_px),region,puff)
			"flake":
				var at := Vector2(particle.p).floor()
				var fleck := 1.0-smoothstep(0.6,1.0,age)
				draw_rect(Rect2(at+Vector2(1,1),Vector2(2,2)),Color(POWDER_SHADOW,POWDER_SHADOW.a*fleck))
				draw_rect(Rect2(at,Vector2(2,2)),Color(1,1,1,fleck))
			"dust":
				# A slow cloud that grows and thins as it hangs.
				if smoke == null:continue
				var column := clampi(int(age*6),0,5)
				var size_px := Vector2.ONE*lerpf(22.0,56.0,age)
				draw_texture_rect_region(smoke,Rect2(Vector2(particle.p)-size_px*0.5,size_px),Rect2(column*32,int(particle.row)*32,32,32),Color(color,color.a*(1.0-smoothstep(0.3,1.0,age))/maxf(0.01,1.0-age)))
			"chip":
				draw_rect(Rect2(Vector2(particle.p).floor(),Vector2(2,2)),color)
			"spark":
				draw_line(particle.p,Vector2(particle.p)-Vector2(particle.v)*0.045,color,1.5)
			"drop":
				draw_line(particle.p,Vector2(particle.p)-Vector2(particle.v)*0.03,color,1.0)
			"clod":
				# Clods tumble: big when thrown, breaking up as they fly.
				var chunk := 3.0 if age < 0.5 else 2.0
				draw_rect(Rect2(Vector2(particle.p).floor(),Vector2(chunk,chunk)),color)
			"ring":
				draw_arc(particle.p,lerpf(3.0,11.0,age),0.0,TAU,12,color,1.0)
