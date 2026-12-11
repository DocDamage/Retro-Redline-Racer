extends RefCounted
class_name RR_RaceArchive
const RECORD_MODES := ["circuit","time_trial","drift","drag","rally","elimination","checkpoint"]

var assets: RR_Catalog
var base: String
var replay_tracks: RR_TrackLibrary

func _init(catalog: RR_Catalog, directory: String = "user://") -> void:
	assets = catalog
	base = directory
	replay_tracks = RR_TrackLibrary.new(catalog)

func replay_dir() -> String:
	return base.path_join("replays")

func ghost_path(key: String) -> String:
	return base.path_join("ghosts").path_join(key + ".json")

func replay_ids() -> Array:
	var result := []
	if not DirAccess.dir_exists_absolute(replay_dir()):
		return result
	for filename in DirAccess.get_files_at(replay_dir()):
		if filename.get_extension() == "json" and RR_SaveStore.safe_id(filename.get_basename()):
			result.append(filename.get_basename())
	result.sort_custom(func(a: String,b: String)->bool:
		return FileAccess.get_modified_time(replay_dir().path_join(a+".json")) > FileAccess.get_modified_time(replay_dir().path_join(b+".json")))
	return result

func save_replay(session: RR_RaceSession) -> Error:
	if session.state != "RESULTS" or session.session_context == "replay" or not RR_SaveStore.safe_id(session.run_id):
		return ERR_INVALID_DATA
	var entry := {"schema":1,"result":session.result,"samples":session.replay,"mood":session.mood,"weather_mode":session.weather_mode}
	if not valid_replay(entry):
		return ERR_INVALID_DATA
	if is_instance_valid(session.track) and not replay_tracks.is_shipped(entry.result.track):
		var course := session.track.spec
		if not valid_replay_course(course,entry.result):
			return ERR_INVALID_DATA
		if JSON.stringify(course,"",true,true).to_utf8_buffer().size() > RR_TrackLibrary.MAX_FILE_BYTES:
			return ERR_OUT_OF_MEMORY
		entry.course = course
	var ids: Array = entry.result.rows.map(func(row: Dictionary): return row.id)
	var packed := RR_Replay.pack_samples(entry.samples,ids)
	if packed.is_empty():
		return ERR_OUT_OF_MEMORY
	entry.schema = 2
	entry.frame_count = entry.samples.size()
	entry.frames = packed
	entry.frame_digest = packed.sha256_text()
	entry.erase("samples")
	return RR_SaveStore.write(replay_dir().path_join(session.run_id+".json"),entry,Callable(),"")

func load_replay(id: String) -> Dictionary:
	if not RR_SaveStore.safe_id(id):
		return {}
	var loaded := {}
	RR_SaveStore.recover(replay_dir().path_join(id+".json"),func(value: Variant) -> bool:
		var ids := replay_ids_from_result(value)
		if ids.is_empty() or value.result.run_id != id:
			return false
		if value.has("course") and not valid_replay_course(value.course,value.result):
			return false
		var frames: Variant = value.get("samples")
		if value.get("schema") == 2:
			var packed: Variant = value.get("frames")
			if not packed is String or packed.sha256_text() != value.get("frame_digest"):
				return false
			frames = RR_Replay.unpack_samples(packed,value.get("frame_count"),ids)
		elif value.get("schema") != 1:
			return false
		if not RR_Replay.valid_samples(frames,ids):
			return false
		loaded.merge({"schema":1,"result":value.result,"samples":frames,"mood":value.get("mood","day"),"weather_mode":value.get("weather_mode","fixed")})
		if value.has("course"):
			loaded.course = value.course
		return true)
	return loaded

func valid_replay_course(course: Variant, result: Dictionary) -> bool:
	return (course is Dictionary and course.get("id") == result.track
		and not replay_tracks.is_shipped(result.track) and course.get("revision") == result.revision
		and replay_tracks.validate(course).is_empty() and result.mode in course.modes
		and RR_TrackLibrary.revision(course) == result.revision)

func valid_replay(value: Variant) -> bool:
	var ids := replay_ids_from_result(value)
	return not ids.is_empty() and value.get("schema") == 1 and RR_Replay.valid_samples(value.get("samples"),ids)

func replay_ids_from_result(value: Variant) -> Array:
	if not value is Dictionary or not value.get("result") is Dictionary:
		return []
	var result: Dictionary = value.result
	if not RR_SaveStore.safe_id(str(result.get("run_id",""))) or not RR_SaveStore.safe_id(str(result.get("track",""))) or not RR_SaveStore.safe_id(str(result.get("revision",""))) or not result.get("mode") is String:
		return []
	if value.get("mood","day") not in ["day","sunset","night"] or not RR_Career.valid_result_rows(result.get("rows")):
		return []
	if value.get("weather_mode","fixed") not in ["fixed","clear","rain"]:
		return []
	var ids := []
	for row: Dictionary in result.rows:
		if not row.get("id") is String or not RR_SaveStore.safe_id(row.id) or row.id in ids or not row.get("vehicle") is String or not row.get("livery") is String:
			return []
		var definition := assets.definition(row.vehicle)
		if definition.is_empty() or not definition.liveries.has(row.livery):
			return []
		ids.append(row.id)
	return ids

func record_key(session: RR_RaceSession, car: RR_Vehicle) -> String:
	var rules := [session.track.spec.id,session.track.spec.revision,RR_RaceSession.PHYSICS_REV,session.mode,
		session.target_laps,session.max_time,session.weather_target,car.definition.id,car.model.stats,
		session.router.manual,session.router.absolute_mode,session.router.abs_enabled,session.router.tcs_enabled,
		car.damage_enabled,session.vehicles.size(),session.difficulty,session.seed_value,session.run_config.get("guide",false),
		session.steering_assist,session.launch_control,session.reset_delay]
	if session.catch_up:rules.append("catch_up")
	if session.mode == "drift":
		rules.append(RR_RaceSession.DRIFT_RULE_REV)
	rules.append_array(session.weather_record_settings())
	if not session.track.spec.get("pits",[]).is_empty():
		rules.append(RR_RaceSession.PIT_RULE_REV)
	if session.vehicles.size() > session.player_count:
		rules.append(RR_AIDriver.TRAFFIC_REV)
	return JSON.stringify(rules,"",true,true).sha256_text()

func record_path(key: String) -> String:
	return base.path_join("records").path_join(key+".json")

func record(session: RR_RaceSession, car: RR_Vehicle) -> Error:
	if session.state != "RESULTS" or session.session_context != "quick" or session.mode in ["lab","pursuit"] or not session.records_eligible:
		return OK
	var row: Dictionary = session.progress[car.id]
	var classified: bool = row.status == "FINISHED" or (session.mode == "elimination" and row.status == "ELIMINATED")
	if not row.player or not classified or int(row.resets) != 0:
		return OK
	var metric := "time"
	var value: Variant = row.time
	match session.mode:
		"time_trial": value = row.best
		"drift":
			metric = "score"
			value = row.score
		"elimination":
			metric = "survival"
		"circuit":
			if row.valid_laps != row.laps:return OK
	if not RR_TrackLibrary.number(value,0.001,1e9):
		return OK
	var key := record_key(session,car)
	var old := best(key)
	if not old.is_empty() and (float(old.value) <= float(value) if metric == "time" else float(old.value) >= float(value)):
		return OK
	var entry := {"schema":1,"key":key,"metric":metric,"value":value,"run_id":session.run_id,"mode":session.mode,"track":session.track.spec.id,
		"course_name":session.track.spec.name,"revision":session.track.spec.revision,"vehicle":car.definition.id,
		"weather_mode":session.weather_mode,"starting_wetness":session.initial_wetness,"target_wetness":session.weather_target,
		"laps":session.target_laps,"grid":session.vehicles.size(),"seed":session.seed_value}
	return RR_SaveStore.write(record_path(key),entry,valid_record.bind(key))

func best(key: String) -> Dictionary:
	if not RR_SaveStore.safe_id(key):
		return {}
	var entry: Variant = RR_SaveStore.recover(record_path(key),valid_record.bind(key))
	return entry if entry is Dictionary else {}

func valid_record(entry: Variant, key: String) -> bool:
	if not entry is Dictionary or entry.get("schema") != 1 or entry.get("key") != key or not RR_TrackLibrary.number(entry.get("value"),0.001,1e9):
		return false
	var mode: Variant = entry.get("mode")
	if mode not in RECORD_MODES or not entry.get("track") is String or not RR_SaveStore.safe_id(entry.track):
		return false
	var metric := "score" if mode == "drift" else ("survival" if mode == "elimination" else "time")
	if entry.get("metric") != metric:
		return false
	if not entry.has("revision"):
		return true
	return (entry.revision is String and RR_SaveStore.safe_id(entry.revision)
		and entry.get("course_name") is String and entry.course_name.length() <= 100
		and entry.get("vehicle") is String and RR_SaveStore.safe_id(entry.vehicle)
		and entry.get("weather_mode") in ["fixed","clear","rain"]
		and RR_TrackLibrary.number(entry.get("starting_wetness"),0.0,1.0)
		and RR_TrackLibrary.number(entry.get("target_wetness"),0.0,1.0)
		and RR_TrackLibrary.integer(entry.get("laps"),1,99) and RR_TrackLibrary.integer(entry.get("grid"),1,16)
		and RR_TrackLibrary.integer(entry.get("seed"),-9007199254740991,9007199254740991))

func personal_records() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var directory := record_path("record").get_base_dir()
	if not DirAccess.dir_exists_absolute(directory):
		return entries
	var seen := {}
	for filename: String in DirAccess.get_files_at(directory):
		if not (filename.ends_with(".json") or filename.ends_with(".json.bak")):
			continue
		var key := filename.trim_suffix(".bak").trim_suffix(".json")
		if seen.has(key):
			continue
		seen[key] = true
		var entry := best(key)
		if not entry.is_empty():
			entries.append(entry)
	return entries
