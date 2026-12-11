extends RefCounted
class_name RR_Replay
## Samples are visual data only; playback never advances physics, gates or rewards.
const MAX_SAMPLES := 18000
const STATUSES := ["ACTIVE","FINISHED","DNF","ELIMINATED"]
## New surfaces are appended so older replays keep their surface indices.
const SURFACES := ["asphalt","dirt","sand","grass","offtrack","snow","ice","mud"]
const POSE_BYTES := 35
const FRAME_HEADER_BYTES := 12
const METRICS := ["speed","boost","tires","rpm","condition"]
const METRIC_DEFAULTS := [0.0,1.0,1.0,0.0,1.0]

var samples: Array
var cursor := 0
var time := 0.0
var rate := 1.0
var playing := false

func _init(data: Array = []) -> void:
	samples=data

func duration() -> float:
	return float(samples.back().t) if not samples.is_empty() else 0.0

func seek(t: float) -> void:
	time=clampf(t,0,duration())
	var lo := 0
	var hi := maxi(0,samples.size()-1)
	while lo<hi:
		var mid := (lo+hi+1)/2
		if float(samples[mid].t)<=time:
			lo=mid
		else:
			hi=mid-1
	cursor=lo

func advance(dt: float) -> void:
	if playing:
		seek(time+dt*rate)
		if time>=duration():
			playing=false

func wetness() -> float:
	if samples.is_empty():
		return 0.0
	var before: Dictionary = samples[cursor]
	var after: Dictionary = samples[mini(cursor+1,samples.size()-1)]
	var blend := clampf((time-float(before.t))/maxf(0.000001,float(after.t)-float(before.t)),0.0,1.0)
	return lerpf(float(before.get("wet",0.0)),float(after.get("wet",before.get("wet",0.0))),blend)

static func valid_samples(value: Variant, ids: Array) -> bool:
	if not value is Array or value.size() < 2 or value.size() > MAX_SAMPLES or ids.is_empty() or ids.size() > 16:
		return false
	var previous := -1.0
	for sample in value:
		if not sample is Dictionary or not RR_TrackLibrary.number(sample.get("t"),0.0,3601.0) or float(sample.t) < previous:
			return false
		previous = float(sample.t)
		if not RR_TrackLibrary.number(sample.get("wet",0.0),0.0,1.0) or not sample.get("poses") is Dictionary or sample.poses.size() != ids.size():
			return false
		for id in ids:
			var pose: Variant = sample.poses.get(id)
			if not pose is Dictionary or not pose.get("visible") is bool or not RR_TrackLibrary.number(pose.get("angle"),-TAU,TAU):
				return false
			var p: Variant = pose.get("p")
			if not p is Array or p.size() != 2 or not RR_TrackLibrary.number(p[0],-8192,8192) or not RR_TrackLibrary.number(p[1],-8192,8192):
				return false
			if not RR_TrackLibrary.number(pose.get("speed",0.0),0.0,1000.0) or not RR_TrackLibrary.integer(pose.get("gear",1),-1,6) or not RR_TrackLibrary.number(pose.get("boost",1.0),0.0,1.0) or not RR_TrackLibrary.number(pose.get("tires",1.0),0.0,1.0):
				return false
			if not RR_TrackLibrary.number(pose.get("rpm",0.0),0.0,20000.0) or not RR_TrackLibrary.number(pose.get("condition",1.0),0.0,1.0):return false
			var surface: Variant = pose.get("surface","asphalt")
			if not pose.get("boosting",false) is bool or not pose.get("skidding",false) is bool:
				return false
			if surface not in SURFACES or pose.get("status","ACTIVE") not in STATUSES:
				return false
	return previous > float(value.front().t)

# Each frame stores a double timestamp, float wetness, then fixed-size poses in result-row order.
static func pack_samples(frames: Array, ids: Array) -> String:
	var bytes := PackedByteArray()
	if bytes.resize(frames.size()*(FRAME_HEADER_BYTES+ids.size()*POSE_BYTES)) != OK:
		return ""
	var offset := 0
	for frame: Dictionary in frames:
		bytes.encode_double(offset,frame.t)
		bytes.encode_float(offset+8,frame.get("wet",0.0))
		offset += FRAME_HEADER_BYTES
		for id in ids:
			var pose: Dictionary = frame.poses[id]
			bytes.encode_float(offset,pose.p[0])
			bytes.encode_float(offset+4,pose.p[1])
			bytes.encode_float(offset+8,pose.angle)
			for index in range(METRICS.size()):
				bytes.encode_float(offset+12+4*index,pose.get(METRICS[index],METRIC_DEFAULTS[index]))
			bytes.encode_s8(offset+32,pose.get("gear",1))
			bytes[offset+33] = int(pose.visible) | (int(pose.get("boosting",false)) << 1) | (int(pose.get("skidding",false)) << 2)
			bytes[offset+34] = SURFACES.find(pose.get("surface","asphalt")) | (STATUSES.find(pose.get("status","ACTIVE")) << 3)
			offset += POSE_BYTES
	return Marshalls.raw_to_base64(bytes)

static func unpack_samples(encoded: Variant, count: Variant, ids: Array) -> Array:
	if not encoded is String or not RR_TrackLibrary.integer(count,2,MAX_SAMPLES) or ids.is_empty() or ids.size() > 16:
		return []
	var byte_count := int(count)*(FRAME_HEADER_BYTES+ids.size()*POSE_BYTES)
	if encoded.length() != 4*ceili(float(byte_count)/3.0):
		return []
	var bytes := Marshalls.base64_to_raw(encoded)
	if bytes.size() != byte_count:
		return []
	var frames := []
	var offset := 0
	for frame_index in range(int(count)):
		var frame := {"t":bytes.decode_double(offset),"wet":bytes.decode_float(offset+8),"poses":{}}
		offset += FRAME_HEADER_BYTES
		for id in ids:
			var flags := bytes[offset+33]
			var surface := bytes[offset+34] & 7
			var status := bytes[offset+34] >> 3
			if flags > 7 or surface >= SURFACES.size() or status >= STATUSES.size():
				return []
			var pose := {"p":[bytes.decode_float(offset),bytes.decode_float(offset+4)],"angle":bytes.decode_float(offset+8),
				"gear":bytes.decode_s8(offset+32),"visible":bool(flags & 1),"boosting":bool(flags & 2),"skidding":bool(flags & 4),
				"surface":SURFACES[surface],"status":STATUSES[status]}
			for index in range(METRICS.size()):
				pose[METRICS[index]] = bytes.decode_float(offset+12+4*index)
			frame.poses[id] = pose
			offset += POSE_BYTES
		frames.append(frame)
	return frames

func poses() -> Dictionary:
	if samples.is_empty():
		return {}
	var a: Dictionary=samples[cursor]
	var b: Dictionary=samples[mini(cursor+1,samples.size()-1)]
	var f := clampf((time-float(a.t))/maxf(.000001,float(b.t)-float(a.t)),0,1)
	var out := {}
	for id in a.poses:
		var p: Dictionary=a.poses[id]
		var q: Dictionary=b.poses.get(id,p)
		out[id]={"p":RR_Catalog.vec(p.p).lerp(RR_Catalog.vec(q.p),f),"angle":lerp_angle(float(p.angle),float(q.angle),f),"visible":p.visible,
			"boosting":p.get("boosting",false),"skidding":p.get("skidding",false),"surface":p.get("surface","asphalt"),
			"speed":lerpf(float(p.get("speed",0.0)),float(q.get("speed",0.0)),f),"gear":p.get("gear",1),
			"boost":lerpf(float(p.get("boost",1.0)),float(q.get("boost",1.0)),f),"tires":lerpf(float(p.get("tires",1.0)),float(q.get("tires",1.0)),f),
			"rpm":lerpf(float(p.get("rpm",0.0)),float(q.get("rpm",0.0)),f),"condition":lerpf(float(p.get("condition",1.0)),float(q.get("condition",1.0)),f)}
	return out

static func extract_ghost(data: Array, racer: String, start: float, finish: float) -> Array:
	var out := []
	if data.size() < 2 or finish <= start or start < float(data.front().t) or finish > float(data.back().t):
		return out
	var source := RR_Replay.new(data)
	for boundary in [start, finish]:
		source.seek(boundary)
		var pose: Dictionary = source.poses().get(racer, {})
		if pose.is_empty():
			return []
		out.append({"t":boundary-start,"poses":{racer:{"p":[pose.p.x,pose.p.y],"angle":pose.angle,"visible":pose.visible}}})
	var end: Dictionary = out.pop_back()
	for sample: Dictionary in data:
		if float(sample.t)>start and float(sample.t)<finish and sample.poses.has(racer):
			out.append({"t":float(sample.t)-start,"poses":{racer:sample.poses[racer].duplicate(true)}})
	out.append(end)
	return out
