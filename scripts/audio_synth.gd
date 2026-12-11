extends RefCounted
class_name RR_AudioSynth

const RATE := 22050
const TRACKS := {
	"Late Apex":{"bpm":132,"root":45,"notes":[0,12,7,12,3,15,7,10,5,12,8,15,7,14,10,12]},
	"Dust Circuit":{"bpm":118,"root":43,"notes":[0,7,12,10,0,7,3,7,5,12,17,15,3,10,15,10]},
	"After Hours":{"bpm":96,"root":48,"notes":[0,7,12,16,5,9,12,17,3,10,15,19,7,14,17,22]},
	"Grid Lights":{"bpm":108,"root":45,"notes":[0,7,12,15,8,12,15,19,5,12,17,20,7,14,17,22]},
}
static var cache: Dictionary = {}

static func stream(key: String) -> AudioStreamWAV:
	if cache.has(key):
		return cache[key]
	var looped := key in ["engine", "electric", "bike", "skid", "gravel"]
	var length := 0.20 if looped else 0.24
	if key == "finish":length = 0.62
	if TRACKS.has(key):length = 16.0*60.0/float(TRACKS[key].bpm)
	var count := roundi(length*RATE)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var previous_noise := 0.0
	for i in range(count):
		var time := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		var value := 0.0
		match key:
			"engine":
				var p := TAU*time*50.0
				value = sin(p)*0.31 + sin(p*2.0)*0.19 + sin(p*3.0)*0.12 + sin(p*6.0)*0.04
			"bike":
				var p := TAU*time*80.0
				value = sin(p)*0.22 + sin(p*2.0)*0.26 + sin(p*4.0)*0.09 + sin(p*7.0)*0.06
			"electric":
				var p := TAU*time*180.0
				value = sin(p)*0.32 + sin(p*2.0)*0.12 + sin(p*4.0)*0.035
			"skid":
				value = (noise-previous_noise)*0.17 + sin(TAU*time*860.0)*0.12*sin(TAU*time*45.0)
			"gravel":
				value = (noise+previous_noise)*0.15 + sin(TAU*time*75.0)*0.06
			"impact":
				value = (noise*0.45+sin(TAU*time*76.0)*0.40)*exp(-time*18.0)
			"boost":
				value = (noise*0.17+sin(TAU*(140.0*time+660.0*time*time))*0.35)*exp(-time*9.0)
			"shift":
				value = (noise*0.35+sin(TAU*time*280.0)*0.20)*exp(-time*40.0)
			"hazard":
				value = (noise*0.20+sin(TAU*(540.0*time-720.0*time*time))*0.29)*exp(-time*12.0)
			"offroad":
				value = (noise+previous_noise)*0.25*exp(-time*15.0)
			"engine_start":
				var phase := TAU*(45.0*time+120.0*time*time)
				value = (sin(phase)*0.31+sin(phase*2.0)*0.12+noise*0.05)*exp(-time*5.0)
			"select":
				value = (sin(TAU*time*780.0)*0.27+sin(TAU*time*1170.0)*0.10)*exp(-time*32.0)
			"countdown", "go", "lap", "pit", "finish":
				var frequency: float = {"countdown":420.0,"go":840.0,"lap":660.0,"pit":550.0,"finish":440.0}[key]
				if key == "finish":frequency *= pow(2.0,float([0,4,7,12][mini(3,int(time*8.0))])/12.0)
				value = (sin(TAU*time*frequency)*0.46+sin(TAU*time*frequency*2.0)*0.10)*exp(-time*5.0)
			_:
				if TRACKS.has(key):value = music_sample(TRACKS[key],time,noise)
		previous_noise = noise
		if not looped:
			value *= minf(clampf(time*160.0,0,1),clampf((length-time)*160.0,0,1))
		bytes.encode_s16(i*2,roundi(clampf(value,-0.98,0.98)*32767.0))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	audio.data = bytes
	if looped:
		audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
		audio.loop_end = count
	cache[key] = audio
	return audio

static func music_sample(plan: Dictionary, time: float, noise: float) -> float:
	var beat := time*float(plan.bpm)/60.0
	var fraction := fposmod(beat,0.5)*2.0
	var note := int(plan.root)+int(plan.notes[posmod(int(beat*2.0),plan.notes.size())])
	var pitch := 440.0*pow(2.0,(note-69)/12.0)
	var note_time := fraction*30.0/float(plan.bpm)
	var phase := TAU*pitch*note_time
	var lead := (sin(phase)*0.25+sin(phase*2.0)*0.06)*minf(fraction*20.0,1.0)*exp(-fraction*2.5)
	var kick_fraction := fposmod(beat,1.0)
	var kick_time := kick_fraction*60.0/float(plan.bpm)
	var kick := sin(TAU*(48.0*kick_time+0.8*(1-exp(-kick_time*40.0))))*exp(-kick_fraction*12.0)*0.31
	var hat := noise*exp(-fraction*22.0)*0.14
	return lead+kick+hat
