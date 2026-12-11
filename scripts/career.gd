extends RefCounted
class_name RR_Career
const PATH := "user://career_v1.json"
const OWNED_LIMIT := 1024
const STARTERS := ["Classic_Bug","Compact_Rally_Hatch","Tiny_British_Hot_Hatch"]
const POINTS := [25,18,15,12,10,8,6,4,2,1]
const ACHIEVEMENTS := {
	"first_checkered_flag":["First Checkered Flag","Win a career event."],
	"clean_sweep":["Licensed Driver","Earn your first license."],
	"sideways_legend":["Sideways Legend","Score 10,000 points in a career drift event."],
	"growing_garage":["Growing Garage","Own 10 vehicles."],
	"nemesis":["Nemesis","Beat all seven rivals one-on-one."],
	"iconic_collector":["Iconic Collector","Own all nine Iconic Cars. Reward: 15,000 credits."],
	"full_grid":["Full Grid","Own 25 vehicles. Reward: 10,000 credits."],
	"gold_standard":["Gold Standard","Earn gold in every license test. Reward: 5,000 credits."],
	"world_tour":["World Tour","Win 10 different career events. Reward: 8,000 credits."],
}
## Collection goals: progress is counted from the profile and the reward is paid once,
## automatically, in the transaction that completes the set.
const COLLECTIONS := {"iconic_collector":15000,"full_grid":10000,"gold_standard":5000,"world_tour":8000}

## [have, need] toward a collection goal.
static func collection_progress(profile_data: Dictionary, id: String) -> Array:
	match id:
		"iconic_collector":
			var models := {}
			for instance: Dictionary in profile_data.get("owned",{}).values():
				if str(instance.get("vehicle","")).begins_with("Iconic_"):models[instance.vehicle] = true
			return [models.size(),9]
		"full_grid":return [profile_data.get("owned",{}).size(),25]
		"gold_standard":
			var gold := 0
			for license in LICENSE_TESTS:
				if int(profile_data.get("licenses",{}).get(license,0)) >= 3:gold += 1
			return [gold,LICENSE_TESTS.size()]
		"world_tour":
			var wins := 0
			for event_id in profile_data.get("completed_events",{}):
				if int(profile_data.completed_events[event_id]) > 0:wins += 1
			return [wins,10]
	return [0,1]

static func award_collections(next: Dictionary) -> void:
	for id in COLLECTIONS:
		var progress := collection_progress(next,id)
		if int(progress[0]) >= int(progress[1]) and not next.achievements.has(id):
			next.achievements.append(id)
			next.credits += int(COLLECTIONS[id])

const STOCK_CUP := [
	{"track":"redline_gp","laps":3},
	{"track":"copper_rally","laps":3},
	{"track":"desert_dunes","laps":3},
]
const BRANDS := {"super":"Apex Motorsport","rally":"Redline Competition","muscle":"Ironworks Classics","offroad":"Terra Utility","bike":"Velocity Moto","novelty":"Heritage Works"}
## Stats a part can scale that older catalog entries may omit, with the simulation's default.
const STAT_DEFAULTS := {"snow_grip":1.0,"ice_grip":1.0,"boost_power":4.0,"boost_regen":8.0,"durability":1.0,"wet_grip":1.0,"tire_wear":1.0,"final_drive":1.0,"downforce":0.0}
## Performance parts, bought once per owned car. "mods" multiply a stat, "add" adds to it, "set" replaces it.
const PARTS := {
 "sport_engine":{"label":"Sport engine","slot":"engine","price":1200,"mods":{"accel":1.12},"rating":45,"exclude":["electric"],"desc":"+12% acceleration"},
 "race_engine":{"label":"Race engine","slot":"engine","price":4200,"mods":{"accel":1.22,"top":1.04,"durability":0.92},"rating":80,"exclude":["electric"],"desc":"+22% acceleration, +4% top speed, slightly fragile"},
 "electric_inverter":{"label":"High-output inverter","slot":"engine","price":3800,"mods":{"accel":1.18,"boost_regen":1.2},"rating":70,"exclude":[],"require":["electric"],"desc":"+18% acceleration, faster nitro refill"},
 "ecu_tune":{"label":"ECU remap","slot":"ecu","price":900,"mods":{"accel":1.05,"top":1.03},"rating":20,"exclude":[],"desc":"+5% acceleration, +3% top speed"},
 "turbo":{"label":"Turbo kit","slot":"turbo","price":2400,"mods":{"accel":1.18,"top":1.06},"rating":65,"exclude":["electric","bike"],"desc":"+18% acceleration, +6% top speed"},
 "race_tires":{"label":"Race slicks","slot":"tires","price":1500,"mods":{"mu":1.12,"wet_grip":0.85,"tire_wear":1.25},"rating":40,"exclude":[],"desc":"+12% dry grip; worse in rain, wear faster"},
 "rain_tires":{"label":"Rain tires","slot":"tires","price":1100,"mods":{"wet_grip":1.35,"mu":0.98},"rating":10,"exclude":[],"desc":"Much less grip loss in the wet"},
 "offroad_tires":{"label":"Knobby off-road tires","slot":"tires","price":1200,"mods":{"loose_grip":1.2,"mu":0.95},"rating":15,"exclude":[],"desc":"+20% grip on dirt, sand and grass; -5% on asphalt"},
 "snow_tires":{"label":"Winter tires","slot":"tires","price":1300,"mods":{"snow_grip":1.45,"ice_grip":1.35,"wet_grip":1.1,"mu":0.93},"rating":5,"exclude":[],"desc":"+45% grip on snow, +35% on ice; -7% on dry asphalt"},
 "studs_street":{"label":"Street studs","slot":"studs","price":900,"mods":{"ice_grip":1.6,"snow_grip":1.08,"mu":0.97},"rating":5,"exclude":[],"with":["snow_tires"],"desc":"Needs winter tires. +60% ice grip; -3% on asphalt"},
 "studs_rally":{"label":"Rally studs","slot":"studs","price":2100,"mods":{"ice_grip":2.3,"snow_grip":1.15,"mu":0.92,"tire_wear":1.2},"rating":10,"exclude":[],"with":["snow_tires"],"desc":"Needs winter tires. Ice grip x2.3, +15% on snow; -8% on asphalt, faster wear"},
 "studs_spiked":{"label":"Ice-racing spikes","slot":"studs","price":3600,"mods":{"ice_grip":3.0,"snow_grip":1.2,"mu":0.85,"tire_wear":1.4},"rating":15,"exclude":["bike"],"with":["snow_tires"],"desc":"Needs winter tires. Ice grip x3, +20% on snow; -15% on asphalt, heavy wear"},
 "drift_tires":{"label":"Hard drift tires","slot":"tires","price":800,"mods":{"mu":0.9,"tire_wear":0.6},"rating":-10,"exclude":[],"desc":"Easier slides, tires last far longer"},
 "sport_suspension":{"label":"Sport suspension","slot":"suspension","price":1300,"mods":{"steer_deg":1.10},"rating":25,"exclude":[],"desc":"+10% steering response"},
 "rally_suspension":{"label":"Rally suspension","slot":"suspension","price":1600,"mods":{"loose_grip":1.12,"steer_deg":1.05},"rating":25,"exclude":[],"desc":"+12% loose-surface grip, +5% steering"},
 "race_brakes":{"label":"Race brakes","slot":"brakes","price":1400,"mods":{"brake":1.15},"rating":30,"exclude":[],"desc":"+15% braking"},
 "carbon_brakes":{"label":"Carbon-ceramic brakes","slot":"brakes","price":3600,"mods":{"brake":1.3,"mass":0.98},"rating":55,"exclude":[],"desc":"+30% braking, slightly lighter"},
 "aero_kit":{"label":"Aero kit","slot":"aero","price":2600,"add":{"downforce":0.0004},"mods":{"top":0.98},"rating":40,"exclude":["bike"],"desc":"High-speed grip from downforce, -2% top speed"},
 "weight_reduction":{"label":"Weight reduction","slot":"weight","price":1800,"mods":{"mass":.90,"accel":1.05},"rating":35,"exclude":[],"desc":"-10% mass, +5% acceleration"},
 "nitro_kit":{"label":"Nitrous kit","slot":"nitrous","price":1900,"mods":{"accel":1.03,"boost_power":1.3},"rating":20,"exclude":[],"desc":"+30% nitro thrust"},
 "nitro_tank":{"label":"Large nitro bottle","slot":"nitro_tank","price":1500,"mods":{"boost_regen":1.4},"rating":10,"exclude":[],"desc":"+40% nitro refill rate"},
 "close_ratio":{"label":"Close-ratio gearbox","slot":"transmission","price":1600,"mods":{"final_drive":1.12},"rating":25,"exclude":["electric"],"desc":"Shorter gears: quicker launch, earlier shifts"},
 "long_gears":{"label":"Long gearbox","slot":"transmission","price":1600,"mods":{"final_drive":0.9,"top":1.04},"rating":20,"exclude":["electric"],"desc":"Taller gears: +4% top speed, softer launch"},
 "lsd":{"label":"Limited-slip differential","slot":"differential","price":1700,"mods":{"mu":1.04},"rating":25,"exclude":["bike"],"desc":"+4% traction out of corners"},
 "drift_diff":{"label":"Welded drift differential","slot":"differential","price":900,"mods":{"steer_deg":1.12,"front_weight":0.95},"rating":5,"exclude":["bike"],"desc":"More steering lock and a looser rear"},
 "awd_conversion":{"label":"AWD conversion","slot":"drivetrain","price":3200,"set":{"front_drive":.5},"rating":45,"exclude":["bike","electric"],"desc":"Splits drive 50/50 for launches and loose surfaces"},
 "roll_cage":{"label":"Roll cage","slot":"chassis","price":1400,"mods":{"durability":1.4,"mass":1.04},"rating":5,"exclude":[],"desc":"+40% damage resistance, +4% mass"},
 "armor_plating":{"label":"Armor plating","slot":"chassis","price":2600,"mods":{"durability":1.9,"mass":1.15,"accel":0.96},"rating":-10,"exclude":["bike"],"desc":"Nearly doubles damage resistance; heavier car wins contact"}}
const EVENTS := [
 {"id":"club_cup","name":"Redline Club Cup","track":"redline_gp","mode":"circuit","class":"D","license":"","reward":1500,"laps":3},
 {"id":"midnight","name":"Midnight Sprint","track":"redline_gp_reverse","mode":"circuit","class":"B","license":"National_D","reward":4000,"laps":3,"mood":"night"},
 {"id":"endurance","name":"Redline Endurance GP","track":"redline_gp","mode":"circuit","class":"S","license":"Club_C","reward":9500,"laps":12},
 {"id":"spec_cup","name":"Spec Challenge","track":"redline_gp","mode":"circuit","class":"*","license":"","reward":900,"laps":3,"spec_race":true},
 {"id":"rally_cup","name":"Terra Rally Cup","track":"copper_rally","mode":"circuit","family":"rally","class":"*","license":"","reward":1600,"laps":3},
 {"id":"rival_kenji","name":"Kenji Rival Challenge","track":"redline_gp","mode":"circuit","class":"*","license":"","reward":1800,"laps":3,"rival":"Kenji Sato"},
 {"id":"switchback_rally","name":"Switchback Rally Stage","track":"switchback_pass","mode":"rally","class":"*","family":"rally","license":"National_D","reward":2600,"laps":1},
 {"id":"quarry_moto","name":"Quarry Motorcycle Cup","track":"quarry_drift","mode":"circuit","class":"*","family":"bike","license":"National_D","reward":2800,"laps":3},
 {"id":"foundry_open_wheel","name":"Foundry Open-Wheel Cup","track":"foundry_ring","mode":"circuit","class":"*","vehicles":["Open_Wheel_Roadster","Formula_Grand_Prix"],"license":"Club_C","reward":5200,"laps":4},
 {"id":"harbor_drag","name":"Quarter Mile Shootout","track":"quarter_mile","mode":"drag","class":"*","license":"","reward":1400,"laps":1},
 {"id":"breakwater_knockout","name":"Breakwater Knockout","track":"breakwater","mode":"elimination","class":"*","license":"National_D","reward":2400,"laps":99,"max_time":200},
 {"id":"rainmarket_downpour","name":"Rainmarket Downpour","track":"rainmarket","mode":"circuit","class":"*","license":"","reward":2000,"laps":3,"weather_mode":"rain","wetness":0.8},
 {"id":"frostbite_cup","name":"Frostbite Cup","track":"frostbite_ring","mode":"circuit","class":"*","license":"","reward":2200,"laps":3},
 {"id":"glacier_rally","name":"Glacier Rally","track":"glacier_stage","mode":"rally","class":"*","license":"","reward":1900,"laps":1},
 {"id":"black_ice_trophy","name":"Black Ice Trophy","track":"black_ice_lake","mode":"circuit","class":"*","license":"National_D","reward":3000,"laps":3},
 {"id":"quarry_drift_trial","name":"Quarry Drift Trial","track":"quarry_drift","mode":"drift","class":"*","license":"","reward":1750,"laps":5,"max_time":120,"min_score":2500},
 # The Nemesis series: beat each rival one-on-one, in order, to face Viktor Krol.
 {"id":"rival_diego","name":"Nemesis: Diego Morales","track":"harbor_loop","mode":"circuit","class":"*","license":"","reward":2000,"laps":3,"rival":"Diego Morales","after":["rival_kenji"]},
 {"id":"rival_marcus","name":"Nemesis: Marcus Vance","track":"stonebridge","mode":"circuit","class":"*","license":"","reward":2400,"laps":3,"rival":"Marcus Vance","after":["rival_diego"]},
 {"id":"rival_freya","name":"Nemesis: Freya Lind","track":"rainmarket","mode":"circuit","class":"*","license":"","reward":2800,"laps":3,"rival":"Freya Lind","after":["rival_marcus"],"weather_mode":"rain","wetness":0.8},
 {"id":"rival_chloe","name":"Nemesis: Chloe Sterling","track":"foundry_ring","mode":"circuit","class":"*","license":"National_D","reward":3400,"laps":4,"rival":"Chloe Sterling","after":["rival_freya"]},
 {"id":"rival_elena","name":"Nemesis: Elena Rossi","track":"redline_gp_reverse","mode":"circuit","class":"*","license":"National_D","reward":4200,"laps":4,"rival":"Elena Rossi","after":["rival_chloe"],"mood":"sunset"},
 {"id":"rival_viktor","name":"Nemesis Final: Viktor Krol","track":"breakwater","mode":"circuit","class":"*","license":"Club_C","reward":7000,"laps":5,"rival":"Viktor Krol","after":["rival_elena"],"mood":"night"}]
## The career's main road: four chapters that build to the Nemesis final against Viktor
## Krol and the Endurance GP. Every event stays open; these set the recommended order.
## Events not listed here are side events.
const CHAPTERS := [
 {"name":"Chapter 1 · Rookie","goal":"Win your first cup and catch Kenji Sato's eye.","events":["club_cup","spec_cup","harbor_drag","rival_kenji"]},
 {"name":"Chapter 2 · National D","goal":"Earn the National D license, then beat Diego and Marcus.","events":["rainmarket_downpour","rally_cup","rival_diego","breakwater_knockout","rival_marcus"]},
 {"name":"Chapter 3 · Club C","goal":"Take the Club C license, master rain and dirt, and beat Freya and Chloe.","events":["switchback_rally","frostbite_cup","rival_freya","midnight","rival_chloe"]},
 {"name":"Finale · Class S","goal":"Beat Elena, then Viktor Krol under the lights, and win the Endurance GP.","events":["rival_elena","rival_viktor","endurance"]}]

const LICENSE_TESTS := {
	"National_D":{"name":"National D · Braking School","track":"braking_school","mode":"rally","vehicle":"Compact_Rally_Hatch","wetness":0.0,"stop_box":[1060,244,86,88],"medals":[11.5,14.5,18.0]},
	"Club_C":{"name":"Club C · Mixed-surface handling","track":"club_handling","mode":"rally","vehicle":"Hachiroku_Drifter","wetness":0.35,"requires":"National_D","medals":[19.5,23.0,28.5]},
}
var catalog: RR_Catalog
var profile: Dictionary
var sandbox:=false
var last_error:=""
var load_notice := ""
var save_path: String

func _init(assets: RR_Catalog, isolated: bool = false, path: String = PATH) -> void:
	catalog=assets
	sandbox=isolated
	save_path=path
	profile=fresh()

static func fresh() -> Dictionary:
	return {"schema":1,"credits":5000,"owned":{},"active":"","inventory":{},"ledger":{},"history":[],"licenses":{},"achievements":[],"championship":{},"completed_events":{},"rivals":{},"stats":{"wins":0,"races":0,"distance_m":0.0}}

## Whether a part suits a vehicle at all, before any prerequisite parts.
static func fits_vehicle(stats: Dictionary, part: String) -> bool:
	for tag in PARTS[part].exclude:
		if stats.get(tag,false):return false
	for tag in PARTS[part].get("require",[]):
		if not stats.get(tag,false):return false
	return true

static func unlocked_garage(assets: RR_Catalog) -> RR_Career:
	var isolated := RR_Career.new(assets,true)
	for vehicle: String in assets.ids():
		isolated.profile.owned[vehicle] = isolated.new_instance(vehicle,"default")
		var stats: Dictionary = assets.definition(vehicle).stats
		for part: String in PARTS:
			# Studs are stocked too; fitting them still needs winter tires on the car.
			if fits_vehicle(stats,part):isolated.profile.inventory[vehicle+"_"+part] = true
	var ids := assets.ids()
	if not ids.is_empty():isolated.profile.active = str(ids.front())
	return isolated

func load_profile() -> bool:
	last_error = ""
	load_notice = ""
	if sandbox:
		return true
	var primary := RR_SaveStore.read_detailed(save_path)
	var data: Variant = primary.get("value")
	if unsupported_version(data):
		last_error = "Unsupported career save version."
		return false
	if valid(data):
		profile = data
		return true
	var backup := RR_SaveStore.read_detailed(save_path+".bak")
	data = backup.get("value")
	if valid(data):
		profile = data
		load_notice = "Career recovered from the previous save."
		return true
	if unsupported_version(data):
		last_error = "Unsupported career backup version."
		return false
	if primary.error == ERR_FILE_NOT_FOUND and backup.error == ERR_FILE_NOT_FOUND:
		load_notice = "No career save yet. Choose a free starter to begin."
		return true
	for attempt in [primary,backup]:
		if attempt.error not in [OK,ERR_FILE_CORRUPT,ERR_FILE_NOT_FOUND]:
			last_error = "Could not read the career save: " + error_string(attempt.error)
			return false
	last_error = "Career save is damaged and no valid backup is available."
	return false

static func unsupported_version(data: Variant) -> bool:
	return data is Dictionary and data.has("schema") and data.schema != 1

func valid(value: Variant) -> bool:
	if not value is Dictionary or value.get("schema")!=1:
		return false
	if not bounded(value.get("credits"), 0.0, 1e9):
		return false
	for key in ["owned","inventory","ledger","licenses","championship","stats","completed_events","rivals"]:
		if not value.get(key) is Dictionary:
			return false
	if not value.get("history") is Array or not value.get("achievements") is Array or value.history.size()>2000 or value.owned.size()>OWNED_LIMIT:
		return false
	for row in value.history:
		if not row is Dictionary or not row.get("event") is String or not row.get("vehicle") is String or not bounded(row.get("place"), 1, 16) or not bounded(row.get("payout"), 0, 1e9):
			return false
	for license in value.licenses:
		if license not in ["National_D", "Club_C"] or not bounded(value.licenses[license], 1, 3):
			return false
	for id in value.owned:
		var v: Variant=value.owned[id]
		if not RR_SaveStore.safe_id(str(id)) or not v is Dictionary or not v.get("presets") is Dictionary:
			return false
		var definition := catalog.definition(str(v.get("vehicle", "")))
		if definition.is_empty() or not definition.liveries.has(v.get("livery")) or not bounded(v.get("condition"), 0.35, 1.0) or not valid_stats(v):
			return false
		if not valid_build(v, str(id), definition.stats, value.inventory):
			return false
		for preset in v.presets.values():
			if not valid_build(preset, str(id), definition.stats, value.inventory):
				return false
	var active: Variant = value.get("active")
	return valid_stats(value.stats) and valid_championship(value.championship) and active is String and (active == "" if value.owned.is_empty() else value.owned.has(active))

static func bounded(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= low and float(value) <= high

static func valid_stats(value: Dictionary) -> bool:
	return bounded(value.get("races"), 0.0, 1e9) and bounded(value.get("wins"), 0.0, float(value.races)) and bounded(value.get("distance_m"), 0.0, 1e12)

static func valid_build(value: Variant, id: String, stats: Dictionary, inventory: Dictionary) -> bool:
	if not value is Dictionary or not value.get("parts") is Dictionary or not value.get("tuning") is Dictionary:
		return false
	var tuning: Dictionary = value.tuning
	if not bounded(tuning.get("brake_bias"), 0.35, 0.75) or not bounded(tuning.get("final_drive"), 0.85, 1.15) or not bounded(tuning.get("steering"), 0.75, 1.25):
		return false
	for slot in value.parts:
		var part: Variant = value.parts[slot]
		if not part is String or not PARTS.has(part) or PARTS[part].slot != slot or inventory.get(id + "_" + part) != true:
			return false
		for tag in PARTS[part].exclude:
			if stats.get(tag, false):
				return false
		for tag in PARTS[part].get("require",[]):
			if not stats.get(tag, false):
				return false
		for needed in PARTS[part].get("with",[]):
			if needed not in value.parts.values():
				return false
	return true

func commit(next: Dictionary) -> bool:
	if not sandbox and next.get("achievements") is Array and (next.get("credits") is int or next.get("credits") is float):award_collections(next)
	if not valid(next):
		last_error="Invalid career transaction."
		return false
	if not sandbox:
		var err:=RR_SaveStore.write(save_path,next,valid)
		if err!=OK:
			last_error="Save failed: "+error_string(err)
			return false
	profile=next
	last_error=""
	load_notice=""
	return true

func new_instance(vehicle: String,livery: String,used: bool = false) -> Dictionary:
	return {"vehicle":vehicle,"livery":livery,"parts":{},"tuning":{"brake_bias":.62,"final_drive":1.0,"steering":1.0},"presets":{},"wins":0,"races":0,"distance_m":18000.0 if used else 0.0,"condition":.85 if used else 1.0}

func choose_starter(id: String) -> bool:
	if not profile.owned.is_empty() or not STARTERS.has(id):return false
	var n:=profile.duplicate(true)
	var instance:=Crypto.new().generate_random_bytes(16).hex_encode()
	n.owned[instance]=new_instance(id,"default")
	n.active=instance
	return commit(n)

func dealer(used: bool = false) -> Array:
	var rows:=[]
	for id: String in catalog.ids():
		var d:=catalog.definition(id)
		var rating := RR_Benchmarks.build_rating(d.stats)
		rows.append({"vehicle":id,"brand":BRANDS[d.family],"price":roundi(float(d.stats.price)*(.68 if used else 1.0)),"class":RR_Benchmarks.class_name_for(rating),"rating":rating,"used":used,"thumbnail":d.get("thumbnail",""),
			"tier_label":RR_VehicleProfile.tier_label(d),"specialty":RR_VehicleProfile.specialty(d),"specialty_label":RR_VehicleProfile.specialty_label(d)})
	return rows

func buy_vehicle(id: String,used: bool = false) -> bool:
	var d:=catalog.definition(id)
	if d.is_empty() or profile.owned.size()>=OWNED_LIMIT:return false
	var price:=roundi(float(d.stats.price)*(.68 if used else 1.0))
	if float(profile.credits)<price:return false
	var n:=profile.duplicate(true)
	n.credits-=price
	var instance:=Crypto.new().generate_random_bytes(16).hex_encode()
	n.owned[instance]=new_instance(id,"default",used)
	n.active=instance
	if n.owned.size()>=10 and not n.achievements.has("growing_garage"):n.achievements.append("growing_garage")
	return commit(n)

func select_instance(id: String) -> bool:
	if not profile.owned.has(id):return false
	var n:=profile.duplicate(true)
	n.active=id
	return commit(n)

func set_livery(id: String, livery: String) -> bool:
	if not profile.owned.has(id):return false
	var definition := catalog.definition(profile.owned[id].vehicle)
	if not definition.liveries.has(livery):return false
	var next := profile.duplicate(true)
	next.owned[id].livery = livery
	return commit(next)

func unequip(id: String, part: String) -> bool:
	if not profile.owned.has(id) or not PARTS.has(part):return false
	var slot: String = PARTS[part].slot
	if profile.owned[id].parts.get(slot) != part:return false
	var next := profile.duplicate(true)
	next.owned[id].parts.erase(slot)
	# Studs come off with the winter tires they are fitted to.
	drop_orphans(next.owned[id].parts)
	return commit(next)

func compatible(id: String,part: String) -> bool:
	if not profile.owned.has(id) or not PARTS.has(part):return false
	var stats: Dictionary=catalog.definition(profile.owned[id].vehicle).stats
	for tag in PARTS[part].exclude:
		if stats.get(tag,false):return false
	for tag in PARTS[part].get("require",[]):
		if not stats.get(tag,false):return false
	for needed in PARTS[part].get("with",[]):
		if needed not in profile.owned[id].parts.values():return false
	return true

func buy_equip(id: String,part: String) -> bool:
	if not compatible(id,part):return false
	var n:=profile.duplicate(true)
	var item: Dictionary=PARTS[part]
	# Each owned car gets a separate purchased part inventory. Re-equipping is free.
	var key:=id+"_"+part
	if not n.inventory.has(key):
		if float(n.credits)<float(item.price):return false
		n.credits-=item.price
		n.inventory[key]=true
	n.owned[id].parts[item.slot]=part
	drop_orphans(n.owned[id].parts)
	return commit(n)

## Removes parts whose prerequisite part is no longer fitted (studs without winter tires).
static func drop_orphans(parts: Dictionary) -> void:
	for slot in parts.keys():
		for needed in PARTS[parts[slot]].get("with",[]):
			if needed not in parts.values():
				parts.erase(slot)
				break

func tune(id: String,values: Dictionary,preset: String = "") -> bool:
	if not profile.owned.has(id):return false
	var n:=profile.duplicate(true)
	var t: Dictionary=n.owned[id].tuning
	t.brake_bias=clampf(float(values.get("brake_bias",t.brake_bias)),.35,.75)
	t.final_drive=clampf(float(values.get("final_drive",t.final_drive)),.85,1.15)
	t.steering=clampf(float(values.get("steering",t.steering)),.75,1.25)
	if not preset.is_empty() and preset.length()<=40:n.owned[id].presets[preset]={"tuning":t.duplicate(true),"parts":n.owned[id].parts.duplicate(true)}
	return commit(n)

func apply_preset(id: String,preset: String) -> bool:
	if not profile.owned.has(id) or not profile.owned[id].presets.has(preset):return false
	var n:=profile.duplicate(true)
	var p: Dictionary=n.owned[id].presets[preset]
	for part in p.parts.values():
		if not n.inventory.has(id+"_"+str(part)) or not compatible(id,part):return false
	n.owned[id].parts=p.parts.duplicate(true)
	n.owned[id].tuning=p.tuning.duplicate(true)
	return commit(n)

func effective(id: String) -> Dictionary:
	if not profile.owned.has(id):return {}
	var v: Dictionary=profile.owned[id]
	var s: Dictionary=catalog.definition(v.vehicle).stats
	var slots: Array=v.parts.keys()
	slots.sort()
	for slot in slots:
		apply_part(s,PARTS[v.parts[slot]])
	s.brake_bias=clampf(float(v.tuning.brake_bias),.35,.75)
	s.final_drive=float(s.get("final_drive",1.0))*clampf(float(v.tuning.final_drive),.85,1.15)
	s.steer_deg*=clampf(float(v.tuning.steering),.75,1.25)
	s.rating=RR_Benchmarks.build_rating(s)
	return s

static func apply_part(s: Dictionary, part: Dictionary) -> void:
	for key in part.get("mods",{}):
		s[key]=float(s.get(key,STAT_DEFAULTS.get(key,1.0)))*float(part.mods[key])
	for key in part.get("add",{}):
		s[key]=float(s.get(key,STAT_DEFAULTS.get(key,0.0)))+float(part.add[key])
	for key in part.get("set",{}):
		s[key]=part.set[key]
	s.front_weight=clampf(float(s.front_weight),0.38,0.64)

static func part_caption(part_id: String) -> String:
	var part: Dictionary = PARTS[part_id]
	return "%s · %s · %d cr · %s" % [part.label,str(part.slot).replace("_"," ").capitalize(),int(part.price),part.desc]

func eligible(event: Dictionary,id: String) -> bool:
	return event_entry_issue(event,id).is_empty()

func event_entry_issue(event: Dictionary,id: String) -> String:
	var build := effective(id)
	if build.is_empty():
		return "Choose a vehicle in the garage."
	for required: String in event.get("after",[]):
		if int(profile.completed_events.get(required,0)) < 1:
			var before := required
			for candidate: Dictionary in EVENTS:
				if candidate.id == required:before = str(candidate.name)
			return "Win %s first." % before
	var license_id := str(event.get("license",""))
	if not license_id.is_empty() and not profile.licenses.has(license_id):
		return "Earn the %s license." % license_id.replace("_"," ")
	var vehicle := str(profile.owned[id].vehicle)
	return event_vehicle_issue(event,vehicle,catalog.definition(vehicle),int(build.rating))

static func event_vehicle_issue(event: Dictionary, vehicle: String, definition: Dictionary, rating: int) -> String:
	if event.has("vehicles") and vehicle not in event.vehicles:
		return "This event requires one of its listed models."
	if event.has("family") and definition.family != event.family:
		return "This event requires a %s vehicle." % event.family
	var required := str(event.get("class","*"))
	var actual := RR_Benchmarks.class_name_for(rating)
	if required != "*" and required != actual:
		return "Class %s required. Your build is Class %s." % [required,actual]
	return ""

static func matches_event(event: Dictionary, vehicle: String, definition: Dictionary, rating: int) -> bool:
	return event_vehicle_issue(event,vehicle,definition,rating).is_empty()

## Whether the player has won this event at least once.
func won_event(event_id: String) -> bool:
	for entry: Dictionary in profile.get("history",[]):
		if entry.get("event") == event_id and int(entry.get("place",0)) == 1:
			return true
	return false

## Chapter (1-based) that lists the event, or 0 for a side event.
static func chapter_of(event_id: String) -> int:
	for i in range(CHAPTERS.size()):
		if event_id in CHAPTERS[i].events:
			return i+1
	return 0

static func event_by_id(event_id: String) -> Dictionary:
	for event: Dictionary in EVENTS:
		if event.id == event_id:
			return event
	return {}

## Where the player stands on the main road: the current chapter, the next event to win
## (empty once the finale is won) and how many main-road events are won.
func story() -> Dictionary:
	var won := 0
	var total := 0
	var next := ""
	var chapter := CHAPTERS.size()-1
	for i in range(CHAPTERS.size()):
		for event_id: String in CHAPTERS[i].events:
			total += 1
			if won_event(event_id):
				won += 1
			elif next.is_empty():
				next = event_id
				chapter = i
	return {"chapter":chapter,"next":next,"won":won,"total":total}

## One line for the events page: chapter, goal and the next event, with any license it needs.
func story_line() -> String:
	var state := story()
	var chapter: Dictionary = CHAPTERS[int(state.chapter)]
	if str(state.next).is_empty():
		return "Career complete · %d/%d main events won. Side events and championships remain open." % [state.won,state.total]
	var event := event_by_id(str(state.next))
	var line := "%s · %s\nNext: %s (%d/%d main events won)" % [chapter.name,chapter.goal,event.name,state.won,state.total]
	var license := str(event.get("license",""))
	if not license.is_empty() and int(profile.get("licenses",{}).get(license,0)) <= 0:
		line += "\nNeeds the %s license first." % license.replace("_"," ")
	return line

func grant_license(id: String,seconds: float,valid_run: bool) -> bool:
	if not valid_run or not is_finite(seconds) or seconds <= 0.0:return false
	if not can_enter_license(id):return false
	var l: Array=LICENSE_TESTS[id].medals
	var medal:=3 if seconds<=l[0] else (2 if seconds<=l[1] else (1 if seconds<=l[2] else 0))
	if medal==0:return false
	var n:=profile.duplicate(true)
	n.licenses[id]=maxi(medal,int(n.licenses.get(id,0)))
	if not n.achievements.has("clean_sweep"):n.achievements.append("clean_sweep")
	return commit(n)

func can_enter_license(id: String) -> bool:
	if not LICENSE_TESTS.has(id):return false
	var requirement := str(LICENSE_TESTS[id].get("requires",""))
	return requirement.is_empty() or profile.licenses.has(requirement)

func settle_license(result: Dictionary, id: String) -> bool:
	if sandbox or not can_enter_license(id) or result.get("context") != "license" or result.get("license") != id:
		return false
	var challenge: Dictionary = LICENSE_TESTS[id]
	var rows: Variant = result.get("rows")
	if result.get("track") != challenge.track or result.get("mode") != challenge.mode or not valid_result_rows(rows) or rows.size() != 1:
		return false
	if not bounded(result.get("wetness"),float(challenge.wetness)-0.0001,float(challenge.wetness)+0.0001):return false
	var row: Dictionary = rows[0]
	if not row.player or row.get("vehicle") != challenge.vehicle or row.status != "FINISHED" or row.get("resets") != 0:
		return false
	if challenge.has("stop_box") and not row.get("stop_passed",false):return false
	return grant_license(id,float(row.time),true)

func settle(result: Dictionary,event: Dictionary,id: String) -> bool:
	last_error = "Result does not match an eligible, unsettled career event."
	var run:=str(result.get("run_id",""))
	var canonical: Dictionary = {}
	for candidate: Dictionary in EVENTS:
		if candidate.id == event.get("id"):
			canonical = candidate
			break
	if sandbox or canonical.is_empty() or result.get("context")!="career" or not RR_SaveStore.safe_id(run) or profile.ledger.has(run) or not eligible(canonical,id):return false
	event = canonical
	if result.get("event_id") != event.id or result.get("instance_id") != id:
		return false
	if result.get("track")!=event.track or result.get("mode")!=event.mode:return false
	var rows: Variant = result.get("rows")
	if not valid_result_rows(rows):
		return false
	var player: Array = rows.filter(func(r: Dictionary)->bool:return r.player)
	if player.size()!=1:return false
	var row: Dictionary=player[0]
	if event.has("rival") and (rows.size() != 2 or not rows.any(func(entry: Dictionary) -> bool: return not entry.player and entry.name == event.rival)):
		return false
	if row.get("vehicle")!=profile.owned[id].vehicle:
		return false
	if row.status == "FINISHED":
		if event.mode == "circuit" and row.get("laps") != event.laps:return false
		if event.mode == "rally":
			var course: Variant = RR_Catalog.read_json("res://data/tracks/%s.json" % event.track)
			if not course is Dictionary or not row.get("sectors") is Array or row.sectors.size() != course.gates.size()-1 or row.get("last_gate") != course.gates.size()-1:
				return false
	var n:=profile.duplicate(true)
	var qualified: bool = row.status == "FINISHED" and float(row.score) >= float(event.get("min_score",0))
	var payout:=roundi(float(event.reward)*clampf(1.0-(int(row.place)-1)*.18,.12,1.0)) if qualified else 0
	var specialist := qualified and RR_VehicleProfile.matches_focus(catalog.definition(str(row.vehicle)),event)
	if specialist:
		payout = roundi(payout*RR_VehicleProfile.SPECIALIST_BONUS)
	n.credits+=payout
	n.ledger[run]=true
	n.stats.races+=1
	n.stats.distance_m+=float(row.distance_m)
	n.owned[id].races+=1
	n.owned[id].distance_m+=float(row.distance_m)
	if bounded(row.get("condition"), 0.35, 1.0):
		n.owned[id].condition = row.condition
	if qualified and int(row.place)==1:
		n.stats.wins+=1
		n.owned[id].wins+=1
		n.completed_events[event.id]=int(n.completed_events.get(event.id,0))+1
		if not n.achievements.has("first_checkered_flag"):n.achievements.append("first_checkered_flag")
		if event.has("rival"):
			n.rivals[event.rival]=int(n.rivals.get(event.rival,0))+1
			if n.rivals.size() >= RR_AIDriver.RIVALS.size() and not n.achievements.has("nemesis"):n.achievements.append("nemesis")
	if qualified and event.mode == "drift" and float(row.score)>=10000 and not n.achievements.has("sideways_legend"):n.achievements.append("sideways_legend")
	n.history.append({"run":run,"event":event.id,"vehicle":row.vehicle,"instance":id,"place":row.place,"time":row.time,"best":row.get("best"),"payout":payout,"score":row.score,"specialist":specialist})
	if n.history.size()>2000:n.history.pop_front()
	return commit(n)

static func valid_result_rows(rows: Variant) -> bool:
	if not rows is Array or rows.is_empty() or rows.size() > 16:
		return false
	var place := 0
	for row in rows:
		place += 1
		if not row is Dictionary or not row.get("player") is bool or not row.get("name") is String or row.get("place") != place:
			return false
		if row.get("status") not in ["FINISHED", "DNF", "ELIMINATED"] or not bounded(row.get("time"), 0.0, 3601.0):
			return false
		if not bounded(row.get("distance_m"), 0.0, 1e6) or not bounded(row.get("score"), 0.0, 1e9):
			return false
		if row.get("best") != null and not bounded(row.best, 0.0, 3601.0):
			return false
	return true

func create_championship(name: String,rounds: Array,opponents: Array) -> bool:
	var n:=profile.duplicate(true)
	n.championship={"name":name.strip_edges(),"rounds":rounds.duplicate(true),"opponents":opponents.duplicate(true),"round":0,"points":{},"wins":{},"best_finish":{},"ledger":{}}
	if not valid_championship(n.championship):
		return false
	var courses := RR_TrackLibrary.new(catalog)
	courses.refresh()
	for round in rounds:
		var track: Variant = courses.course(round.track)
		if not track is Dictionary or "circuit" not in track.get("modes", []):
			return false
	return commit(n)

static func valid_championship(value: Dictionary) -> bool:
	if value.is_empty():
		return true
	if not value.get("name") is String or value.name.is_empty() or value.name.length() > 80:
		return false
	if not value.get("rounds") is Array or value.rounds.is_empty() or value.rounds.size() > 24 or not bounded(value.get("round"), 0, value.rounds.size()):
		return false
	for entry in value.rounds:
		if not entry is Dictionary or not RR_SaveStore.safe_id(str(entry.get("track", ""))) or not bounded(entry.get("laps"), 1, 99):
			return false
	if not value.get("opponents") is Array or value.opponents.is_empty() or value.opponents.size() > 15:
		return false
	var names := {}
	for rival in value.opponents:
		if not rival is String or names.has(rival) or not RR_AIDriver.RIVALS.any(func(entry: Dictionary) -> bool: return entry.name == rival):
			return false
		names[rival] = true
	for key in ["points", "wins", "ledger"]:
		if not value.get(key) is Dictionary:
			return false
	return value.get("best_finish", {}) is Dictionary

func championship_round(result: Dictionary) -> bool:
	var c: Dictionary=profile.championship
	var run:=str(result.get("run_id",""))
	if sandbox or c.is_empty() or int(c.round)>=c.rounds.size() or c.ledger.has(run) or not RR_SaveStore.safe_id(run) or result.get("context")!="championship":return false
	if result.get("round") != c.round or result.get("track") != c.rounds[int(c.round)].track or result.get("mode") != "circuit" or not valid_result_rows(result.get("rows")):
		return false
	var players := 0
	var names := {}
	for row in result.rows:
		if names.has(row.name):
			return false
		names[row.name] = true
		if row.player:
			players += 1
		elif row.name not in c.opponents:
			return false
		if row.status == "FINISHED" and row.get("laps") != c.rounds[int(c.round)].laps:
			return false
	if players != 1:
		return false
	var n:=profile.duplicate(true)
	var ch: Dictionary=n.championship
	ch.best_finish = ch.get("best_finish", {})
	for r: Dictionary in result.rows:
		var key := str(r.name)
		# Saved points come back from JSON as floats; keep every tally an integer, including
		# drivers who score nothing this round.
		ch.points[key] = int(ch.points.get(key,0))
		if r.status!="FINISHED":continue
		var place:=int(r.place)
		ch.points[key]=int(ch.points.get(key,0))+(int(POINTS[place-1]) if place<=POINTS.size() else 0)
		ch.wins[key]=int(ch.wins.get(key,0))+int(place==1)
		ch.best_finish[key]=mini(int(ch.best_finish.get(key,place)),place)
	ch.round+=1
	ch.ledger[run]=true
	return commit(n)

func championship_standings() -> Array:
	var cup: Dictionary = profile.championship
	var table := []
	for name in cup.get("points", {}):
		table.append({"name":name,"points":int(cup.points[name]),"wins":int(cup.wins.get(name,0)),"best":int(cup.get("best_finish",{}).get(name,99))})
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.points != b.points:return a.points > b.points
		if a.wins != b.wins:return a.wins > b.wins
		if a.best != b.best:return a.best < b.best
		return str(a.name) < str(b.name))
	return table
