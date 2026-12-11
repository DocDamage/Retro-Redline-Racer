extends RefCounted
## Roster tiers, specialties, performance parts, cosmetics, bridges and jump ramps.
## Called from tests/run_all.gd so the single unit command still covers everything.

var tree: SceneTree
var report: Callable

func _init(scene_tree: SceneTree, check: Callable) -> void:
	tree = scene_tree
	report = check

func check(value: bool, message: String) -> void:
	report.call(value,message)

func run(catalog: RR_Catalog) -> void:
	check_roster(catalog)
	check_profiles(catalog)
	check_parts(catalog)
	check_customs(catalog)
	await check_structures(catalog)
	await check_structure_editor(catalog)
	check_winter_grip(catalog)
	check_winter_parts(catalog)
	check_puddles()
	await check_weather_courses(catalog)

func check_roster(catalog: RR_Catalog) -> void:
	var lines := {}
	var tier_class := {"economy":"D","sport":"C","performance":"B","grand_touring":"A","supercar":"S"}
	var mismatched := 0
	var supercars := 0
	var specialties_by_tier := {}
	for id: String in catalog.ids():
		var definition := catalog.definition(id)
		var stats: Dictionary = definition.stats.duplicate()
		stats.erase("price")
		stats.erase("rating")
		lines[JSON.stringify(stats,"",true)] = true
		var measured := RR_Benchmarks.class_name_for(RR_Benchmarks.build_rating(definition.stats))
		if tier_class.get(definition.get("tier","")) != measured:
			mismatched += 1
		if measured == "S":
			supercars += 1
		var tier := str(definition.get("tier",""))
		if not specialties_by_tier.has(tier):
			specialties_by_tier[tier] = {}
		specialties_by_tier[tier][definition.get("specialty","")] = true
	check(lines.size() == catalog.ids().size(),"every vehicle has its own stat line (%d of %d)" % [lines.size(),catalog.ids().size()])
	check(mismatched == 0,"every vehicle measures in its labelled tier's class (%d mismatches)" % mismatched)
	check(supercars >= 30,"the roster offers at least 30 measured Class S supercars (%d)" % supercars)
	var iconic_s := range(1,10).all(func(n: int) -> bool: return RR_Benchmarks.class_name_for(RR_Benchmarks.build_rating(catalog.definition("Iconic_%02d" % n).stats)) == "S")
	check(iconic_s,"all nine Iconic Cars are measured Class S supercars")
	check(specialties_by_tier.keys().all(func(tier: String) -> bool: return specialties_by_tier[tier].size() >= 3),"every tier offers at least three specialties")
	for starter in RR_Career.STARTERS:
		check(RR_Benchmarks.class_name_for(RR_Benchmarks.build_rating(catalog.definition(starter).stats)) == "D","starter %s stays Class D" % starter)
	# The baked table must agree with a fresh simulation, or the dealer would show stale classes.
	var sample := ["TopDown_001","TopDown_137","TopDown_261","TopDown_388","TopDown_509","Iconic_03","Iconic_07","Formula_Grand_Prix"]
	var agree := sample.all(func(id: String) -> bool:
		var stats: Dictionary = catalog.definition(id).stats
		return RR_Benchmarks.build_rating(stats) == RR_Benchmarks.performance_rating(RR_Benchmarks.measure(stats)))
	check(agree,"baked ratings match live measurements for a sample across tiers")
	var top := catalog.ids().map(func(id: String) -> float: return float(catalog.definition(id).stats.top))
	check(top.max() <= 82.0,"no vehicle exceeds the 82 m/s top-speed cap")

func check_profiles(catalog: RR_Catalog) -> void:
	var drifter := catalog.definition("Iconic_03")
	check(RR_VehicleProfile.tier_label(drifter) == "Supercar" and RR_VehicleProfile.specialty(drifter) == "dirt","Iconic_03 is a loose-surface supercar")
	var sheet := RR_VehicleProfile.spec_sheet(drifter)
	check("Supercar" in sheet and "km/h" in sheet and "+20% payout in rally and dirt events" in sheet,"spec sheet lists tier, speed and specialist payout")
	check(RR_VehicleProfile.event_focus({"mode":"drag"}) == "drag" and RR_VehicleProfile.event_focus({"mode":"circuit","weather_mode":"rain"}) == "rain" and RR_VehicleProfile.event_focus({"mode":"circuit","family":"rally"}) == "rally","event focus follows mode, weather and family")
	check(RR_VehicleProfile.matches_focus(drifter,{"mode":"rally"}) and not RR_VehicleProfile.matches_focus(drifter,{"mode":"drag"}),"specialist bonus only applies to matching events")
	var balanced := {"specialty":"balanced"}
	check(not RR_VehicleProfile.matches_focus(balanced,{"mode":"circuit"}),"balanced cars earn no specialist bonus")
	var library := RR_TrackLibrary.new(catalog)
	library.refresh()
	for event: Dictionary in RR_Career.EVENTS:
		var course: Variant = library.course(str(event.track))
		check(course is Dictionary and event.mode in course.modes,"career event %s uses a valid course and mode" % event.id)
	var foci := {}
	for event: Dictionary in RR_Career.EVENTS:
		foci[RR_VehicleProfile.event_focus(event)] = true
	check(["circuit","rally","drift","drag","elimination","rain"].all(func(focus: String) -> bool: return foci.has(focus)),"career events reward every specialty focus")
	var career := RR_Career.new(catalog,true)
	var rows := career.dealer()
	check(rows.size() == catalog.ids().size() and rows.all(func(row: Dictionary) -> bool: return not str(row.tier_label).is_empty() and RR_VehicleProfile.SPECIALTIES.has(row.specialty)),"dealer rows carry tier and specialty")

func check_parts(catalog: RR_Catalog) -> void:
	var base: Dictionary = catalog.definition("Classic_Bug").stats.duplicate()
	var tuned := base.duplicate()
	RR_Career.apply_part(tuned,RR_Career.PARTS.nitro_kit)
	check(is_equal_approx(float(tuned.boost_power),5.2),"nitro kit scales the default nitro thrust on cars without the field")
	RR_Career.apply_part(tuned,RR_Career.PARTS.aero_kit)
	check(is_equal_approx(float(tuned.downforce),float(base.downforce)+0.0004),"aero kit adds downforce")
	RR_Career.apply_part(tuned,RR_Career.PARTS.awd_conversion)
	check(is_equal_approx(float(tuned.front_drive),0.5),"AWD conversion sets the drive split")
	var garage := RR_Career.unlocked_garage(catalog)
	check(garage.compatible("Hyper_Electric_Future","electric_inverter") and not garage.compatible("Classic_Bug","electric_inverter"),"electric-only parts require an electric car")
	check(not garage.compatible("Bologna_Superbike","aero_kit") and garage.compatible("Bologna_Superbike","race_brakes"),"bike exclusions still apply")
	check(RR_Career.PARTS.size() >= 24 and RR_Career.PARTS.values().all(func(part: Dictionary) -> bool: return part.has("label") and part.has("desc")),"every part has a label and description")
	var slots := {}
	for part: Dictionary in RR_Career.PARTS.values():slots[part.slot] = true
	check(slots.size() >= 14,"parts cover at least 14 upgrade slots (%d)" % slots.size())
	# Non-visual stats change real behaviour.
	var soft := base.duplicate()
	var wet := base.duplicate()
	wet.wet_grip = 1.35
	var a := RR_VehicleModel.new(soft)
	var b := RR_VehicleModel.new(wet)
	var intent := RR_VehicleModel.intent()
	intent.throttle = 0.5
	a.step(intent,"asphalt","asphalt",1.0,RR_Benchmarks.DT)
	b.step(intent,"asphalt","asphalt",1.0,RR_Benchmarks.DT)
	check(float(b.telemetry.front_mu) > float(a.telemetry.front_mu),"rain tires keep more grip on a soaked track")
	var weak := RR_VehicleModel.new(base)
	var armored_stats := base.duplicate()
	armored_stats.durability = 1.9
	var armored := RR_VehicleModel.new(armored_stats)
	for model: RR_VehicleModel in [weak,armored]:
		model.velocity = Vector2(20,0)
		model.impact(Vector2(-1,0))
	check(armored.health > weak.health,"armor reduces impact damage")
	var stock_boost := RR_VehicleModel.new(base)
	var nitro_boost := RR_VehicleModel.new(tuned)
	intent.throttle = 1.0
	intent.boost = true
	for model: RR_VehicleModel in [stock_boost,nitro_boost]:
		for i in range(60):model.step(intent,"asphalt","asphalt",0.0,RR_Benchmarks.DT)
	check(nitro_boost.velocity.length() > stock_boost.velocity.length(),"nitro thrust upgrade accelerates harder under boost")

func check_customs(catalog: RR_Catalog) -> void:
	var look := RR_Customs.normalize({"paint":3,"finish":99,"wing":2.5,"stripes":-1,"smoke":2,"bogus":7})
	check(look.paint == 3 and look.finish == 0 and look.wing == 0 and look.stripes == 0 and look.smoke == 2 and not look.has("bogus"),"cosmetics reject unknown keys and out-of-range values")
	var path := "user://qa/customs_%s.json" % Crypto.new().generate_random_bytes(6).hex_encode()
	check(RR_Customs.write_store({"TopDown_093":{"paint":8,"wing":3},"Classic_Bug":{}},path) == OK,"cosmetics save")
	var stored := RR_Customs.read_store(path)
	check(stored.has("TopDown_093") and stored.TopDown_093.paint == 8 and stored.TopDown_093.wing == 3 and not stored.has("Classic_Bug"),"cosmetics reload and stock looks are not stored")
	var session := RR_RaceSession.new()
	tree.root.add_child(session)
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/redline_gp.json")
	var custom := {"paint":9,"finish":2,"stripes":1,"stripe_color":3,"wing":2,"roundel":1,"smoke":3,"nitro":1,"headlights":1,"underglow":2}
	check(session.setup(catalog,spec,{"mode":"circuit","count":4,"seed":5,"vehicle_ids":["TopDown_093"],"liveries":["default"],"cosmetics":[custom]}),"race starts with a customized player car")
	var car := session.vehicles[0]
	check(car.paint_material.get_shader_parameter("paint") == 9 and car.paint_material.get_shader_parameter("finish") == 2 and car.paint_material.get_shader_parameter("stripes") == 1,"paint, finish and stripes reach the car shader")
	check(car.kit.visible and car.kit.shapes().size() == 3,"GT wing adds a wing and two struts")
	check(session.progress[car.id].get("cosmetics",{}).get("paint") == 9,"the result row records the player's look for replays")
	check(RR_Customs.smoke_color(car.cosmetics) == RR_Customs.SMOKE_COLORS[3] and RR_Customs.nitro_color(car.cosmetics) == RR_Customs.NITRO_COLORS[1],"smoke and nitro colors follow the look")
	session.set_mood("night")
	check(session.lighting.headlamps[0].color == RR_Customs.HEADLIGHT_COLORS[1] and session.lighting.underlamps[0].visible and session.lighting.underlamps[0].color == RR_RaceLighting.UNDERGLOW_COLORS[2],"per-car headlights and underglow override the defaults")
	var rivals := session.vehicles.slice(1)
	var custom_rivals := rivals.filter(func(rival: RR_Vehicle) -> bool: return not RR_Customs.is_stock(rival.cosmetics)).size()
	check(RR_RaceSession.ai_cosmetics(5,2,"super") == RR_RaceSession.ai_cosmetics(5,2,"super"),"rival looks are deterministic per seed")
	print("Quick Race rivals with a custom look: %d of %d" % [custom_rivals,rivals.size()])
	var before := car.kit.rotation
	car.model.heading = 1.2
	car.rotation = 1.2
	car.refresh_art()
	var index := RR_Vehicle.frame_index(car.livery,1.2)
	var body := deg_to_rad(float(car.livery.zero_deg))+RR_Vehicle.frame_angle(car.livery)*float(car.livery.step_sign)*index
	check(is_equal_approx(wrapf(car.kit.rotation+car.rotation-body,-PI,PI),0.0) and car.kit.rotation != before,"body kit turns with the displayed directional frame")
	session.free()

func check_structures(catalog: RR_Catalog) -> void:
	var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/overpass_interchange.json")
	var library := RR_TrackLibrary.new(catalog)
	check(library.validate(spec).is_empty(),"the figure-eight with a bridge passes course validation")
	var uncovered := spec.duplicate(true)
	uncovered.structures = uncovered.structures.filter(func(entry: Dictionary) -> bool: return entry.kind != "bridge")
	check("crossing" in library.validate(uncovered),"removing the bridge makes the crossing invalid")
	var turned := spec.duplicate(true)
	turned.structures[0].heading = float(turned.structures[0].heading)+PI/4.0
	check("crossing" in library.validate(turned),"a bridge must carry one section along its axis")
	var session := RR_RaceSession.new()
	tree.root.add_child(session)
	check(session.setup(catalog,spec,{"mode":"circuit","count":2}),"bridge course loads with its structures")
	session.set_physics_process(false)
	var structures := session.track.structures
	check(structures.bridges.size() == 1 and structures.ramps.size() == 1 and structures.deck_layer.z_index == RR_TrackStructures.DECK_Z,"the deck draws above ground-level cars")
	var deck_car := session.vehicles[0]
	var ground_car := session.vehicles[1]
	var axis := Vector2.from_angle(-PI/4.0)
	var center := Vector2(1056,704)
	# Drive up the south-west ramp along the bridge axis.
	deck_car.spawn(center-axis*215.0,-PI/4.0)
	check(deck_car.level == 0,"a car short of the ramp is at ground level")
	deck_car.model.velocity = axis*20.0
	for tick in range(40):
		deck_car.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
	check(deck_car.level == 1 and deck_car.collision_layer == RR_TrackStructures.DECK_LAYERS.layer and deck_car.z_index == RR_TrackStructures.DECK_CAR_Z,"driving up the ramp puts the car on the deck")
	check(session.track.surface_at(deck_car.global_position,1) == "asphalt","the deck is paved for the car on it")
	# The return leg passes underneath, crosswise.
	var cross := Vector2.from_angle(-PI*0.75)
	ground_car.spawn(center-cross*100.0,-PI*0.75)
	ground_car.model.velocity = cross*18.0
	for tick in range(50):
		ground_car.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
	check(ground_car.level == 0 and ground_car.z_index == 0 and structures.bridge_at(session.track.to_local(ground_car.global_position)) >= 0,"a car entering from the side stays underneath the deck")
	deck_car.spawn(center,-PI/4.0)
	ground_car.spawn(center,-PI*0.75)
	await tree.physics_frame
	check(deck_car.level == 1 and ground_car.level == 0 and not deck_car.test_move(deck_car.global_transform,Vector2.ZERO),"cars on the deck and underneath do not collide")
	check(structures.level_for(session.track.to_local(center),-PI*0.75) == 0 and structures.level_for(session.track.to_local(center),-PI/4.0) == 1,"resets and replays pick the level from the travel direction")
	# Jump ramp.
	var ramp: Dictionary = structures.ramps[0]
	var ramp_axis := Vector2.from_angle(float(ramp.heading))
	deck_car.spawn(ramp.center-ramp_axis*40.0,float(ramp.heading))
	deck_car.model.velocity = ramp_axis*28.0
	var lifted := 0.0
	for tick in range(30):
		deck_car.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
		lifted = maxf(lifted,deck_car.lift_height())
	check(deck_car.jumps == 1 and deck_car.air > 0.0 and deck_car.collision_layer == RR_TrackStructures.AIR_LAYERS.layer,"crossing the lip at speed launches the car")
	check(lifted > 1.0 and deck_car.sprite.position.length() > 0.5 and str(deck_car.model.telemetry.surface) == "air","an airborne car rises above its shadow with no tire contact")
	for tick in range(90):
		deck_car.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
	check(deck_car.air == 0.0 and deck_car.collision_layer == RR_TrackStructures.GROUND_LAYERS.layer and deck_car.sprite.position.length() < 0.01,"the car lands and returns to ground collisions")
	deck_car.spawn(ramp.center-ramp_axis*20.0,float(ramp.heading))
	deck_car.model.velocity = ramp_axis*5.0
	for tick in range(120):
		deck_car.drive(RR_VehicleModel.intent(),RR_Benchmarks.DT)
	check(deck_car.jumps == 1,"a slow car rolls over the ramp without jumping")
	session.free()
	var reverse: Dictionary = RR_Catalog.read_json("res://data/tracks/overpass_interchange_reverse.json")
	var forward_ramp: Dictionary = spec.structures.filter(func(entry: Dictionary) -> bool: return entry.kind == "ramp")[0]
	var reverse_ramp: Dictionary = reverse.structures.filter(func(entry: Dictionary) -> bool: return entry.kind == "ramp")[0]
	check(absf(wrapf(float(reverse_ramp.heading)-float(forward_ramp.heading)-PI,-PI,PI)) < 0.001,"reverse courses turn jump ramps to face the new direction")

## Places, edits, saves and drives bridges and ramps through the in-game editor.
func check_structure_editor(catalog: RR_Catalog) -> void:
	var directory := "user://qa/structures_" + Crypto.new().generate_random_bytes(8).hex_encode()
	var shell := (load("res://main.tscn") as PackedScene).instantiate()
	tree.root.add_child(shell)
	shell.track_library = RR_TrackLibrary.new(catalog, directory)
	shell.open_editor()
	await tree.process_frame
	var editor: RR_CourseEditor = shell.course_editor
	editor.load_course(shell.track_library.course("overpass_interchange"))
	check(editor.author.structures.size() == 2 and editor.course.get("structures",[]).size() == 2,"editor copies a course's bridges and ramps: " + editor.report.text)
	var crossing := Vector2(1056,704)
	var screen := func(world: Vector2) -> Vector2: return editor.origin+world*editor.view_scale
	editor.tool.select(RR_CourseEditor.STRUCTURE_TOOL)
	var history := editor.undo_stack.size()
	click(editor,screen.call(crossing),MOUSE_BUTTON_RIGHT)
	check(editor.author.structures.size() == 1 and editor.course.is_empty() and "crossing" in editor.report.text,"removing the bridge turns the crossing into a draft error: " + editor.report.text)
	check(editor.undo_stack.size() == history+1,"removing a structure is one undo step")
	editor.structure_kind.select(0)
	editor.structure_length.value = 352
	click(editor,screen.call(crossing),MOUSE_BUTTON_LEFT)
	var bridge: Dictionary = editor.author.structures.back()
	check(bridge.kind == "bridge" and not editor.course.is_empty(),"a bridge placed on the crossing makes the course playable again: " + editor.report.text)
	var first_heading := float(bridge.heading)
	editor.switch_bridge_road()
	bridge = editor.author.structures.back()
	check(absf(Vector2.from_angle(first_heading).dot(Vector2.from_angle(float(bridge.heading)))) < 0.2 and not editor.course.is_empty(),"switching the road on top carries the other road over the crossing")
	editor.undo()
	check(is_equal_approx(float(editor.author.structures.back().heading),first_heading),"undo restores the previous road on top")
	# A jump ramp on the long right-hand straight follows the direction of travel.
	editor.structure_kind.select(1)
	editor.structure_length.value = 40
	var straight := Vector2(1316,964).lerp(Vector2(796,444),0.25)
	click(editor,screen.call(straight),MOUSE_BUTTON_LEFT)
	var ramp: Dictionary = editor.author.structures.back()
	var travel := (Vector2(796,444)-Vector2(1316,964)).normalized()
	check(ramp.kind == "ramp" and Vector2.from_angle(float(ramp.heading)).dot(travel) > 0.99 and not editor.course.is_empty(),"a jump ramp snaps to the direction of travel")
	editor.flip_selected_structure()
	check(Vector2.from_angle(float(editor.author.structures.back().heading)).dot(travel) < -0.99,"ramps can be flipped")
	editor.undo()
	var count: int = editor.author.structures.size()
	click(editor,screen.call(Vector2(60,60)),MOUSE_BUTTON_LEFT)
	check(editor.author.structures.size() == count and "on the road" in editor.report.text,"structures can only be placed on the road")
	# Drag the selected ramp along the road; it keeps its direction.
	var target := Vector2(1316,964).lerp(Vector2(796,444),0.4)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = screen.call(straight)
	editor.edit_canvas(press)
	var motion := InputEventMouseMotion.new()
	motion.position = screen.call(target)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	editor.edit_canvas(motion)
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	editor.edit_canvas(release)
	ramp = editor.author.structures.back()
	check(RR_Catalog.vec(ramp.p).distance_to(target) < 2.0 and Vector2.from_angle(float(ramp.heading)).dot(travel) > 0.99,"dragging a ramp moves it and keeps its direction")
	editor.id_input.text = "editor_overpass"
	editor.title_input.text = "Editor Overpass"
	editor.save_course()
	print("Editor save: " + editor.report.text)
	var saved: Variant = shell.track_library.course("editor_overpass")
	check(saved is Dictionary and saved.get("structures",[]).size() == 3,"saved custom course keeps its bridges and ramps")
	var draft := editor.author.duplicate(true)
	check(RR_CourseEditor.usable_draft(draft),"drafts with structures pass draft validation")
	draft.structures.append({"kind":"tunnel","p":[10,10],"heading":0.0})
	check(not RR_CourseEditor.usable_draft(draft),"drafts with unknown structures are rejected")
	editor.reverse_route()
	var reversed_ramp: Dictionary = editor.author.structures.back()
	check(Vector2.from_angle(float(reversed_ramp.heading)).dot(travel) < -0.99 and not editor.course.is_empty(),"reversing the route turns ramps around")
	if saved is Dictionary:
		var session := RR_RaceSession.new()
		tree.root.add_child(session)
		check(session.setup(catalog,saved,{"mode":"circuit","count":2}) and session.track.structures.bridges.size() == 1 and session.track.structures.ramps.size() == 2,"the saved editor course races with its structures")
		session.free()
	shell.free()

func click(editor: RR_CourseEditor, position: Vector2, button: MouseButton) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = position
	editor.edit_canvas(press)
	var release: InputEventMouseButton = press.duplicate()
	release.pressed = false
	editor.edit_canvas(release)

func check_winter_grip(catalog: RR_Catalog) -> void:
	var stock: Dictionary = RR_Career.STAT_DEFAULTS.duplicate()
	stock.merge(catalog.definition("Classic_Bug").stats,true)
	var winter := stock.duplicate()
	RR_Career.apply_part(winter,RR_Career.PARTS.snow_tires)
	var spiked := winter.duplicate()
	RR_Career.apply_part(spiked,RR_Career.PARTS.studs_spiked)
	var ice := RR_VehicleModel.grip_for("ice",0.0,stock)
	check(ice < 0.2 and RR_VehicleModel.grip_for("snow",0.0,stock) < 0.5,"stock tires have little grip on ice and snow")
	check(RR_VehicleModel.grip_for("ice",0.0,winter) > ice*1.3,"winter tires improve ice grip")
	check(RR_VehicleModel.grip_for("ice",0.0,spiked) > RR_VehicleModel.grip_for("ice",0.0,winter)*2.5,"ice-racing spikes give several times the ice grip")
	check(float(spiked.mu) < float(winter.mu) and float(winter.mu) < 1.0,"winter rubber and spikes cost dry asphalt grip")
	check(is_equal_approx(RR_VehicleModel.grip_for("ice",1.0,stock),ice),"rain does not change ice grip")
	check(RR_VehicleModel.grip_for("mud",0.0,stock) < RR_VehicleModel.grip_for("dirt",0.0,stock),"mud has less grip than dirt")
	# Coasting on ice keeps speed far longer than coasting on snow.
	var car_stats: Dictionary = catalog.definition("Classic_Bug").stats
	var ice_model := RR_VehicleModel.new(car_stats)
	var snow_model := RR_VehicleModel.new(car_stats)
	for model: RR_VehicleModel in [ice_model,snow_model]:
		model.reset(0.0)
		model.velocity = Vector2(25,0)
	for tick in range(120):
		ice_model.step(RR_VehicleModel.intent(),"ice","ice",0.0,RR_Benchmarks.DT)
		snow_model.step(RR_VehicleModel.intent(),"snow","snow",0.0,RR_Benchmarks.DT)
	check(ice_model.velocity.length() > snow_model.velocity.length()+2.0,"cars roll on ice and bog down in snow")

func check_winter_parts(catalog: RR_Catalog) -> void:
	var career := RR_Career.new(catalog,true)
	career.profile.credits = 20000
	career.profile.owned["Classic_Bug"] = career.new_instance("Classic_Bug","default")
	career.profile.active = "Classic_Bug"
	check(not career.compatible("Classic_Bug","studs_street"),"studs need winter tires fitted first")
	check(career.buy_equip("Classic_Bug","snow_tires"),"winter tires can be bought")
	check(career.compatible("Classic_Bug","studs_rally") and career.buy_equip("Classic_Bug","studs_rally"),"studs fit once winter tires are on")
	check(float(career.effective("Classic_Bug").ice_grip) > 3.0,"winter tires and rally studs stack ice grip")
	check(career.buy_equip("Classic_Bug","rain_tires") and not career.profile.owned["Classic_Bug"].parts.has("studs"),"changing tires takes the studs off")
	var broken := career.profile.duplicate(true)
	broken.owned["Classic_Bug"].parts["studs"] = "studs_rally"
	check(not career.valid(broken),"saved builds with studs but no winter tires are rejected")
	var ring: Dictionary = RR_Catalog.read_json("res://data/tracks/frostbite_ring.json")
	check(RR_RaceSession.winter_course(ring) == "ice" and RR_RaceSession.winter_course(RR_Catalog.read_json("res://data/tracks/redline_gp.json")) == "","ice zones mark a course as an ice course")
	var garage := RR_Career.unlocked_garage(catalog)
	check(garage.profile.inventory.has("Classic_Bug_studs_spiked"),"the sandbox garage stocks studs")

func check_puddles() -> void:
	check(RR_Puddles.target_level(0.2) == 0.0 and RR_Puddles.target_level(1.0) > 0.99,"puddles form only once the track is properly wet")
	var wet := 0
	var deeper := 0
	for y in range(0,2000,23):
		for x in range(0,2000,19):
			var p := Vector2(x,y)
			if RR_Puddles.wet_at(p,0.5):wet += 1
			if RR_Puddles.wet_at(p,1.0):deeper += 1
			if RR_Puddles.wet_at(p,0.5) and not RR_Puddles.wet_at(p,1.0):wet = -100000
	check(wet > 0 and deeper > wet,"puddles grow as the level rises and never shrink in place")
	check(float(deeper)/(87.0*106.0) < 0.35,"even full puddles leave most of the track dry")
	check(RR_Puddles.field(Vector2(123,456)) == RR_Puddles.field(Vector2(123,456)),"the puddle field is deterministic")

func check_weather_courses(catalog: RR_Catalog) -> void:
	var library := RR_TrackLibrary.new(catalog)
	for id in ["frostbite_ring","glacier_stage","black_ice_lake"]:
		var spec: Dictionary = RR_Catalog.read_json("res://data/tracks/%s.json" % id)
		check(library.validate(spec).is_empty(),"%s passes course validation" % id)
	var session := RR_RaceSession.new()
	tree.root.add_child(session)
	check(session.setup(catalog,RR_Catalog.read_json("res://data/tracks/black_ice_lake.json"),{"mode":"circuit","count":2}),"the ice course loads")
	session.set_physics_process(false)
	var car := session.vehicles[1]
	check(float(car.model.stats.ice_grip) > 2.0,"rivals arrive at an ice course on studded winter tires")
	check(session.track.scenery.theme == "winter" and session.track.scenery.placed.size() > 20,"winter courses are dressed with snowbanks and pines")
	check(session.track.surface_at(session.track.to_global(session.track.points[0])) == "ice","the lake is ice")
	session.free()
	session = RR_RaceSession.new()
	tree.root.add_child(session)
	check(session.setup(catalog,RR_Catalog.read_json("res://data/tracks/redline_gp.json"),{"mode":"circuit","count":2,"wetness":1.0}),"a wet circuit loads")
	session.set_physics_process(false)
	var track := session.track
	var scenery := track.scenery
	var names := {}
	for prop: Dictionary in scenery.placed:names[prop.name] = true
	check(scenery.theme == "circuit" and names.has("grandstand") and names.has("pit_building"),"circuits get a pit building and grandstands")
	check(not scenery.gravel.is_empty(),"circuits get gravel traps outside their corners")
	var gravel_cell: Vector2i = scenery.gravel.keys()[0]
	check(track.surface_at(track.to_global(Vector2(gravel_cell*RR_Track.TILE)+Vector2(4,4))) == "sand","gravel traps grip like loose gravel")
	var clear := true
	for prop: Dictionary in scenery.placed:
		var cell := Vector2i(floori(prop.p.x/RR_Track.TILE),floori(prop.p.y/RR_Track.TILE))
		if track.road.has(cell):clear = false
	check(clear,"no prop stands on the road")
	check(track.puddle_level > 0.9,"a race that starts soaked starts with puddles")
	var found := false
	for step in range(0,int(track.route_length),6):
		var sample := track.sample(float(step))
		if track.puddle_at(track.to_global(sample.p)) == "water":
			found = true
			check(track.grip_scale_at(track.to_global(sample.p)) < 0.7,"standing water cuts grip")
			break
	check(found,"a soaked circuit has puddles on the racing line")
	var repeat := RR_TrackScenery.new()
	repeat.dress(track)
	check(repeat.placed.size() == scenery.placed.size(),"scenery placement is the same every time")
	repeat.free()
	session.free()
