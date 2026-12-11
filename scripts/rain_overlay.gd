extends Control
class_name RR_RainOverlay

var intensity := 0.0
var phase := 0.0
var quality := 2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt: float) -> void:
	if intensity <= 0.025 or quality == 0:
		if phase != 0.0:
			phase = 0.0
			queue_redraw()
		return
	phase += dt
	queue_redraw()

func _draw() -> void:
	if intensity <= 0.025 or quality == 0 or size.x <= 0.0 or size.y <= 0.0:
		return
	var count := ceili((80 if quality == 2 else 36)*intensity*clampf(size.x/560.0,0.55,1.25))
	for index in range(count):
		var rate := float(index % 8)*17.0+500.0
		var x := fposmod(index*93.73+phase*rate*0.22,size.x)
		var y := fposmod(index*51.43+phase*rate,size.y)
		var color := Color(0.69,0.82,0.93,0.09+intensity*0.13)
		draw_line(Vector2(x,y),Vector2(x+3.0,y+13.0),color,1.0,true)
