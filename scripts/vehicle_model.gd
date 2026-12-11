extends RefCounted
class_name RR_VehicleModel
## SI units, +X local forward, +Y local right. Pure simulation: use identical step in lab and races.
const G := 9.81
const PPM := 5.0
const RATIOS := [3.5, 2.2, 1.55, 1.19, 0.94, 0.75]
var stats: Dictionary
var velocity := Vector2.ZERO # world m/s
var heading := 0.0
var yaw := 0.0
var gear := 1
var rpm := 900.0
var previous_ax := 0.0
var boost := 100.0
var tires := 1.0
var health := 1.0
var shift_timer := 0.0
var reverse_timer := 0.0
var telemetry: Dictionary = {}

func _init(spec: Dictionary = {}) -> void:
	stats = spec.duplicate(true)

func reset(angle: float = 0.0, full: bool = true) -> void:
	heading = angle
	velocity = Vector2.ZERO
	yaw = 0.0
	previous_ax = 0.0
	gear = 1
	rpm = 900.0
	reverse_timer = 0.0
	shift_timer = 0.0
	if full:
		boost = 100.0
		tires = 1.0
		health = 1.0

static func intent() -> Dictionary:
	return {"throttle":0.0,"brake":0.0,"steer":0.0,"handbrake":false,"boost":false,"shift":0,"manual":false,"abs":true,"tcs":true,"absolute":false,"angle":0.0}

## Base friction per surface. Snow and ice answer to winter tires and studs rather than to
## knobbly off-road tires; rain does not change them. Mud is rain-filled dirt.
const SURFACE_MU := {"asphalt":1.0,"dirt":0.68,"grass":0.48,"sand":0.40,"snow":0.42,"ice":0.17,"mud":0.42,"offtrack":0.32}
## Extra rolling resistance from soft surfaces, in m/s² at speed.
const SURFACE_DRAG := {"snow":0.35,"mud":0.8}

static func surface_mu(name: String, wetness: float, loose: float, snow_grip: float = 1.0, ice_grip: float = 1.0) -> float:
	var base: float = SURFACE_MU.get(name,0.32)
	if name == "snow":
		return minf(0.92, base * lerpf(1.0,loose,0.5) * snow_grip)
	if name == "ice":
		return minf(0.85, base * ice_grip)
	if name != "asphalt":
		base = minf(0.92, base * loose)
	return base * lerpf(1.0, 0.72 if name == "asphalt" else (0.85 if name == "mud" else 0.8), clampf(wetness,0.0,1.0))

## Surface friction for a vehicle's tires, including winter compounds and studs.
static func grip_for(name: String, wetness: float, stats: Dictionary) -> float:
	return surface_mu(name,wetness,float(stats.get("loose_grip",1.0)),float(stats.get("snow_grip",1.0)),float(stats.get("ice_grip",1.0)))

static func tire_force(fx: float, fy: float, limit: float) -> Vector2:
	return Vector2(fx, fy).limit_length(maxf(0.0,limit))

## How much grip is lost once a tire slides well past its peak. Paved surfaces fall off
## more sharply than loose ones, where a sliding tire keeps digging in.
const SLIDE_LOSS := {"asphalt":0.22,"dirt":0.12,"grass":0.12,"sand":0.10,"snow":0.10,"mud":0.10,"ice":0.08,"offtrack":0.12}

## Front lateral grip curve, as a fraction of the friction limit, for slip x = slip angle /
## the angle where the linear force would reach the limit. It follows the linear force at
## small slip, rounds over to a peak around x = 1.4, then falls away as the tire slides.
static func slip_curve(x: float, loss: float) -> float:
	x = absf(x)
	var rise := x/pow(1.0+pow(x,8.0),0.125)
	return rise*(1.0-loss*smoothstep(1.4,3.5,x))

## Grip still available to an axle sliding at slip x, as a fraction of its friction limit.
static func slide_grip(x: float, loss: float) -> float:
	return 1.0-loss*smoothstep(1.4,3.5,absf(x))

func step(input: Dictionary, front_surface: String, rear_surface: String, wet: float, dt: float, draft: float = 0.0, front_grip: float = 1.0, rear_grip: float = 1.0) -> Vector2:
	var fwd := Vector2.from_angle(heading)
	var right := fwd.orthogonal() * -1.0 # Vector2.orthogonal is (y,-x); local right is (-y,x).
	var u := velocity.dot(fwd)
	var v := velocity.dot(right)
	var speed := velocity.length()
	var throttle := clampf(float(input.get("throttle",0)),0,1)
	var brake := clampf(float(input.get("brake",0)),0,1)
	var steer := clampf(float(input.get("steer",0)),-1,1)
	var mass := float(stats.mass)
	var wb := float(stats.wheelbase)
	var front := float(stats.front_weight)
	var lf := wb * (1.0-front)
	var lr := wb * front
	var bike := bool(stats.bike)
	if input.get("absolute",false):
		steer = clampf(wrapf(float(input.angle)-heading,-PI,PI)*1.5,-1,1)
	var delta := steer * deg_to_rad(float(stats.steer_deg)) * lerpf(1.0,0.40,clampf(speed/float(stats.top),0,1))
	if bike:
		# Lean proxy and countersteer transient; narrower and less stable than four-wheel vehicles.
		delta *= lerpf(1.0,0.72,clampf(speed/30.0,0,1))
	if brake > 0.1 and absf(u) < 0.7 and throttle < 0.1:
		reverse_timer += dt
	elif brake < 0.1 or throttle > 0.1:
		reverse_timer = 0.0
	var reversing := reverse_timer > 0.25 or (u < -0.7 and brake > 0.1 and throttle < 0.1)
	if reversing:
		gear = -1
	elif gear < 1:
		gear = 1
	var final_drive := float(stats.get("final_drive",1.0))
	shift_timer = maxf(0.0,shift_timer-dt)
	if gear > 0:
		var ratio := float(RATIOS[gear-1])*final_drive
		rpm = clampf(900.0 + absf(u)*ratio*78.0,900,7600)
		if not stats.electric and shift_timer <= 0.0:
			var change := int(input.get("shift",0)) if input.get("manual",false) else (1 if rpm>6800 else (-1 if rpm<2600 else 0))
			var next := clampi(gear+change,1,RATIOS.size())
			if next != gear:
				gear = next
				shift_timer = 0.18
	else:
		rpm = clampf(900+absf(u)*220,900,6000)
	var torque := 1.0 if stats.electric else lerpf(0.70,1.06,1.0-absf(rpm-4600.0)/4600.0) * lerpf(1.0,0.68,float(maxi(gear,1)-1)/5.0)
	var request := throttle * float(stats.accel) * torque * health * (0.55 if shift_timer>0 else 1.0)
	if input.get("launch",false) and u >= 0.0 and speed < 10.0:
		request *= lerpf(1.16,1.0,speed/10.0)
	if brake > 0.0:
		request = -float(stats.brake)*brake*signf(u) if absf(u)>0.3 else 0.0
	if reversing:
		request = -float(stats.accel)*0.42*brake
	elif u < -0.35 and throttle > 0.0:
		request = float(stats.brake)*throttle
	var boosting: bool = input.get("boost",false) and boost>0.0 and throttle>0.1 and brake<0.1 and u>=0.0
	if boosting:
		request += float(stats.get("boost_power",4.0))
		boost = maxf(0.0,boost-35.0*dt)
	else:
		boost = minf(100.0,boost+float(stats.get("boost_regen",8.0))*dt)
	# All-weather tires feel less of the track's wetness; values below 1.0 feel more of it.
	var wet_feel := clampf(wet/maxf(0.5,float(stats.get("wet_grip",1.0))),0.0,1.0)
	# Axle vertical loads: longitudinal transfer + speed-dependent aero load.
	var cg := float(stats.get("cg_height",0.48 if not bike else 0.62))
	var down := float(stats.downforce)*mass*speed*speed
	var nf := clampf(mass*G*front - mass*previous_ax*cg/wb + down*front, mass*G*0.12, mass*G*0.88+down)
	var nr := maxf(mass*G+down-nf,mass*G*0.12)
	var muf := float(stats.mu)*grip_for(front_surface,wet_feel,stats)*lerpf(0.62,1.0,tires)*front_grip
	var mur := float(stats.mu)*grip_for(rear_surface,wet_feel,stats)*lerpf(0.62,1.0,tires)*rear_grip
	var hand: bool = input.get("handbrake",false)
	if hand:
		mur *= 0.50
	# Use slip angles and combined friction limits; denominator smooths the standstill singularity.
	var af := atan2(v+lf*yaw,maxf(absf(u),2.0))-delta*signf(u if absf(u)>0.1 else ( -1.0 if reversing else 1.0))
	var ar := atan2(v-lr*yaw,maxf(absf(u),2.0))
	var stiffness := 6.0 if bike else 7.5
	# At parking speeds the kinematic steering model supplies yaw. Fade the
	# slip forces in as the tires roll so steering at rest cannot consume grip.
	var slip_weight := smoothstep(0.0, 3.0, absf(u))
	# Slip measured against the angle where the linear force would reach the limit.
	var xf := af*stiffness/maxf(muf,0.05)
	var loss_f := float(SLIDE_LOSS.get(front_surface,0.12))
	var fyf := -signf(af)*muf*nf*slip_curve(xf,loss_f)*slip_weight
	# The rear keeps a plain saturating curve, so slides settle instead of snapping into a
	# spin. Only the steered front tire has a peak: too much lock scrubs the front wide,
	# and steering back toward the slide brings its grip back.
	var fyr := -ar*nr*stiffness*slip_weight
	var bias := clampf(float(stats.get("brake_bias",0.62)),0.35,0.75) if brake>0.1 and not reversing else float(stats.front_drive)
	# AWD split can redistribute longitudinal demand when one axle has spare traction.
	var fx_total := request*mass
	var fxf := fx_total*bias
	var fxr := fx_total*(1-bias)
	if hand and u>0.1:
		fxr -= mass*2.8
	if input.get("abs",true) and brake>0.1 and not reversing:
		fxf = clampf(fxf,-muf*nf*.90,muf*nf*.90)
		fxr = clampf(fxr,-mur*nr*.90,mur*nr*.90)
	if input.get("tcs",true) and throttle>0.1:
		fxf = minf(fxf,muf*nf*.95)
		fxr = minf(fxr,mur*nr*.95)
	var tf := tire_force(fxf,fyf,muf*nf*slide_grip(xf,loss_f)).rotated(delta)
	var tr := tire_force(fxr,fyr,mur*nr)
	# Semi-implicit yaw integrator. A low-speed bicycle blend avoids oscillating when parking.
	var inertia := mass*wb*wb*(0.24 if bike else 0.29)
	var target_yaw := u/wb*tan(delta)
	var dyn_yaw := clampf(yaw + (lf*tf.y-lr*tr.y)/inertia*dt,-3.8,3.8)
	yaw = lerpf(target_yaw,dyn_yaw,smoothstep(2.0,6.0,absf(u)))
	var aero := float(stats.accel)*0.40*pow(speed/maxf(1.0,float(stats.top)),2)*(1.0-clampf(draft,0,0.35))
	# Low grip on loose ground means the tires dig in and drag; ice is slippery, not soft.
	var loose_drag := 0.04 if front_surface == "ice" and rear_surface == "ice" else (1.0-minf(1.0,minf(muf,mur)))*0.65
	var soft := (float(SURFACE_DRAG.get(front_surface,0.0))+float(SURFACE_DRAG.get(rear_surface,0.0)))*0.5
	var drag := (0.22 + aero + loose_drag + soft)*clampf(u / 0.5, -1.0, 1.0)
	var ax := (tf.x+tr.x)/mass-drag
	var ay := (tf.y+tr.y)/mass
	var new_u := u+ax*dt
	if not reversing and brake>0 and signf(new_u)!=signf(u):
		new_u = 0.0
	if not reversing and throttle>0.0 and u<0 and new_u>0:
		new_u = 0.0
	# Soft ground caps top speed by how much it bogs the tires down. Ice does not bog: there,
	# traction alone limits how fast a car can get going, and a moving car keeps its speed.
	var bog := 1.0 if front_surface == "ice" and rear_surface == "ice" else lerpf(0.55,1.0,minf(1.0,minf(muf,mur)/float(stats.mu)))
	var top := float(stats.top) * (1.12 if boosting else 1.0) * bog
	if new_u>top:
		new_u = move_toward(new_u,top,9.0*dt)
	new_u = maxf(new_u,-8.0)
	# At parking speed reduce sideways chatter; at speed preserve momentum and slip.
	var new_v := v+ay*dt
	if speed<1.5:
		new_v = move_toward(new_v,0.0,5.0*dt)
	if absf(new_u)<0.1 and throttle<0.1 and not reversing:
		new_u = 0.0
	velocity = fwd*new_u + right*new_v
	heading = wrapf(heading+yaw*dt,-PI,PI)
	previous_ax = ax
	tires = maxf(0.15,tires-(absf(af)+absf(ar))*speed*0.000018*float(stats.get("tire_wear",1.0))*dt)
	telemetry = {"speed_kmh":velocity.length()*3.6,"u":new_u,"v":new_v,"yaw":yaw,"rpm":rpm,"gear":gear,"front_load":nf,"rear_load":nr,"front_force":tf,"rear_force":tr,"front_slip":af,"rear_slip":ar,"front_mu":muf,"rear_mu":mur,"boost":boost,"tires":tires,"health":health,"surface":front_surface,"steer":delta,"throttle":throttle,"brake":brake}
	telemetry.boosting = boosting
	return velocity*PPM*dt

## Airborne step after a jump: no tire forces, gentle air drag, the car keeps spinning slowly.
func coast(dt: float) -> Vector2:
	velocity *= 1.0-0.08*dt
	heading = wrapf(heading+yaw*dt,-PI,PI)
	yaw *= 1.0-0.6*dt
	boost = minf(100.0,boost+float(stats.get("boost_regen",8.0))*dt)
	telemetry.speed_kmh = velocity.length()*3.6
	telemetry.surface = "air"
	telemetry.front_slip = 0.0
	telemetry.rear_slip = 0.0
	telemetry.boosting = false
	return velocity*PPM*dt

func impact(normal: Vector2, other_velocity: Vector2 = Vector2.ZERO, lever: Vector2 = Vector2.ZERO, other_mass: float = INF, damage: bool = true) -> Vector2:
	var closing := (velocity-other_velocity).dot(normal)
	if closing>=0.0:
		return Vector2.ZERO
	var mass := float(stats.mass)
	var j := -(1.15)*closing/(1.0/mass+(0.0 if is_inf(other_mass) else 1.0/other_mass))
	var impulse := normal*j
	velocity += impulse/mass
	yaw = clampf(yaw+lever.cross(impulse)/(mass*pow(float(stats.wheelbase),2)*0.29),-3.8,3.8)
	if damage:
		health = maxf(0.35,health-maxf(0.0,-closing-3.0)*0.013/maxf(0.4,float(stats.get("durability",1.0))))
	return -impulse
