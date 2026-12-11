extends RefCounted
class_name RR_DailyChallenge
## One fixed race a day, the same for everyone with this build: the date seeds the course,
## car, mode, weather and time of day. Each finished attempt goes on a local leaderboard
## for that date, kept in user data with the five best runs.

const PATH := "user://daily/challenges.json"
const MODES := ["circuit","checkpoint","time_trial","drift"]
const WEATHER := ["clear","clear","rain","changing"]
const MOODS := ["day","day","sunset","night"]
const KEEP_DAYS := 60

## Today's date key, YYYY-MM-DD, from the local clock.
static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year,d.month,d.day]

static func seed_for(date_key: String) -> int:
	return absi(hash("redline-daily-"+date_key)) % 2000000000+1

## The challenge's race configuration, ready for launch(), or {} if nothing fits.
static func challenge(date_key: String, library: RR_TrackLibrary, catalog: RR_Catalog) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(date_key)
	var courses: Array = []
	for id: String in library.shipped:
		var data: Variant = library.course(id)
		if data is Dictionary and "circuit" in data.get("modes",[]) and bool(data.get("closed",false)):
			courses.append(id)
	courses.sort()
	var vehicles: Array = catalog.ids().filter(func(id: String) -> bool:
		var definition := catalog.definition(id)
		return not definition.is_empty() and not bool(definition.stats.get("bike",false)))
	vehicles.sort()
	if courses.is_empty() or vehicles.is_empty():return {}
	var track_id: String = courses[rng.randi_range(0,courses.size()-1)]
	var vehicle: String = vehicles[rng.randi_range(0,vehicles.size()-1)]
	var liveries: Array = catalog.definition(vehicle).liveries.keys()
	liveries.sort()
	var mode: String = MODES[rng.randi_range(0,MODES.size()-1)]
	var weather: String = WEATHER[rng.randi_range(0,WEATHER.size()-1)]
	var mood: String = MOODS[rng.randi_range(0,MOODS.size()-1)]
	var config := {"track":track_id,"mode":mode,"vehicle_ids":[vehicle],"liveries":[liveries[0] if not liveries.is_empty() else "default"],
		"laps":3,"count":1 if mode in ["time_trial","checkpoint"] else 8,"weather_mode":weather,"wetness":0.0 if weather != "rain" else 0.8,
		"mood":mood,"seed":seed_for(date_key),"context":"quick","daily":date_key}
	if mode == "drift":config.max_time = 90
	return config

## What is being measured, and whether higher is better.
static func metric(mode: String) -> Dictionary:
	match mode:
		"drift":return {"name":"points","higher":true}
		"time_trial":return {"name":"best lap","higher":false}
	return {"name":"time","higher":false}

## The player's measured value for a finished result row, or null when it does not count.
static func value_for(mode: String, row: Dictionary) -> Variant:
	if row.status != "FINISHED":return null
	match mode:
		"drift":return float(row.score)
		"time_trial":return row.best
	return float(row.time)

static func describe(config: Dictionary, catalog: RR_Catalog, library: RR_TrackLibrary) -> String:
	if config.is_empty():return "No daily challenge is available."
	var vehicle := str(config.vehicle_ids[0])
	var name := str(catalog.definition(vehicle).get("name",vehicle))
	return "%s · %s on %s · %s, %s" % [str(config.mode).replace("_"," ").capitalize(),name,library.display_name(str(config.track)),
		{"clear":"clear","rain":"rain","changing":"changing weather"}[config.weather_mode],config.mood]

static func load_board(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

## Adds a run to the date's board. Returns the run's rank (1 = best) or 0 if it did not count.
static func submit(date_key: String, mode: String, row: Dictionary, path: String = PATH) -> int:
	var value: Variant = value_for(mode,row)
	if value == null:return 0
	var board := load_board(path)
	var day: Dictionary = board.get(date_key,{"mode":mode,"runs":[]})
	var runs: Array = day.get("runs",[])
	var entry := {"value":float(value),"at":Time.get_datetime_string_from_system()}
	runs.append(entry)
	var higher: bool = metric(mode).higher
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.value) > float(b.value) if higher else float(a.value) < float(b.value))
	var rank := runs.find(entry)+1
	day.runs = runs.slice(0,5)
	day.mode = mode
	board[date_key] = day
	# Forget old days.
	var keys := board.keys()
	keys.sort()
	while keys.size() > KEEP_DAYS:
		board.erase(keys.pop_front())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:return 0
	file.store_string(JSON.stringify(board,"\t"))
	return rank if rank <= 5 else 0

static func board_text(date_key: String, path: String = PATH) -> String:
	var day: Dictionary = load_board(path).get(date_key,{})
	var runs: Array = day.get("runs",[])
	if runs.is_empty():return "No runs yet today."
	var mode := str(day.get("mode","circuit"))
	var lines: Array[String] = []
	for index in range(runs.size()):
		var value := float(runs[index].value)
		lines.append("%d. %s" % [index+1,("%.0f pts" % value) if mode == "drift" else ("%.3f s" % value)])
	return "Today's best (%s):\n%s" % [metric(mode).name,"\n".join(lines)]
