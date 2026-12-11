extends RefCounted
class_name RR_AIDriver
const TRAFFIC_REV := "traffic-2"
const RIVALS := [
 {"name":"Kenji Sato","style":"The Drifter","taunt":"Keep up if you can. I take every corner sideways.","skill":.88,"aggression":.68,"wet":.82,"consistency":.91,"reaction":.12,"defense":.55,"tire":.78,"vehicle":"Hachiroku_Drifter"},
 {"name":"Elena Rossi","style":"The Professor","taunt":"Clean lines win races. Watch and learn.","skill":.95,"aggression":.56,"wet":.90,"consistency":.97,"reaction":.09,"defense":.83,"tire":.92,"vehicle":"Italian_Supercar_87"},
 {"name":"Marcus Vance","style":"The Bruiser","taunt":"Stay out of my mirrors or lose a fender.","skill":.83,"aggression":.95,"wet":.72,"consistency":.72,"reaction":.15,"defense":.82,"tire":.50,"vehicle":"High_Wing_Muscle"},
 {"name":"Freya Lind","style":"The Rainmaker","taunt":"Pray for rain. I already did.","skill":.90,"aggression":.66,"wet":.98,"consistency":.90,"reaction":.11,"defense":.65,"tire":.86,"vehicle":"Group_B_Legend"},
 {"name":"Diego Morales","style":"The Wildcard","taunt":"Anything can happen. Usually to you.","skill":.78,"aggression":.62,"wet":.86,"consistency":.84,"reaction":.18,"defense":.59,"tire":.80,"vehicle":"Modern_Monster_Pickup"},
 {"name":"Chloe Sterling","style":"The Machine","taunt":"Lap after lap, never a mistake.","skill":.92,"aggression":.70,"wet":.91,"consistency":.93,"reaction":.10,"defense":.76,"tire":.88,"vehicle":"Stuttgart_91"},
 {"name":"Viktor Krol","style":"The Wall","taunt":"You will not get past me.","skill":.91,"aggression":.83,"wet":.80,"consistency":.86,"reaction":.12,"defense":.78,"tire":.66,"vehicle":"Midnight_Godzilla"}]
var profile: Dictionary

## A rival's nickname and pre-race line, shown on the grid of rival events.
static func rival_intro(name: String) -> String:
	for rival: Dictionary in RIVALS:
		if rival.name == name:return "%s, %s: \"%s\"" % [rival.name,str(rival.get("style","")).to_lower(),rival.get("taunt","")]
	return ""
var rng := RandomNumberGenerator.new()
var previous_s := -1.0
var stuck := 0.0
var recoveries := 0
var lane := 0.0
var think := 0.0
var last_error := 0.0
var cached := RR_VehicleModel.intent()
var target := Vector2.ZERO
var target_speed := 0.0
var reset_requested := false
var reset_reason := ""
var mode := "FOLLOW"
## Seconds spent held up behind a stopped car, and whether this car has moved since the start
## (it cannot during the countdown, so a grid queue there is not a blockage).
var blocked := 0.0
var has_moved := false

func _init(index: int = 0, seed_value: int = 1) -> void:
	profile=RIVALS[posmod(index,RIVALS.size())].duplicate(true)
	rng.seed=seed_value+index*137

func sample(car: RR_Vehicle, track: RR_Track, others: Array[RR_Vehicle], dt: float, difficulty: float, next_gate: int, staging: bool) -> Dictionary:
	var speed := car.model.velocity.length()
	var proj := track.project(car.position,previous_s)
	if is_inf(float(proj.distance)):
		proj=track.project(car.position)
	previous_s=float(proj.s)
	var gate: Dictionary = track.spec.gates[next_gate]
	var past_gate := previous_s - float(gate.distance)
	if track.spec.closed:
		past_gate = wrapf(past_gate, -track.route_length * 0.5, track.route_length * 0.5)
	var missed_gate := past_gate > 55.0 and past_gate < 150.0
	var fwd := Vector2.from_angle(car.model.heading)
	var look := clampf(28+speed*3.5,32,120)
	var ahead := track.sample(previous_s+look)
	var further := track.sample(previous_s+look+75)
	var curvature := absf(wrapf(float(further.heading)-float(ahead.heading),-PI,PI))/15.0
	var wet := track.wetness
	var mu := RR_VehicleModel.grip_for(track.surface_at(car.position,car.level),wet,car.model.stats)*float(car.model.stats.mu)
	mu *= minf(track.grip_scale_at(car.position,car.level),track.grip_scale_at(ahead.p,car.level))
	var corner_speed := minf(sqrt(mu*9.81/maxf(curvature,.002)),braking_limit(track,speed,mu,look))
	target_speed=minf(float(car.model.stats.top),corner_speed)*float(profile.skill)*clampf(difficulty,.60,1.12)*lerpf(1.0,float(profile.wet),wet)
	target_speed*=lerpf(.72,1.0,car.model.tires)*lerpf(1.0,.92,float(profile.tire))
	think-=dt
	if think<=0:
		think=float(profile.reaction)
		last_error=rng.randf_range(-1,1)*(1.0-float(profile.consistency))*.28
		var desired := 0.0
		for other in others:
			if other==car or not other.enabled or other.level != car.level or other.air > 0.0:
				continue
			var offset := other.position-car.position
			var longitudinal := offset.dot(fwd)
			var lateral := fwd.cross(offset)
			# Pull out to pass at speed, or around a car that has stopped in the way.
			var stopped := other.model.velocity.length() < 1.0
			if (speed > 4.0 or stopped) and longitudinal>0 and longitudinal<70 and absf(lateral)<22:
				var side := -1.0 if lateral>0 else 1.0
				desired=side*float(track.spec.width)*.22
				break
		lane=lerpf(lane,desired,.6)
	var tangent := Vector2.from_angle(float(ahead.heading))
	var gate_centering := smoothstep(0.0, 70.0, absf(past_gate))
	target=Vector2(ahead.p)+Vector2(-tangent.y,tangent.x)*lane*gate_centering
	if staging and past_gate < 10.0:
		var route_tangent := Vector2.from_angle(float(proj.heading))
		var lane_offset := clampf(route_tangent.cross(car.position-Vector2(proj.p)),-24.0,24.0)
		target = Vector2(ahead.p)+Vector2(-tangent.y,tangent.x)*lane_offset
		var blocker: RR_Vehicle = null
		for other in others:
			if other == car or not other.enabled:continue
			var offset := other.position-car.position
			var ahead_gap := offset.dot(fwd)
			if ahead_gap > 0.0 and ahead_gap < 90.0 and absf(fwd.cross(offset)) < 18.0:
				var clearance := ahead_gap-(float(car.definition.size_px[0])+float(other.definition.size_px[0]))*0.5
				var lead_speed := maxf(0.0,other.model.velocity.dot(fwd))
				target_speed = minf(target_speed,maxf(1.2,lead_speed+(clearance-5.0)*0.12))
				if other.model.velocity.length() < 1.0:blocker = other
		# A car that stays stopped on the grid after the start (stalled, or a player who has
		# not moved) is driven around through the next grid lane instead of being pushed.
		blocked = blocked+dt if blocker != null and has_moved and speed < 1.5 else maxf(0.0,blocked-dt)
		if blocker != null and blocked > 1.0:
			var theirs := clampf(route_tangent.cross(blocker.position-Vector2(proj.p)),-40.0,40.0)
			var around := theirs+(-44.0 if theirs > 0.0 else 44.0)
			target = Vector2(ahead.p)+Vector2(-tangent.y,tangent.x)*around
			target_speed = maxf(target_speed,4.0)
	if speed > 0.5:has_moved = true
	var error := wrapf((target-car.position).angle()-car.model.heading,-PI,PI)
	if not staging:
		target_speed = minf(target_speed,traffic_speed_limit(car,others,fwd,speed))
	var intent := RR_VehicleModel.intent()
	intent.steer=clampf(error*1.7+last_error,-1,1)
	intent.throttle=clampf((target_speed-speed)*.35,0,1)
	intent.brake=clampf((speed-target_speed)*.25,0,1)
	if absf(error)>.65:
		# Let the normal drivetrain pull away on low-grip starts and after impacts.
		# At speed, shed momentum before attempting a tight correction.
		if speed < 3.0:
			intent.throttle = 1.0
			intent.brake = 0.0
		else:
			intent.throttle = minf(float(intent.throttle), 0.3)
			intent.brake = maxf(float(intent.brake), 0.32 if speed > 10.0 else 0.0)
	if not staging:
		keep_clear(car,others,fwd,intent)
	intent.boost=absf(error)<.09 and curvature<.008 and speed>12 and float(profile.aggression)>.7
	stuck=stuck+dt if speed<1.0 or absf(error)>2.5 else maxf(0,stuck-dt*2)
	reset_requested=false
	reset_reason=""
	mode="FOLLOW"
	if stuck>2.0:
		mode="RECOVER"
		intent.throttle=0.0
		intent.brake=1.0
		intent.steer=-signf(error)
	if stuck>5.0 or missed_gate:
		reset_requested=true
		reset_reason="missed_gate" if missed_gate else "stuck"
		recoveries+=1
		stuck=0.0
		previous_s=-1.0
	cached=intent
	return intent

## Fastest speed from which every corner within braking range can still be made.
## Corners are measured over the same 75 px window as the immediate look-ahead; wet grip
## lowers both the corner speed and the braking rate, so the AI starts slowing earlier.
func braking_limit(track: RR_Track, speed: float, mu: float, look: float) -> float:
	var deceleration := maxf(2.0,mu*9.81*0.7)
	var horizon := clampf(speed*speed/(2.0*deceleration)*RR_VehicleModel.PPM+look,look,900.0)
	var limit := INF
	var distance := look+40.0
	while distance <= horizon:
		var before := track.sample(previous_s+distance-37.5)
		var after := track.sample(previous_s+distance+37.5)
		var bend := absf(wrapf(float(after.heading)-float(before.heading),-PI,PI))/15.0
		if bend > 0.002:
			var corner := sqrt(mu*9.81/bend)
			var room := maxf(0.0,distance-look)/RR_VehicleModel.PPM
			limit = minf(limit,sqrt(corner*corner+2.0*deceleration*room))
		distance += 40.0
	return limit

## Never steer into a car that is alongside; the car that is slightly behind eases off
## so one of them tucks in instead of both holding the same line and scraping.
func keep_clear(car: RR_Vehicle, others: Array[RR_Vehicle], forward: Vector2, intent: Dictionary) -> void:
	var size := RR_Catalog.vec(car.definition.size_px)
	for other in others:
		if other == car or not other.enabled or other.level != car.level or other.air > 0.0:
			continue
		var offset := other.position-car.position
		var other_size := RR_Catalog.vec(other.definition.size_px)
		var longitudinal := forward.dot(offset)
		var lateral := forward.cross(offset)
		if absf(longitudinal) > (size.x+other_size.x)*0.55 or absf(lateral) > (size.y+other_size.y)*0.5+10.0:
			continue
		# Positive steer turns right; a car on the right (positive lateral) blocks right turns.
		if lateral > 0.0:
			intent.steer = minf(float(intent.steer),-0.12)
		else:
			intent.steer = maxf(float(intent.steer),0.12)
		if longitudinal > 4.0:
			intent.throttle = float(intent.throttle)*0.5
			intent.boost = false

func traffic_speed_limit(car: RR_Vehicle, others: Array[RR_Vehicle], forward: Vector2, speed: float) -> float:
	var limit := INF
	var look := clampf(speed*4.0,58.0,140.0)
	var size := RR_Catalog.vec(car.definition.size_px)
	var deceleration := maxf(2.0,float(car.model.stats.brake)*0.45)
	for other in others:
		if other == car or not other.enabled or other.level != car.level:
			continue
		var offset := other.position-car.position
		var ahead := forward.dot(offset)
		if ahead <= 0.0 or ahead >= look:
			continue
		var other_size := RR_Catalog.vec(other.definition.size_px)
		var width := (size.y+other_size.y)*0.5+2.0
		if absf(forward.cross(offset)) >= width:
			continue
		var gap := ahead-(size.x+other_size.x)*0.5
		var braking_distance := maxf(0.0,gap-8.0)/RR_VehicleModel.PPM
		var lead_speed := maxf(0.0,other.model.velocity.dot(forward))
		limit = minf(limit,sqrt(lead_speed*lead_speed+2.0*deceleration*braking_distance))
	return limit
