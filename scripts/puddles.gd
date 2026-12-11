extends RefCounted
class_name RR_Puddles
## Rain puddle field shared by physics and shaders/terrain.gdshader.
##
## Both sides use the same 32-bit integer hash and two-octave value noise in track-local pixels, so a
## puddle the player sees is where the tires lose grip and throw spray. Puddles form in the highest
## values of the field: the threshold drops as the puddle level rises with sustained rain.

const MASK := 0xFFFFFFFF
## Share of the field above which water collects at a full puddle level.
const DEPTH := 0.32
## Puddle level follows rain: it fills in about 45 s of heavy rain and drains in about 2 minutes.
const FILL_RATE := 1.0 / 45.0
const DRAIN_RATE := 1.0 / 120.0

static func hash2(x: int, y: int, salt: int) -> int:
	var h := (x * 374761393 + y * 668265263 + salt * 2246822519) & MASK
	h = ((h ^ (h >> 13)) * 1274126177) & MASK
	return h ^ (h >> 16)

static func rand(x: int, y: int, salt: int) -> float:
	return float(hash2(x,y,salt) & 16777215) / 16777216.0

static func value_noise(p: Vector2, cell: float, salt: int) -> float:
	var g := p / cell
	var i := g.floor()
	var f := g - i
	f = f * f * (Vector2(3.0,3.0) - 2.0 * f)
	var x := int(i.x)
	var y := int(i.y)
	var a := rand(x,y,salt)
	var b := rand(x+1,y,salt)
	var c := rand(x,y+1,salt)
	var d := rand(x+1,y+1,salt)
	return lerpf(lerpf(a,b,f.x),lerpf(c,d,f.x),f.y)

static func field(p: Vector2) -> float:
	var q := p.floor()
	return value_noise(q,44.0,1) * 0.65 + value_noise(q,17.0,2) * 0.35

static func threshold(level: float) -> float:
	return 1.0 - DEPTH * clampf(level,0.0,1.0)

static func wet_at(p: Vector2, level: float) -> bool:
	return level > 0.0 and field(p) >= threshold(level)

## Puddle level a given track wetness settles at: none below light rain.
static func target_level(wetness: float) -> float:
	return clampf((wetness - 0.25) / 0.6, 0.0, 1.0)
