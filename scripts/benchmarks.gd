extends RefCounted
class_name RR_Benchmarks
## Uses the real simulation core, not a separate approximation. No collisions in the measurement rig.
const DT := 1.0/60.0
const RATING_KNOTS := [Vector2(350,100),Vector2(525,255),Vector2(650,460),Vector2(705,580),Vector2(752,700),Vector2(822,820),Vector2(900,999)]
const CACHE_LIMIT := 256
const BAKED_PATH := "res://data/vehicle_ratings.json"
static var rating_cache: Dictionary = {}
## Measured ratings of every stock build, keyed by rating_key. Written by tools/bake_ratings.gd so the
## dealer can list the whole roster without simulating each vehicle; tests re-measure a sample.
static var baked: Dictionary = {}
static var baked_loaded := false
static func measure(spec: Dictionary, surface: String = "asphalt", wet: float = 0.0) -> Dictionary:
	var model := RR_VehicleModel.new(spec)
	var intent := RR_VehicleModel.intent()
	intent.throttle=1.0
	var zero_to_60: Variant=null
	var zero_to_100: Variant=null
	var distance:=0.0
	var peak:=0.0
	for i in range(60*45):
		distance+=model.step(intent,surface,surface,wet,DT).length()/RR_VehicleModel.PPM
		var kmh:=model.velocity.length()*3.6
		peak=maxf(peak,kmh)
		if zero_to_60==null and kmh>=60.0:
			zero_to_60=(i+1)*DT
		if zero_to_100==null and kmh>=100.0:
			zero_to_100=(i+1)*DT
	var braking:=RR_VehicleModel.new(spec)
	braking.velocity=Vector2(minf(100.0,peak)/3.6,0)
	var brake:=RR_VehicleModel.intent()
	brake.brake=1.0
	var stop_distance:=0.0
	var stop_time:=0.0
	for i in range(1200):
		stop_distance+=braking.step(brake,surface,surface,wet,DT).length()/RR_VehicleModel.PPM
		stop_time=(i+1)*DT
		if braking.velocity.length()<.35:
			break
	var turning:=RR_VehicleModel.new(spec)
	turning.velocity=Vector2(12,0)
	var corner:=RR_VehicleModel.intent()
	corner.steer=.45
	var max_lat:=0.0
	var peak_yaw := 0.0
	var p:=Vector2.ZERO
	for i in range(180):
		var u:=turning.velocity.length()
		corner.throttle=clampf((12-u)*.5,0,1)
		corner.brake=clampf((u-12)*.4,0,1)
		p+=turning.step(corner,surface,surface,wet,DT)
		peak_yaw = maxf(peak_yaw, absf(turning.yaw))
		max_lat=maxf(max_lat,absf(turning.yaw)*turning.velocity.length()/9.81)
	return {"zero_to_60_s":zero_to_60,"zero_to_100_s":zero_to_100,"peak_kmh":peak,"accel_distance_m":distance,"brake_distance_m":stop_distance,"brake_time_s":stop_time,"brake_from_kmh":minf(100.0,peak),"stopped":braking.velocity.length()<.35,"corner_g_proxy":max_lat,"peak_yaw_rad_s":peak_yaw,"end_corner_position":[p.x,p.y],"surface":surface,"wet":wet}

static func performance_rating(measurement: Dictionary) -> int:
	var raw := raw_score(measurement)
	for i in range(1,RATING_KNOTS.size()):
		var left: Vector2 = RATING_KNOTS[i-1]
		var right: Vector2 = RATING_KNOTS[i]
		if raw <= right.x:
			return roundi(lerpf(left.y,right.y,clampf(inverse_lerp(left.x,right.x,raw),0.0,1.0)))
	return 999

static func raw_score(measurement: Dictionary) -> float:
	var acceleration:=clampf(1.0-float(measurement.zero_to_60_s if measurement.zero_to_60_s!=null else 30)/18.0,0,1)
	var speed:=clampf(float(measurement.peak_kmh)/250.0,0,1)
	var braking:=clampf(1.0-float(measurement.brake_distance_m)/100.0,0,1)*clampf(float(measurement.brake_from_kmh)/100.0,0,1)
	var corner:=clampf(float(measurement.corner_g_proxy)/1.6,0,1)
	return 100+899*(acceleration*.30+speed*.32+braking*.18+corner*.20)

static func build_rating(spec: Dictionary) -> int:
	var key := rating_key(spec)
	if not baked_loaded:
		baked_loaded = true
		var table: Variant = RR_Catalog.read_json(BAKED_PATH)
		if table is Dictionary and table.get("ratings") is Dictionary:
			baked = table.ratings
	if baked.has(key):
		return int(baked[key])
	if not rating_cache.has(key):
		cache_rating(key,performance_rating(measure(spec)))
	return int(rating_cache[key])

static func rating_key(spec: Dictionary) -> String:
	var build := spec.duplicate()
	build.erase("rating")
	build.erase("price")
	build.brake_bias = float(build.get("brake_bias",0.62))
	build.final_drive = float(build.get("final_drive",1.0))
	return JSON.stringify(build,"",true,true).sha256_text()

static func cache_rating(key: String, rating: int) -> void:
	if rating_cache.size() >= CACHE_LIMIT and not rating_cache.has(key):
		rating_cache.erase(rating_cache.keys()[0])
	rating_cache[key] = rating

static func class_name_for(rating: int) -> String:
	if rating>=820:return "S"
	if rating>=700:return "A"
	if rating>=580:return "B"
	if rating>=460:return "C"
	return "D"

static func all(catalog: RR_Catalog) -> Dictionary:
	var rows := {}
	var measured := {}
	for id: String in catalog.ids():
		var spec: Dictionary=catalog.definition(id).stats
		var key := rating_key(spec)
		if not measured.has(key):
			var dry := measure(spec)
			var rating := performance_rating(dry)
			cache_rating(key,rating)
			measured[key] = {"dry":dry,"wet":measure(spec,"asphalt",1.0),"dirt":measure(spec,"dirt"),
				"rating":rating,"class":class_name_for(rating)}
		rows[id] = measured[key].duplicate(true)
		rows[id].authored_rating = spec.rating
	return rows
