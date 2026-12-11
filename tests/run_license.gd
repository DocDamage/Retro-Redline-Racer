extends SceneTree
## Driving-school integration with scripted control input and the production race/session pipeline.
const GAME := preload("res://main.tscn")

class Probe extends RR_InputRouter:
	var race: RR_RaceSession
	var brain := RR_AIDriver.new(0,2)
	var overshoot := false
	var throttle_limit := 1.0

	func sample(slot: int) -> Dictionary:
		var car := race.vehicles[slot]
		var row: Dictionary = race.progress[car.id]
		if not race.stop_box.has_area():
			# The expert fixture drives at the AI's top difficulty; the throttle limit sets the pace.
			var intent := brain.sample(car,race.track,race.vehicles,RR_Benchmarks.DT,1.12,int(row.next_gate),not row.started)
			intent.reset = false
			intent.throttle = minf(float(intent.throttle),throttle_limit)
			return intent
		var intent := RR_VehicleModel.intent()
		intent.reset = false
		var remaining := (race.stop_box.get_center().x-car.position.x)/RR_VehicleModel.PPM
		var desired := sqrt(2.0*5.5*maxf(remaining,0.0))
		var speed := car.model.velocity.x
		intent.throttle = 1.0 if overshoot else clampf((desired-speed)*0.6,0.0,1.0)
		intent.throttle = minf(float(intent.throttle),throttle_limit)
		intent.brake = 0.0 if overshoot or speed < 0.4 else clampf((speed-desired)*0.8,0.0,1.0)
		return intent

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shell := GAME.instantiate()
	root.add_child(shell)
	var path := "user://qa/license_"+Crypto.new().generate_random_bytes(8).hex_encode()+".json"
	shell.career = RR_Career.new(shell.assets,false,path)
	shell.career_available = true
	var passed: bool = not shell.career.can_enter_license("Club_C")
	var reports := []
	for test in [{"id":"National_D","overshoot":true,"pace":1.0,"medal":0}, {"id":"National_D","pace":0.40,"medal":2},
		{"id":"National_D","pace":1.0,"medal":3}, {"id":"Club_C","pace":0.45,"medal":2}, {"id":"Club_C","pace":1.0,"medal":3}]:
		shell.enter_license(test.id)
		var race: RR_RaceSession = shell.race
		if not is_instance_valid(race) or race.session_context != "license":
			passed = false
			printerr("Could not start ",test.id)
			break
		var probe := Probe.new()
		probe.race = race
		probe.overshoot = bool(test.get("overshoot",false))
		probe.throttle_limit = float(test.pace)
		race.router = probe
		race.record_replay = false
		race.effects.enabled = false
		var result: Dictionary = await race.completed
		var row: Dictionary = result.rows[0]
		var medal := int(shell.career.profile.licenses.get(test.id,0))
		print(test.id," overshoot=",probe.overshoot," throttle=",probe.throttle_limit," status=",row.status," time=",row.time," medal=",medal)
		reports.append({"id":test.id,"overshoot":probe.overshoot,"throttle_limit":probe.throttle_limit,"status":row.status,"time":row.time,"medal":medal})
		if probe.overshoot:
			passed = passed and row.status == "DNF" and medal == 0
		else:
			passed = passed and row.status == "FINISHED" and medal == test.medal
	var saved := RR_Career.new(shell.assets,false,path)
	passed = passed and saved.load_profile() and saved.profile.licenses.has("National_D") and saved.profile.licenses.has("Club_C") and int(saved.profile.credits) == 5000+int(RR_Career.COLLECTIONS.gold_standard) and "gold_standard" in saved.profile.achievements
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var error := RR_SaveStore.write("user://qa/license_report.json",{"passed":passed,"tests":reports})
	quit(0 if passed and error == OK else 1)
