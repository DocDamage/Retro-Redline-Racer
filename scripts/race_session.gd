extends Node2D
class_name RR_RaceSession
signal completed(result: Dictionary)
signal audio_cue(cue: String)
const PHYSICS_REV := "axle-3"
const DRIFT_RULE_REV := "drift-chain-2"
var catalog: RR_Catalog
var track: RR_Track
var vehicles: Array[RR_Vehicle] = []
var drivers: Dictionary = {}
var progress: Dictionary = {}
var router := RR_InputRouter.new()
var state := "GRID"
var mode := "circuit"
var target_laps := 3
var timer := 0.0
var countdown := 3.0
var finish_grace := 0.0
var finish_order: Array[String] = []
var run_id := ""
var seed_value := 1
var difficulty := 1.0
var player_count := 1
var paused := false:
	set(value):
		paused = value
		if paused:
			router.stop_rumble()
var max_time := 300.0
var reset_delay := 2.0
var next_elimination := 25.0
var replay: Array = []
var sample_accum := 0.0
var record_replay := true
var records_eligible := true
var result: Dictionary = {}
var lap_events: Array = []
var day_mod: CanvasModulate
var session_context := "quick"
var weather_target := 0.0
var weather_mode := "fixed"
var initial_wetness := 0.0
## Changing weather: race-clock times when rain begins and stops (INF when it never stops).
var rain_starts := INF
var rain_ends := INF
var camera_targets: Array[RR_Vehicle] = []
var debug := false
var effects: RR_RaceFX
var lighting: RR_RaceLighting
var life: RR_TrackLife
var mood := "day"
var stop_box := Rect2()
var run_config: Dictionary
var pit_service_time: Dictionary = {}
const PIT_SERVICE_SECONDS := 3.0
## Pursuit: survive this long to escape. A police car alongside a slow player fills the
## bust meter in BUST_SECONDS; driving away drains it.
const PURSUIT_SECONDS := 150.0
const BUST_SECONDS := 2.5
const BUST_RANGE := 40.0
const POLICE_VEHICLE := "Pony_Fastback_70s"
const POLICE_LOOK := {"paint":12,"finish":1,"stripes":5,"stripe_color":0,"wing":0,"roundel":1,"light_bar":1,"underglow":0,"smoke":0,"nitro":0,"headlights":1}
## Checkpoint: the clock starts here and every checkpoint adds time for the next stretch.
const CHECKPOINT_START := 24.0
const CHECKPOINT_EVERY := 4
const PIT_SPEED_LIMIT := 2.5
const PIT_RULE_REV := "pit_lane_v2"
var last_impact_audio := -1.0
var last_countdown_beat := -1
var launch_armed: Dictionary = {}
var steering_assist := false
## Keyboard steering position per player slot, ramped rather than full lock at a tap.
var key_steer: Dictionary = {}
var launch_control := false
## Optional catch-up: rivals far ahead of the leading player ease off and those far behind
## push a little harder. Off by default and never used in career or license runs.
var catch_up := false

func setup(assets: RR_Catalog, track_data: Dictionary, config: Dictionary) -> bool:
	catalog=assets
	run_config=config.duplicate(true)
	router.abs_enabled = bool(config.get("abs",true))
	router.tcs_enabled = bool(config.get("tcs",true))
	steering_assist = bool(config.get("steering_assist",false))
	launch_control = bool(config.get("launch_control",false))
	catch_up = bool(config.get("catch_up",false))
	mode=str(config.get("mode","circuit"))
	if mode!="lab" and not RR_TrackLibrary.race_modes(track_data).has(mode):
		return false
	target_laps=clampi(int(config.get("laps",3)),1,99)
	if mode in ["drag","elimination","rally"]:
		target_laps = 1
	seed_value=int(config.get("seed",1))
	difficulty=clampf(float(config.get("difficulty",1)),.6,1.12)
	max_time=clampf(float(config.get("max_time",300)),15,3600)
	reset_delay = clampf(float(config.get("reset_delay",0.0 if mode == "lab" else 2.0)),0.0,10.0)
	player_count=clampi(int(config.get("players",1)),0,2)
	session_context=str(config.get("context","quick"))
	if session_context == "license" and config.has("stop_box"):
		var stop: Array = config.stop_box
		stop_box = Rect2(float(stop[0]),float(stop[1]),float(stop[2]),float(stop[3]))
	run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	track=RR_Track.new()
	add_child(track)
	if not track.setup(track_data,catalog):
		return false
	weather_mode = resolve_weather(str(config.get("weather_mode","fixed")),seed_value)
	initial_wetness = clampf(float(config.get("wetness",0)),0,1)
	weather_target = 1.0 if weather_mode == "rain" else (0.0 if weather_mode in ["clear","changing"] else initial_wetness)
	if weather_mode == "changing":
		# A front rolls in partway through and may pass again before the end.
		var front := RandomNumberGenerator.new()
		front.seed = hash([seed_value,"front"])
		var expected := max_time if mode in ["drift","elimination"] else float(target_laps)*55.0
		rain_starts = clampf(expected*front.randf_range(0.2,0.45),12.0,max_time*0.6)
		rain_ends = rain_starts+expected*front.randf_range(0.35,0.7) if front.randf() < 0.5 else INF
	track.wetness = initial_wetness
	# A race that starts wet starts with the puddles that rain would already have left.
	track.puddle_level = RR_Puddles.target_level(initial_wetness)
	track.rain_intensity = rain_intensity()
	track.update_weather()
	effects=RR_RaceFX.new()
	effects.z_index=-1
	add_child(effects)
	effects.configure(catalog)
	day_mod = CanvasModulate.new()
	add_child(day_mod)
	lighting = RR_RaceLighting.new()
	add_child(lighting)
	life = RR_TrackLife.new()
	add_child(life)
	life.setup(self)
	var selected: Array = config.get("vehicle_ids",["Hachiroku_Drifter"])
	var liveries: Array = config.get("liveries",["default"])
	var visual_roster: Array = config.get("visual_roster",[])
	var count := clampi(int(config.get("count",8)),maxi(player_count,1),track_data.grid.size())
	if mode == "elimination":
		if track_data.grid.size() < 2:
			return false
		count = maxi(count,2)
	if mode in ["lab","time_trial","checkpoint"]:
		count=maxi(1,player_count) if mode == "checkpoint" else 1
	if mode == "pursuit":
		# The players run; everyone else on the grid is a police interceptor.
		count = maxi(count,player_count+1)
	if mode == "drag":
		count = mini(count,2)
	if mode=="lab":
		count=maxi(player_count,1)
	if not visual_roster.is_empty():
		if session_context != "replay" or visual_roster.size() > track_data.grid.size():return false
		count = visual_roster.size()
	var ids: Array[int] = []
	for d in config.get("devices",[-1]):
		ids.append(int(d))
	if player_count>0 and (ids.size()<player_count or not router.assign(ids)):
		return false
	for i in range(count):
		var ai := RR_AIDriver.new(i-player_count,seed_value)
		var player := i<player_count
		if not player and i-player_count >= RR_AIDriver.RIVALS.size() and config.get("opponents",[]).is_empty():
			var guest_number := floori(float(i-player_count)/RR_AIDriver.RIVALS.size())+1
			ai.profile.name = "%s #%d" % [ai.profile.name,guest_number]
		var vid := str(selected[mini(i,selected.size()-1)]) if player or config.get("spec_race",false) else str(ai.profile.vehicle)
		if mode == "pursuit" and not player:
			vid = POLICE_VEHICLE
			ai.profile.name = "Unit %d" % (i-player_count+1)
			ai.profile.aggression = 1.0
		if not player and config.has("opponents") and not config.opponents.is_empty():
			var wanted: String=str(config.opponents[(i-player_count)%config.opponents.size()])
			for rival: Dictionary in RR_AIDriver.RIVALS:
				if rival.name==wanted:
					ai.profile=rival.duplicate(true)
					if not config.get("spec_race",false):vid=str(rival.vehicle)
					break
		if not player and config.has("eligible_vehicles") and not config.eligible_vehicles.is_empty() and not config.eligible_vehicles.has(vid):
			vid=str(config.eligible_vehicles[(i-player_count)%config.eligible_vehicles.size()])
		var visual: Dictionary = visual_roster[i] if not visual_roster.is_empty() else {}
		if not visual.is_empty():vid = visual.vehicle
		var definition := catalog.definition(vid)
		if definition.is_empty():
			return false
		if config.has("builds") and ((player and config.builds.size()>i) or config.get("spec_race",false)):
			definition.stats=config.builds[mini(i,config.builds.size()-1)].duplicate(true)
		elif winter_course(track_data) != "":
			# Without a career build, everyone starts a winter course on winter tires, with studs
			# when there is ice. Career drivers bring the tires they bought.
			definition.stats = winter_fit(definition.stats,winter_course(track_data))
		var chosen := str(liveries[mini(i,liveries.size()-1)]) if player else "default"
		if not player and session_context == "quick" and config.get("opponents",[]).is_empty() and not config.get("spec_race",false):
			var available: Array = definition.liveries.keys()
			available.sort()
			chosen = str(available[posmod(seed_value+i,available.size())])
		if not visual.is_empty():chosen = visual.livery
		var v := RR_Vehicle.new()
		if not v.setup(definition,chosen,catalog,track,str(visual.get("id","racer_%02d"%i))):
			v.free()
			return false
		var looks: Array = config.get("cosmetics",[])
		var look: Dictionary = RR_Customs.defaults()
		if not visual.is_empty():
			look = RR_Customs.normalize(visual.get("cosmetics",{}))
		elif player and looks.size() > i:
			look = RR_Customs.normalize(looks[i])
		elif mode == "pursuit" and not player:
			look = POLICE_LOOK.duplicate()
		elif not player and session_context == "quick" and not config.get("spec_race",false):
			look = ai_cosmetics(seed_value,i,str(definition.family))
		v.set_cosmetics(look)
		add_child(v)
		vehicles.append(v)
		var slot: Dictionary = track_data.grid[i]
		v.spawn(RR_Catalog.vec(slot.p),float(slot.heading))
		v.damage_enabled=bool(config.get("damage",true))
		if player and config.has("condition"):v.model.health=clampf(float(config.condition),.35,1.0)
		if player:
			camera_targets.append(v)
		else:
			ai.derive_traits()
			drivers[v.id]=ai
		progress[v.id]={"id":v.id,"name":"Player %d"%(i+1) if player else str(ai.profile.name),"player":player,"laps":0,"valid_laps":0,"next_gate":0,"started":false,"lap_start":0.0,"best":null,"valid":true,"score":0.0,"chain":0.0,"chain_grace":0.0,"drift_frontier":0.0,"drift_impacts":0,"sectors":[],"status":"ACTIVE","time":null,"segment_s":-1.0,"rank_s":-1.0,"resets":0,"last_gate":-1,"vehicle":vid,"livery":chosen}
		if not RR_Customs.is_stock(look):
			progress[v.id].cosmetics = look
		progress[v.id].sector_times = []
		if mode == "checkpoint" and player:progress[v.id].time_left = CHECKPOINT_START
		progress[v.id].best_sectors = []
		if not visual.is_empty():
			progress[v.id].merge(visual,true)
			v.enabled = false
			v.collision_layer = 0
			v.collision_mask = 0
	if mode=="lab":
		state="RUNNING"
	else:
		state="COUNTDOWN"
	if session_context == "replay":
		state = "RESULTS"
		record_replay = false
	if config.get("fast_start",false):
		countdown=0.0
	if camera_targets.is_empty():
		camera_targets.append(vehicles[0])
	set_mood(str(config.get("mood", "night" if config.get("night",false) else "day")))
	return true

## Quick Race rivals get a deterministic custom look so a full grid is not all factory paint.
static func ai_cosmetics(seed_number: int, slot: int, family: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_number,slot,"look"])
	var look := RR_Customs.defaults()
	if rng.randf() < 0.45:
		look.paint = rng.randi_range(1,RR_Customs.OPTIONS.paint.size()-1)
	if rng.randf() < 0.35:
		look.finish = rng.randi_range(1,3)
	if rng.randf() < 0.3:
		look.stripes = rng.randi_range(1,4)
		look.stripe_color = rng.randi_range(0,RR_Customs.STRIPE_COLORS.size()-1)
	if family in ["super","muscle","rally"] and rng.randf() < 0.3:
		look.wing = rng.randi_range(1,3)
	if family == "offroad" and rng.randf() < 0.35:
		look.light_bar = 1
	if family == "rally" and rng.randf() < 0.3:
		look.roundel = rng.randi_range(1,3)
	return look

func set_mood(value: String) -> void:
	mood = value if value in ["day","sunset","night"] else "day"
	day_mod.color = {"day":Color.WHITE,"sunset":Color(0.96,0.79,0.66),"night":Color(0.40,0.49,0.68)}[mood]
	if track == null:return
	track.sky_color = {"day":Color(0.62,0.7,0.8),"sunset":Color(0.85,0.6,0.45),"night":Color(0.12,0.14,0.22)}[mood]
	track.update_weather(timer)
	lighting.set_targets(camera_targets,effects.quality if mood == "night" else 0)
	lighting.set_traffic(vehicles,camera_targets,effects.quality if mood == "night" else 0)
	lighting.set_track_lamps(track,mood == "night" and effects.quality > 0)

## "ice" when a course has any ice, "snow" for snow without ice, otherwise "".
static func winter_course(data: Dictionary) -> String:
	var surfaces := [str(data.get("surface","")),str(data.get("ground",""))]
	for zone: Dictionary in data.get("zones",[]):surfaces.append(str(zone.get("surface","")))
	for cell: Array in data.get("paint_cells",[]):surfaces.append(str(cell[2]))
	if "ice" in surfaces:return "ice"
	return "snow" if "snow" in surfaces else ""

static func winter_fit(stats: Dictionary, kind: String) -> Dictionary:
	var fitted := stats.duplicate(true)
	RR_Career.apply_part(fitted,RR_Career.PARTS.snow_tires)
	if kind == "ice":
		RR_Career.apply_part(fitted,RR_Career.PARTS.studs_street)
	return fitted

static func resolve_weather(requested: String, seed_value_for_weather: int) -> String:
	if requested == "random":
		var weather_rng := RandomNumberGenerator.new()
		weather_rng.seed = seed_value_for_weather
		return "rain" if weather_rng.randi_range(0,1) == 1 else "clear"
	return requested if requested in ["clear","rain","changing"] else "fixed"

func raining_now() -> bool:
	return timer >= rain_starts and timer < rain_ends

func rain_intensity() -> float:
	if weather_mode == "rain":return 0.8
	if weather_mode == "clear":return 0.0
	if weather_mode == "changing":return 0.8 if raining_now() else 0.0
	return track.wetness

func weather_record_settings() -> Array:
	return [] if weather_mode == "fixed" else [weather_mode,initial_wetness]

func _physics_process(dt: float) -> void:
	if paused or state=="RESULTS" or vehicles.is_empty():
		return
	if state=="COUNTDOWN":
		var beat := ceili(countdown)
		if beat > 0 and beat != last_countdown_beat:
			last_countdown_beat = beat
			audio_cue.emit("countdown")
		countdown-=dt
		if countdown<=0.0:
			state="RUNNING"
			if launch_control:
				for slot in range(player_count):
					var arms: Dictionary = router.sample(slot)
					launch_armed[slot] = float(arms.throttle) >= 0.75 and float(arms.brake) >= 0.25
			audio_cue.emit("go")
			record_sample()
		return
	timer+=dt
	var player_impacts: Array[int] = []
	for slot in range(player_count):
		player_impacts.append(vehicles[slot].impacts)
	if weather_mode == "changing":
		var was := weather_target
		weather_target = 1.0 if raining_now() else 0.0
		if was != weather_target and player_count > 0:audio_cue.emit("weather")
		# Drying is slower than soaking.
		track.wetness=move_toward(track.wetness,weather_target,dt*(.1 if weather_target > track.wetness else .025))
	else:
		track.wetness=move_toward(track.wetness,weather_target,dt*.1)
	track.update_puddles(dt)
	track.rain_intensity = rain_intensity()
	track.update_weather(timer)
	update_rubber(dt)
	for i in range(vehicles.size()):
		var car := vehicles[i]
		var p: Dictionary = progress[car.id]
		if p.status!="ACTIVE":
			continue
		if timer < float(p.get("reset_until",0.0)):
			car.model.velocity = Vector2.ZERO
			continue
		var input: Dictionary
		if i<player_count:
			input=router.sample(i)
			if input.reset and reset_car(car,p):
				continue
			input.launch = timer < 0.9 and launch_armed.get(i,false) and float(input.brake) <= 0.1 and float(input.throttle) >= 0.75
			if steering_assist:assist_steering(car,p,input)
			if router.devices.size() > i and router.devices[i] < 0:shape_key_steering(i,car,input,dt)
		else:
			var ai: RR_AIDriver = drivers[car.id]
			input=ai.sample(car,track,vehicles,dt,difficulty*catch_up_scale(p),int(p.next_gate),not p.started)
			if ai.reset_requested and reset_car(car,p,ai.reset_reason):
				continue
			if mode == "pursuit":input = chase(car,input)
		var was_on_hazard := bool(car.model.telemetry.get("hazard",false))
		var previous_surface := str(car.model.telemetry.get("surface",""))
		car.drive(input,dt,draft_for(car))
		if i < player_count and not was_on_hazard and car.model.telemetry.get("hazard",false):
			audio_cue.emit("hazard")
		if i < player_count and previous_surface == "asphalt" and car.model.telemetry.get("surface","asphalt") != "asphalt" and car.model.velocity.length() > 4.0 and timer >= float(p.get("next_surface_sound",0.0)):
			p.next_surface_sound = timer+0.7
			audio_cue.emit("offroad")
		service_pit(car,dt)
		pit_limiter(car,p,dt)
		if mode!="lab":
			update_progress(car,p,dt)
		if mode == "checkpoint" and p.player and p.status == "ACTIVE":
			p.time_left = float(p.time_left)-dt
			if float(p.time_left) <= 0.0:
				p.time_left = 0.0
				p.time_up = true
				mark(car.id,"DNF")
	for slot in range(player_count):
		if vehicles[slot].impacts > player_impacts[slot]:
			router.rumble_impact(slot)
			if timer-last_impact_audio >= 0.18:
				last_impact_audio = timer
				audio_cue.emit(vehicles[slot].impact_cue)
	if mode == "pursuit":update_pursuit(dt)
	effects.update_effects(vehicles,dt)
	if mood == "night" and effects.quality > 0:
		lighting.set_targets(camera_targets,effects.quality)
		lighting.set_traffic(vehicles,camera_targets,effects.quality)
	if mode=="elimination" and timer>=next_elimination:
		var knockout_time := next_elimination
		next_elimination+=25.0
		var active := ranking().filter(func(p: Dictionary) -> bool: return p.status=="ACTIVE")
		if active.size()>1:
			mark(str(active.back().id),"ELIMINATED",knockout_time)
		if active.size() <= 2 and not active.is_empty():
			mark(str(active.front().id),"FINISHED",knockout_time)
	if mode=="drift" and timer>=max_time:
		for car in vehicles:
			var p: Dictionary = progress[car.id]
			if p.status=="ACTIVE":
				finish_drift(car,p)
	if mode!="lab":
		var active_count := 0
		var player_finished := false
		for p: Dictionary in progress.values():
			if p.status=="ACTIVE":
				active_count+=1
			elif p.player:
				player_finished=true
		if player_finished:
			finish_grace+=dt
		if active_count==0 or timer>=max_time or (finish_grace>=45.0 and mode not in ["drift","elimination"]):
			for p: Dictionary in progress.values():
				if p.status=="ACTIVE":
					mark(p.id,"DNF")
			finalize()
	if state == "RUNNING" and record_replay and replay.size() < RR_Replay.MAX_SAMPLES-1:
		sample_accum+=dt
		var interval := maxf(0.05,max_time/float(RR_Replay.MAX_SAMPLES-2))
		if sample_accum>=interval:
			sample_accum-=interval
			record_sample()
	if debug:
		queue_redraw()

## Lapping cars lay rubber on the racing line over a few minutes; rain washes it off.
func update_rubber(dt: float) -> void:
	if track.markings == null or mode in ["lab","drag"]:return
	var dry := clampf(1.0-track.wetness*1.6,0.0,1.0)
	var target := clampf(timer/150.0,0.0,1.0)*0.9*dry
	var rate := 0.02 if target > track.markings.rubber else 0.08
	track.markings.set_rubber(move_toward(track.markings.rubber,target,dt*rate))

## Seconds added at a checkpoint: enough to reach the next one at a brisk pace.
func checkpoint_bonus(gate: int) -> float:
	var gates: Array = track.spec.gates
	var next := gate+CHECKPOINT_EVERY
	var here := float(gates[gate].distance)
	var there := track.route_length if next >= gates.size() else float(gates[next].distance)
	if not track.spec.closed:there = float(gates[mini(next,gates.size()-1)].distance)
	var metres := maxf(0.0,there-here)/RR_VehicleModel.PPM
	return snappedf(metres/30.0*1.15+1.0,0.1)

## Police steer straight for the nearest player inside their pursuit range, predicting
## where the player is going; further away they follow the racing line to catch up.
func chase(car: RR_Vehicle, input: Dictionary) -> Dictionary:
	var target: RR_Vehicle = null
	var best := INF
	for slot in range(player_count):
		var runner := vehicles[slot]
		if progress[runner.id].status != "ACTIVE":continue
		var gap := runner.position.distance_to(car.position)
		if gap < best:
			best = gap
			target = runner
	if target == null or best > 360.0 or car.level != target.level:
		return input
	var lead := target.position+target.model.velocity*RR_VehicleModel.PPM*0.35-car.position
	var error := angle_difference(car.model.heading,lead.angle())
	input.steer = clampf(error*1.8,-1.0,1.0)
	input.throttle = 1.0 if absf(error) < 1.3 else 0.45
	input.brake = 0.0
	# Close to a slow runner, pin it rather than ramming it down the road.
	if best < BUST_RANGE*0.9 and target.model.velocity.length() < 5.0:
		input.throttle = 0.0
		input.brake = 0.6
	input.boost = lead.length() > 110.0 and absf(error) < 0.3
	return input

func update_pursuit(dt: float) -> void:
	var any_active := false
	var any_busted := false
	for slot in range(player_count):
		var car := vehicles[slot]
		var row: Dictionary = progress[car.id]
		if row.status != "ACTIVE":
			any_busted = any_busted or row.get("busted",false)
			continue
		row.score = timer
		var cornered := false
		for other in vehicles:
			if progress[other.id].player or not other.enabled:continue
			if other.position.distance_to(car.position) < BUST_RANGE:
				cornered = true
				break
		var bust := float(row.get("bust",0.0))
		bust = bust+dt/BUST_SECONDS if cornered and car.model.velocity.length() < 5.0 else maxf(0.0,bust-dt*0.4)
		row.bust = minf(1.0,bust)
		if row.bust >= 1.0:
			row.busted = true
			any_busted = true
			mark(car.id,"ELIMINATED")
			car.show()
			audio_cue.emit("barrier_impact")
		elif timer >= max_time:
			row.escaped = true
			mark(car.id,"FINISHED")
		else:
			any_active = true
	if not any_active:
		for row: Dictionary in progress.values():
			if not row.player and row.status == "ACTIVE":
				mark(row.id,"FINISHED" if any_busted else "DNF")

func draft_for(car: RR_Vehicle) -> float:
	var f := Vector2.from_angle(car.model.heading)
	for other in vehicles:
		if other==car or not other.enabled or other.model.velocity.length()<5.0:
			continue
		var d := other.position-car.position
		if d.length()<75 and d.dot(f)>15 and absf(f.cross(d))<12 and f.dot(Vector2.from_angle(other.model.heading))>.94:
			# Static obstructions block drafting.
			var query := PhysicsRayQueryParameters2D.create(car.global_position,other.global_position,1)
			if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
				return .25*(1.0-d.length()/80.0)
	return 0.0

func update_progress(car: RR_Vehicle, p: Dictionary, dt: float) -> void:
	if p.get("await_stop",false):
		update_license_stop(car,p,dt)
		return
	var expected := int(p.next_gate)
	var crossing := track.gate_crossing_fraction(expected, car.previous_position, car.position)
	if crossing >= 0.0:
		var crossed_at := maxf(0.0, timer - (1.0 - crossing) * dt)
		if p.started:
			var split := crossed_at-float(p.last_gate_time)
			p.sector_times.append(split)
			p.last_split = {"index":p.sector_times.size(),"seconds":split}
		p.last_gate_time = crossed_at
		p.last_gate=expected
		if mode == "checkpoint" and p.player and expected % CHECKPOINT_EVERY == 0 and (p.started or expected != 0):
			var bonus := checkpoint_bonus(expected)
			p.time_left = float(p.time_left)+bonus
			p.last_bonus = {"seconds":bonus,"at":crossed_at}
			audio_cue.emit("lap")
		if expected==0:
			if p.started:
				p.laps+=1
				p.valid_laps += int(p.valid)
				var elapsed := crossed_at-float(p.lap_start)
				if p.valid and (p.best==null or elapsed<float(p.best)):
					p.best=elapsed
				update_best_sectors(p)
				lap_events.append({"id":car.id,"lap":p.laps,"seconds":elapsed,"start":p.lap_start,"finish":crossed_at,"valid":p.valid})
				if (mode in ["circuit","checkpoint"] and p.laps >= target_laps) or (mode == "time_trial" and p.valid_laps >= target_laps):
					mark(car.id,"FINISHED", crossed_at)
					return
				if mode == "drift" and p.laps >= target_laps:
					finish_drift(car,p,crossed_at)
					return
				if p.player:audio_cue.emit("lap")
			p.started=true
			p.lap_start=crossed_at
			p.valid=true
			p.sector_times.clear()
		elif not track.spec.closed:
			p.sectors.append(crossed_at - float(p.lap_start))
			if expected == track.spec.gates.size() - 1:
				if stop_box.has_area():
					p.await_stop = true
					p.stopped_for = 0.0
					return
				update_best_sectors(p)
				mark(car.id, "FINISHED", float(p.sectors.back()))
				return
		p.next_gate=(expected+1)%track.spec.gates.size()
	var proj := track.project(car.position,float(p.segment_s))
	if not is_inf(float(proj.distance)):
		p.segment_s=proj.s
		if p.player:
			update_direction(car,p,float(proj.heading),dt)
		var lower := 0.0 if p.last_gate<0 else float(track.spec.gates[int(p.last_gate)].distance)
		var upper := float(track.spec.gates[int(p.next_gate)].distance)
		if upper<=lower and track.spec.closed:
			upper=track.route_length
		var s := float(proj.s)
		if p.last_gate<0:
			var start: Dictionary = track.spec.gates[0]
			p.rank_s = (car.position - RR_Catalog.vec(start.p)).dot(Vector2.from_angle(float(start.heading)))
		else:
			p.rank_s=float(p.laps)*track.route_length+clampf(s,lower,upper)
	if mode=="drift" and p.started:
		var advanced := float(p.rank_s) > float(p.drift_frontier) + 0.05
		p.drift_frontier = maxf(float(p.drift_frontier), float(p.rank_s))
		if discard_crashed_chain(car,p):
			return
		var speed := car.model.velocity.length()
		var slip := absf(wrapf(car.model.velocity.angle()-car.model.heading,-PI,PI))
		var aligned := Vector2.from_angle(float(proj.heading)).dot(car.model.velocity)>2.0
		if advanced and speed>5 and slip>.20 and slip<1.2 and aligned and float(proj.distance)<float(track.spec.width)*.5:
			p.chain += speed*slip*dt*18.0*drift_multiplier(p)
			p.drift_seconds = minf(4.0,float(p.get("drift_seconds",0.0))+dt)
			p.chain_grace=.5
		else:
			p.chain_grace=float(p.chain_grace)-dt
			if float(p.chain_grace)<=0:
				close_drift_chain(p,true)

static func drift_multiplier(row: Dictionary) -> float:
	return 1.0 + float(row.get("drift_seconds",0.0))*0.5

func update_best_sectors(row: Dictionary) -> void:
	if not row.valid:
		return
	for index in range(row.sector_times.size()):
		var split: float = row.sector_times[index]
		if index >= row.best_sectors.size():
			row.best_sectors.append(split)
		else:
			row.best_sectors[index] = minf(float(row.best_sectors[index]),split)

func close_drift_chain(row: Dictionary, bank: bool) -> void:
	if bank:
		row.score += row.chain
	row.chain = 0.0
	row.chain_grace = 0.0
	row.drift_seconds = 0.0

func discard_crashed_chain(car: RR_Vehicle, row: Dictionary) -> bool:
	if car.impacts <= int(row.drift_impacts):
		return false
	row.drift_impacts = car.impacts
	close_drift_chain(row,false)
	return true

func finish_drift(car: RR_Vehicle, row: Dictionary, elapsed: float = -1.0) -> void:
	if not discard_crashed_chain(car,row):
		close_drift_chain(row,true)
	mark(car.id,"FINISHED",elapsed)

func update_direction(car: RR_Vehicle, progress_row: Dictionary, route_heading: float, dt: float) -> void:
	var tangent := Vector2.from_angle(route_heading)
	var backwards := car.model.velocity.dot(tangent) < -2.0
	var facing_against_route := Vector2.from_angle(car.model.heading).dot(tangent) < -0.35
	var elapsed := float(progress_row.get("wrong_way_time", 0.0))
	elapsed = clampf(elapsed + (dt if backwards and facing_against_route else -dt*2.0),0.0,0.9)
	progress_row.wrong_way_time = elapsed
	progress_row.wrong_way = elapsed >= (0.18 if progress_row.get("wrong_way",false) else 0.75)

## Pace multiplier for a rival from its distance to the best-placed active player.
func catch_up_scale(row: Dictionary) -> float:
	if not catch_up or player_count == 0 or session_context in ["career","license"] or mode not in ["circuit","rally","elimination"]:
		return 1.0
	var lead := -INF
	for slot in range(player_count):
		var player: Dictionary = progress[vehicles[slot].id]
		if player.status == "ACTIVE":lead = maxf(lead,float(player.rank_s))
	if lead == -INF or float(row.rank_s) < 0.0:return 1.0
	var gap := (float(row.rank_s)-lead)/RR_VehicleModel.PPM
	if gap > 0.0:
		return 1.0-0.07*smoothstep(40.0,250.0,gap)
	return 1.0+0.05*smoothstep(60.0,300.0,-gap)

## Keys are on or off, so the wheel is turned over a fraction of a second instead of
## snapping to full lock, and returns to centre a little faster. In a slide under throttle,
## with the steering keys released or already countersteering, a light countersteer toward
## the direction of travel is added, the way a pad player would catch it with the stick.
func shape_key_steering(slot: int, car: RR_Vehicle, input: Dictionary, dt: float) -> void:
	if input.absolute:return
	var wanted := float(input.steer)
	var current := float(key_steer.get(slot,0.0))
	var speed := car.model.velocity.length()
	# Faster ramps at parking speed, slower ones at pace where small inputs matter.
	var rate := lerpf(9.0,4.5,clampf(speed/40.0,0.0,1.0))
	if wanted == 0.0 or signf(wanted) != signf(current):rate *= 1.6
	current = move_toward(current,wanted,rate*dt)
	key_steer[slot] = current
	input.steer = current
	# Only while driving: a car being shoved with no input is left alone.
	if speed < 8.0 or car.air > 0.0 or float(input.throttle) < 0.1:return
	var fwd := Vector2.from_angle(car.model.heading)
	var slip := fwd.angle_to(car.model.velocity)
	if absf(slip) < 0.14 or absf(slip) > 1.4:return
	# Positive steer turns right; a car sliding right of its nose (slip > 0) is caught by
	# steering right. Never fight a player who is steering the other way, and leave a
	# player who is already countersteering harder alone.
	var catch := clampf(slip*1.1,-0.6,0.6)
	if absf(current) > 0.05 and signf(current) != signf(catch):return
	if absf(current) >= absf(catch):return
	input.steer = clampf(current+catch*(1.0-absf(current)*0.5),-1.0,1.0)

func assist_steering(car: RR_Vehicle, row: Dictionary, input: Dictionary) -> void:
	if input.absolute or absf(float(input.steer)) > 0.7 or car.model.velocity.length() < 7.0 or row.get("wrong_way",false):return
	var along := float(row.segment_s)
	if along < 0.0:along = float(track.project(car.position).s)
	var target: Dictionary = track.sample(along+30.0)
	var tangent := Vector2.from_angle(float(target.heading))
	if tangent.dot(car.model.velocity) < 3.0:return
	var error := angle_difference(car.model.heading,(Vector2(target.p)-car.position).angle())
	input.steer = clampf(float(input.steer)+clampf(error*0.45,-0.22,0.22)*(1.0-absf(float(input.steer))),-1.0,1.0)

func update_license_stop(car: RR_Vehicle, row: Dictionary, dt: float) -> void:
	var gate: Dictionary = track.spec.gates.back()
	var forward := Vector2.from_angle(float(gate.heading))
	var center := stop_box.get_center()
	var extent := absf(forward.x)*stop_box.size.x*0.5+absf(forward.y)*stop_box.size.y*0.5
	if (car.position-center).dot(forward) > extent+12.0:
		mark(car.id,"DNF")
		return
	var half := RR_Catalog.vec(car.definition.size_px)*0.5
	var fits := true
	for corner in [Vector2(half.x,half.y),Vector2(-half.x,half.y),Vector2(half.x,-half.y),Vector2(-half.x,-half.y)]:
		if not stop_box.has_point(car.position+corner.rotated(car.model.heading)):
			fits = false
			break
	if fits and car.model.velocity.length() < 0.45:
		row.stopped_for += dt
	else:
		row.stopped_for = 0.0
	if row.stopped_for >= 0.5:
		row.stop_passed = true
		update_best_sectors(row)
		mark(car.id,"FINISHED",timer-float(row.lap_start))

## True when another car would reach a reset point within about 1.5 seconds, so the
## reset car is not dropped in front of traffic.
func oncoming(other: RR_Vehicle, point: Vector2, forward: Vector2) -> bool:
	var offset := point-other.position
	var ahead := offset.dot(forward)
	if ahead <= 0.0 or absf(forward.cross(offset)) > 36.0:
		return false
	var closing := maxf(0.0,other.model.velocity.dot(forward))*RR_VehicleModel.PPM
	return ahead < 48.0+closing*1.5

func reset_car(car: RR_Vehicle,p: Dictionary, reason: String = "player") -> bool:
	if p.get("await_stop",false) or timer < float(p.get("reset_until",0.0)):
		return false
	var next: Dictionary = track.spec.gates[int(p.next_gate)]
	var next_center := RR_Catalog.vec(next.p)
	var next_forward := Vector2.from_angle(float(next.heading))
	var s := 0.0
	var guard_next_plane: bool = p.last_gate < 0
	if p.last_gate >= 0:
		var last := float(track.spec.gates[int(p.last_gate)].distance)
		var next_distance := track.route_length if p.next_gate == 0 else float(next.distance)
		s = minf(last+12.0,(last+next_distance)*0.5)
		guard_next_plane = next_distance-s < 48.0
	var slot := track.sample(s)
	if p.last_gate<0:
		slot=track.spec.grid[vehicles.find(car)]
	var base: Vector2 = RR_Catalog.vec(slot.p) if slot.p is Array else slot.p
	var dir := Vector2.from_angle(float(slot.heading))
	for offset in [0.0,-22.0,22.0,-40.0,40.0]:
		var q := base+Vector2(-dir.y,dir.x)*float(offset)
		if guard_next_plane and (q-next_center).dot(next_forward) >= -0.1:
			continue
		var blocked := false
		for other in vehicles:
			if other!=car and other.enabled and (other.position.distance_to(q)<32.0 or oncoming(other,q,dir)):
				blocked=true
		if not blocked and track.surface_at(q)==track.spec.surface and not car.test_move(Transform2D(float(slot.heading), q), Vector2.ZERO, null, 0.08, true):
			p.resets+=1
			p.reset_until = timer+reset_delay
			var reasons: Dictionary = p.get("reset_reasons",{})
			reasons[reason] = int(reasons.get(reason,0))+1
			p.reset_reasons = reasons
			p.valid=false
			close_drift_chain(p,false)
			p.wrong_way = false
			p.wrong_way_time = 0.0
			car.spawn(q,float(slot.heading),false)
			p.segment_s=-1.0
			return true
	return false

func mark(id: String,status: String, result_time: float = -1.0) -> void:
	var p: Dictionary = progress[id]
	if p.status!="ACTIVE":
		return
	p.status=status
	p.time=timer if result_time < 0.0 else result_time
	if status=="FINISHED":
		finish_order.append(id)
		if p.player:audio_cue.emit("finish")
	for car in vehicles:
		if car.id==id:
			car.enabled=false
			car.collision_layer=0
			car.collision_mask=0
			if status=="ELIMINATED":
				car.hide()
			break

func ranking() -> Array:
	var rows := progress.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if mode=="drift" and a.score!=b.score:
			return float(a.score)>float(b.score)
		if a.status=="FINISHED" or b.status=="FINISHED":
			if a.status!=b.status:
				return a.status=="FINISHED"
		if mode in ["circuit", "drag", "rally", "checkpoint"] and a.time != b.time:
			return float(a.time) < float(b.time)
			return finish_order.find(a.id)<finish_order.find(b.id)
		if a.status!=b.status:
			if mode == "elimination":
				return a.status == "ACTIVE" or (a.status == "ELIMINATED" and b.status == "DNF")
			return a.status=="ACTIVE" or (a.status=="DNF" and b.status=="ELIMINATED")
		if a.status=="ELIMINATED" and a.time!=b.time:
			return float(a.time)>float(b.time)
		if a.rank_s!=b.rank_s:
			return float(a.rank_s)>float(b.rank_s)
		return str(a.id)<str(b.id))
	return rows

func finalize() -> void:
	if state=="RESULTS":
		return
	state="RESULTS"
	router.stop_rumble()
	var rows := ranking()
	for i in range(rows.size()):
		rows[i].place=i+1
		for car in vehicles:
			if car.id==rows[i].id:
				rows[i].distance_m=car.odometer_m
				rows[i].impacts=car.impacts
				rows[i].condition=car.model.health
				break
	result={"run_id":run_id,"context":session_context,"track":track.spec.id,"revision":track.spec.revision,"physics":PHYSICS_REV,"mode":mode,"time":timer,"seed":seed_value,"rows":rows.duplicate(true),"lap_events":lap_events.duplicate(true)}
	if session_context == "career":
		result.event_id = run_config.get("event", {}).get("id", "")
		result.instance_id = run_config.get("instance", "")
	elif session_context == "championship":
		result.round = run_config.get("round", -1)
	elif session_context == "license":
		result.license = run_config.get("license", "")
		result.wetness = track.wetness
	record_sample()
	completed.emit(result.duplicate(true))

func _exit_tree() -> void:
	router.stop_rumble()

func record_sample() -> void:
	if not record_replay or replay.size() >= RR_Replay.MAX_SAMPLES:
		return
	var poses := {}
	for car in vehicles:
		var telemetry := car.model.telemetry
		poses[car.id]={"p":[car.position.x,car.position.y],"angle":car.model.heading,"visible":car.visible,"status":progress[car.id].status,
			"boosting":telemetry.get("boosting",false),"skidding":RR_RaceFX.is_skidding(car),"surface":telemetry.get("surface","asphalt"),
			"speed":car.model.velocity.length()*3.6,"gear":car.model.gear,"boost":car.model.boost/100.0,"tires":car.model.tires,"rpm":car.model.rpm,"condition":car.model.health}
	replay.append({"t":timer,"poses":poses,"wet":track.wetness})

func _draw() -> void:
	if stop_box.has_area():
		draw_rect(stop_box,Color(0.14,0.86,0.55,0.17))
		draw_rect(stop_box,Color(0.34,0.94,0.66,0.8),false,2.0)
	if not debug:
		return
	for car in vehicles:
		if drivers.has(car.id):
			var ai: RR_AIDriver=drivers[car.id]
			draw_line(car.position,ai.target,Color(1,.4,.2,.75),1)
			draw_circle(ai.target,4,Color.ORANGE)

## Holds a car to the pit lane speed limit between the limit lines, braking it down smoothly.
func pit_limiter(car: RR_Vehicle, row: Dictionary, dt: float) -> void:
	if track.pit_lane == null or not track.pit_lane.limited(car.position):return
	var speed := car.model.velocity.length()
	if speed > RR_PitLane.SPEED_LIMIT:
		car.model.velocity = car.model.velocity.limit_length(maxf(RR_PitLane.SPEED_LIMIT,speed-dt*24.0))
	if not row.has("pit_notice"):row.pit_notice = "Pit limiter · 60 km/h"

func service_pit(car: RR_Vehicle, dt: float) -> void:
	var in_pit:=false
	var aligned := false
	for zone: Dictionary in track.spec.get("pits",[]):
		var a: Array=zone.rect
		var rect:=Rect2(float(a[0]),float(a[1]),float(a[2]),float(a[3]))
		if rect.has_point(car.position):
			in_pit=true
			aligned = not zone.has("heading") or absf(angle_difference(car.model.heading,float(zone.heading))) < PI/4.0
			if aligned:break
	var wait := float(pit_service_time.get(car.id,0.0))
	var row: Dictionary = progress[car.id]
	if not in_pit:
		pit_service_time.erase(car.id)
		row.erase("pit_notice")
		return
	if wait < PIT_SERVICE_SECONDS:
		var can_service := aligned and car.model.velocity.length() < PIT_SPEED_LIMIT
		wait = minf(PIT_SERVICE_SECONDS,wait+dt) if can_service else 0.0
		pit_service_time[car.id] = wait
		if wait >= PIT_SERVICE_SECONDS:
			car.model.tires=1.0
			car.model.boost=100.0
			if car.damage_enabled:car.model.health=1.0
			if row.player:
				audio_cue.emit("pit")
	if row.player:
		if wait >= PIT_SERVICE_SECONDS:
			row.pit_notice = "Service complete"
		elif not aligned:
			row.pit_notice = "Align with pit lane"
		elif wait <= 0.0:
			row.pit_notice = "Pit · Below 9 km/h"
		else:
			row.pit_notice = "Pit service %.1f / %.0f s" % [wait,PIT_SERVICE_SECONDS]
