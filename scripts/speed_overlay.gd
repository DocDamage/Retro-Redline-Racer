extends Control
class_name RR_SpeedOverlay
## Per-view speed feedback drawn above the world and below the HUD: streaks that rush in
## from the screen edges at high speed (denser and brighter on boost), a short red/cyan
## fringe flash when nitro kicks in, and a white flash for a hard hit. Reduced motion and
## Effects off disable it.

var speed := 0.0
var boosting := false
var quality := 2
var enabled_motion := true
var phase := 0.0
var flash := 0.0
var hit := 0.0
var was_boosting := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## speed_fraction is 0..1 of the car's useful top speed.
func feed(speed_fraction: float, boost: bool, dt: float) -> void:
	speed = clampf(speed_fraction,0.0,1.0)
	if boost and not was_boosting:flash = 1.0
	was_boosting = boost
	boosting = boost
	phase += dt*(1.0+speed*2.0)
	flash = maxf(0.0,flash-dt*3.5)
	hit = maxf(0.0,hit-dt*5.0)
	queue_redraw()

func impact(strength: float) -> void:
	hit = maxf(hit,clampf(strength,0.0,1.0))

func _draw() -> void:
	if quality == 0 or not enabled_motion or size.x <= 0.0:return
	var amount := smoothstep(0.55,1.0,speed)
	if boosting:amount = maxf(amount,0.6)
	if amount > 0.01:draw_streaks(amount)
	if flash > 0.0:
		var w := 10.0*flash
		draw_rect(Rect2(0,0,w,size.y),Color(1.0,0.2,0.35,0.22*flash))
		draw_rect(Rect2(size.x-w,0,w,size.y),Color(0.2,0.9,1.0,0.22*flash))
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.7,0.9,1.0,0.05*flash))
	if hit > 0.0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1.0,0.95,0.85,0.16*hit))

func draw_streaks(amount: float) -> void:
	var centre := size*0.5
	var count := int((22 if quality == 2 else 10)*amount)+(10 if boosting else 0)
	var reach := size.length()*0.5
	for index in range(count):
		var seed_angle := fposmod(float(index)*2.39996,TAU)
		var travel := fposmod(phase*1.4+float(index)*0.137,1.0)
		var direction := Vector2.from_angle(seed_angle)
		# Streaks live in the outer band of the screen only, leaving the car area clear.
		var inner := reach*lerpf(0.62,0.98,travel)
		var length := reach*(0.06+0.1*amount)
		var a := centre+direction*inner
		var b := centre+direction*(inner+length)
		var alpha := (0.08+0.16*amount)*sin(travel*PI)
		var tint := Color(0.85,0.95,1.0,alpha) if not boosting else Color(0.75,0.9,1.0,alpha*1.3)
		draw_line(a,b,tint,1.0 if quality < 2 else 1.5,true)
