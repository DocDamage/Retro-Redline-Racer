extends RefCounted
class_name RR_AIDriver
const TRAFFIC_REV := "traffic-3"
## Share of the surface grip the AI plans its corner speeds on.
const CORNER_MARGIN := 0.92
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
## Racecraft. Offsets are px from the route centreline along the racing line's normal;
## `line_weight` blends from the racing line (0) to `lane_offset` (1).
var lane_offset := 0.0
var line_weight := 0.0
var pass_target: RR_Vehicle = null
var pass_side := 0.0
var pass_timer := 0.0
var defend_timer := 0.0
var defend_cooldown := 0.0
var flick := 0.0
## Personality, derived from the rival profile in _init.
var follow_gap := 1.0
var eagerness := 1.5
var contact_ok := false
var drifter := false
var line_ref: RR_RacingLine
var current_offset := 0.0

func _init(index: int = 0, seed_value: int = 1) -> void:
	profile=RIVALS[posmod(index,RIVALS.size())].duplicate(true)
	rng.seed=seed_value+index*137
	derive_traits()

## Racecraft traits from the profile. Call again after changing the profile.
func derive_traits() -> void:
	var aggression := float(profile.aggression)
	# Aggressive drivers sit closer behind, try a pass with less of a speed advantage and,
	# for the Bruiser, accept rubbing instead of always backing out of it.
	follow_gap = lerpf(1.3,0.65,aggression)
	eagerness = lerpf(2.5,0.4,aggression)
	contact_ok = aggression >= 0.9
	drifter = str(profile.get("style","")) == "The Drifter"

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
	var line: RR_RacingLine = track.ai_line
	line_ref = line
	current_offset = float(line.locate(car.position,previous_s).offset)
	var look := clampf(28+speed*3.5,32,120)
	var ahead := track.sample(previous_s+look)
	# Corner speed comes from the racing line, which is straighter than the centreline.
	var curvature := line.curvature(previous_s+look+37.5)
	var wet := track.wetness
	var mu := RR_VehicleModel.grip_for(track.surface_at(car.position,car.level),wet,car.model.stats)*float(car.model.stats.mu)
	mu *= minf(track.grip_scale_at(car.position,car.level),track.grip_scale_at(ahead.p,car.level))
	# Drive a little under the limit: past the peak a sliding tire loses grip.
	mu *= CORNER_MARGIN
	var corner_speed := minf(sqrt(mu*9.81/maxf(curvature,.002)),braking_limit(track,speed,mu,look))
	target_speed=minf(float(car.model.stats.top),corner_speed)*float(profile.skill)*clampf(difficulty,.60,1.25)*lerpf(1.0,float(profile.wet),wet)
	target_speed*=lerpf(.72,1.0,car.model.tires)*lerpf(1.0,.92,float(profile.tire))
	pass_timer = maxf(0.0,pass_timer-dt)
	defend_timer = maxf(0.0,defend_timer-dt)
	defend_cooldown = maxf(0.0,defend_cooldown-dt)
	think-=dt
	if think<=0:
		think=float(profile.reaction)
		last_error=rng.randf_range(-1,1)*(1.0-float(profile.consistency))*.28
		racecraft(car,track,others,fwd,speed,look)
	var target_s := previous_s+look
	var on_line := line.offset_at(target_s)
	var room := line.room_at(target_s)
	var wanted := clampf(lerpf(on_line,lane_offset,line_weight),-room,room)
	target=line.point_at(target_s)+line.normal_at(target_s)*(wanted-on_line)
	var tangent := Vector2.from_angle(float(ahead.heading))
	if staging and past_gate < 10.0:
		var route_tangent := Vector2.from_angle(float(proj.heading))
		var lane_offset_grid := clampf(route_tangent.cross(car.position-Vector2(proj.p)),-24.0,24.0)
		target = Vector2(ahead.p)+Vector2(-tangent.y,tangent.x)*lane_offset_grid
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
	# Catch a slide: ease off the throttle while the rear is stepping out.
	var rear_slip := absf(float(car.model.telemetry.get("rear_slip",0.0)))
	if rear_slip > 0.16 and speed > 6.0 and not (drifter and flick > 0.0):
		intent.throttle = float(intent.throttle)*clampf(1.0-(rear_slip-0.16)*4.0,0.25,1.0)
		intent.boost = false
	if not staging:
		keep_clear(car,others,fwd,intent)
	intent.boost=absf(error)<.09 and curvature<.008 and speed>12 and float(profile.aggression)>.7
	# The Drifter flicks the handbrake into sharp corners and holds the slide on the throttle.
	if drifter and not staging:
		flick = maxf(0.0,flick-dt)
		if flick <= 0.0 and curvature > 0.035 and speed > 14.0 and absf(error) < 0.5 and rng.randf() < 0.04:
			flick = 0.14
		if flick > 0.0:
			intent.handbrake = true
			intent.brake = 0.0
			intent.steer = clampf(float(intent.steer)*1.25,-1.0,1.0)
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
		var bend := track.ai_line.curvature(previous_s+distance)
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
		# The Bruiser holds his line and leans on you instead of backing out.
		var push := 0.04 if contact_ok else 0.12
		if lateral > 0.0:
			intent.steer = minf(float(intent.steer),-push)
		else:
			intent.steer = maxf(float(intent.steer),push)
		if longitudinal > 4.0 and not contact_ok:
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
		if other.position.distance_squared_to(car.position) > (look+40.0)*(look+40.0):
			continue
		# Measured along the track, so a car ahead round a bend still counts as ahead.
		var other_size := RR_Catalog.vec(other.definition.size_px)
		var spot := locate_other(other)
		var ahead: float = spot.gap
		if ahead <= 0.0 or ahead >= look:
			continue
		if not in_path(float(spot.offset),float(spot.s),(size.y+other_size.y)*0.5+3.0):
			continue
		var gap := ahead-(size.x+other_size.x)*0.5
		var margin := 8.0*follow_gap
		var lead_speed := maxf(0.0,other.model.velocity.dot(forward))
		if gap < margin:
			# Too close: drop back instead of sitting on the bumper.
			limit = minf(limit,maxf(0.0,lead_speed-(margin-gap)*0.25))
			continue
		var braking_distance := (gap-margin)/RR_VehicleModel.PPM
		limit = minf(limit,sqrt(lead_speed*lead_speed+2.0*deceleration*braking_distance))
	return limit

## Another car's place relative to this one along the route: its route distance, its
## offset from the centreline and how far ahead of this car it is (negative behind).
func locate_other(other: RR_Vehicle) -> Dictionary:
	var spot: Dictionary = line_ref.locate(other.position,previous_s)
	var gap := float(spot.s)-previous_s
	if line_ref.closed:
		gap = wrapf(gap,-line_ref.route_length*0.5,line_ref.route_length*0.5)
	spot.gap = gap
	return spot

## Whether a car at this offset sits in the band this car sweeps between where it is
## now and where it plans to be at route distance s.
func in_path(offset: float, s: float, half_band: float) -> bool:
	var plan := planned_offset(s)
	var low := minf(current_offset,plan)-half_band
	var high := maxf(current_offset,plan)+half_band
	return offset > low and offset < high

## The offset this car means to hold at route distance s.
func planned_offset(s: float) -> float:
	return lerpf(line_ref.offset_at(s),lane_offset,line_weight)

## Decides, a few times a second, whether to hold the racing line, line up a pass on the
## car ahead, or cover the inside against a car closing from behind.
func racecraft(car: RR_Vehicle, track: RR_Track, others: Array[RR_Vehicle], fwd: Vector2, speed: float, look: float) -> void:
	var line: RR_RacingLine = track.ai_line
	var size := RR_Catalog.vec(car.definition.size_px)
	var ahead_car: RR_Vehicle = null
	var ahead_gap := INF
	var attacker: RR_Vehicle = null
	var attacker_gap := INF
	var my_offset := current_offset
	var passing_alongside := false
	for other in others:
		if other==car or not other.enabled or other.level != car.level or other.air > 0.0:
			continue
		if other.position.distance_squared_to(car.position) > 140.0*140.0:
			continue
		var spot := locate_other(other)
		var gap: float = spot.gap
		var other_size := RR_Catalog.vec(other.definition.size_px)
		if other == pass_target and absf(gap) < (size.x+other_size.x)*0.5+12.0:
			passing_alongside = true
		if gap > 0.0 and gap < 95.0 and in_path(float(spot.offset),float(spot.s),(size.y+other_size.y)*0.5+10.0) and gap < ahead_gap:
			ahead_car = other
			ahead_gap = gap
		elif gap < -(size.x+other_size.x)*0.5-12.0 and gap > -80.0 and absf(float(spot.offset)-my_offset) < 12.0 and -gap < attacker_gap:
			# Only a car still tucked in behind is worth covering; one already pulled out has committed.
			attacker = other
			attacker_gap = -gap
	# Finish a pass before rejoining the line: hold the lane until clear of the other car.
	if passing_alongside:
		# Keep the gap to the car being passed as it moves; if it closes the door, hold
		# where we are instead of steering into it.
		var spot := locate_other(pass_target)
		var clearance := (size.y+RR_Catalog.vec(pass_target.definition.size_px).y)*0.5+7.0
		var room_there := line.room_at(float(spot.s))
		var lane := clampf(float(spot.offset)+pass_side*clearance,-room_there,room_there)
		lane_offset = lane if absf(lane-float(spot.offset)) >= clearance-3.0 else my_offset
		line_weight = 1.0
		return
	if ahead_car != null:
		var closing := speed-maxf(0.0,ahead_car.model.velocity.dot(fwd))
		var stopped := ahead_car.model.velocity.length() < 1.0
		var committed := pass_timer > 0.0 and pass_target == ahead_car
		if stopped or committed or closing > eagerness:
			var spot := locate_other(ahead_car)
			var their_s: float = spot.s
			var their_offset: float = spot.offset
			if not committed:
				# Prefer the inside of the next corner, unless the other side has much more room.
				var apex := line.offset_at(previous_s+look+90.0)
				var room := line.room_at(their_s)
				var plus := room-their_offset
				var minus := room+their_offset
				var inside := signf(apex) if absf(apex) > 8.0 else 0.0
				pass_side = 1.0 if plus+inside*18.0 > minus-inside*18.0 else -1.0
				pass_target = ahead_car
				pass_timer = 1.8
			var clearance := (size.y+RR_Catalog.vec(ahead_car.definition.size_px).y)*0.5+7.0
			var room_there := line.room_at(their_s)
			var lane := clampf(their_offset+pass_side*clearance,-room_there,room_there)
			if absf(lane-their_offset) < clearance-3.0:
				# No room on that side: try the other, or sit in behind.
				pass_side = -pass_side
				lane = clampf(their_offset+pass_side*clearance,-room_there,room_there)
			if absf(lane-their_offset) >= clearance-3.0:
				lane_offset = lane
				line_weight = 1.0
				defend_timer = 0.0
				return
			pass_timer = 0.0
	pass_target = null
	if defend_timer > 0.0:
		return
	if attacker != null and defend_cooldown <= 0.0:
		var closing := attacker.model.velocity.dot(fwd)-speed
		if closing > 0.5 and rng.randf() < float(profile.defense)*0.6:
			# One move to cover the inside of the next corner, then hold it.
			var apex := line.offset_at(previous_s+look+90.0)
			if absf(apex) > 8.0:
				lane_offset = signf(apex)*line.limit*0.6
				line_weight = 1.0
				defend_timer = 1.4
				defend_cooldown = 4.0
				return
	# Drift back to the line rather than cutting straight across.
	line_weight = move_toward(line_weight,0.0,0.15)
