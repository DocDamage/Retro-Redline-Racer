extends Control
class_name RR_RaceHUD

const P1 := Color("7bf2ce")
const P2 := Color("ffb764")
const TEXT := Color("eaf2f5")
const MUTED := Color("a7bcc7")
const PANEL := Color(0.033,0.065,0.09,0.90)

var route := PackedVector2Array()
var route_bounds := Rect2()
var dots: Array[Dictionary] = []
var data: Dictionary = {}
var viewport: SubViewport
var accent := P1
## Road width and start line in track units, for the minimap.
var route_width := 96.0
var start_mark: Array[Vector2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func bind_track(track: RR_Track, player: int) -> void:
	accent = P1 if player == 0 else P2
	route = track.points.duplicate()
	if not route.is_empty():
		route_bounds = Rect2(route[0],Vector2.ZERO)
		for point in route:route_bounds = route_bounds.expand(point)
		route_bounds = route_bounds.grow(24.0)
	route_width = float(track.spec.get("width",96))
	start_mark.clear()
	var gates: Array = track.spec.get("gates",[])
	if not gates.is_empty():
		var g: Dictionary = gates[0]
		var across := Vector2.from_angle(float(g.heading)).orthogonal()*float(g.get("width",route_width))*0.6
		start_mark.append(RR_Catalog.vec(g.p)-across)
		start_mark.append(RR_Catalog.vec(g.p)+across)

func present(snapshot: Dictionary, racers: Array[Dictionary]) -> void:
	data = snapshot
	dots = racers
	queue_redraw()

static func overlay_scale(view_size: Vector2, visibility: Dictionary) -> float:
	if not visibility.get("hud_large_text",false):
		return 1.0
	var minimum_width := 312.0 if visibility.get("hud_minimap",true) else 280.0
	return clampf(minf(view_size.x/minimum_width,view_size.y/290.0),1.0,1.25)

## Arcade race HUD drawn in the built-in pixel font: a big position readout, lap and time
## with a sector delta, an analog tachometer with a redline around the gear and digital
## speed, segmented boost/tire/health bars, and a minimap of the real road with a coloured
## dot per racer. Large text and high contrast settings still apply.
const PX := 2.0
const SHADOW := Color(0,0,0,0.55)
const RED := Color("ff4a3d")
const GOOD := Color("62f08a")
const BAD := Color("ff6b5e")
const RACER_COLORS := [Color("f7d154"),Color("f27aa0"),Color("8f8cff"),Color("62d6ff"),Color("b4f06e"),Color("ff9f5a"),Color("d9a3ff"),Color("7de0c4")]

func _draw() -> void:
	if data.is_empty() or size.x < 180.0 or size.y < 120.0:
		return
	if data.get("assist",false) and viewport != null:
		draw_guidance()
	var visibility: Dictionary = data.get("visibility",RR_PlayerSettings.DEFAULTS)
	var zoom := overlay_scale(size,visibility)
	var screen := size/zoom
	var compact := screen.x < 490.0
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*zoom)
	var position_on := bool(visibility.hud_position)
	var timing_on := bool(visibility.hud_timing)
	if position_on or timing_on:
		draw_standing(screen,compact,position_on,timing_on)
	draw_instruments(ThemeDB.fallback_font,screen,compact,visibility)
	if visibility.hud_minimap and screen.x > 308.0 and screen.y > 260.0:
		minimap(Rect2(Vector2(screen.x-(112 if compact else 154),12),Vector2(100 if compact else 142,90 if compact else 108)))
	draw_notice(screen,compact)
	var intro := str(data.get("intro",""))
	if not intro.is_empty():
		var scale := 1.0 if compact else 2.0
		var text := fit(intro,screen.x-60.0,scale)
		var width := RR_PixelFont.width(text,scale)
		var top := screen.y*0.62
		box(Rect2(Vector2((screen.x-width)*0.5-12,top-8),Vector2(width+24,7.0*scale+16)))
		RR_PixelFont.draw(self,Vector2((screen.x-width)*0.5,top),text,scale,Color("ffd54a"),SHADOW)
	draw_set_transform(Vector2.ZERO)

func ink(color: Color) -> Color:
	return TEXT if color == MUTED and data.get("visibility",{}).get("hud_high_contrast",false) else color

func draw_standing(screen: Vector2, compact: bool, position_on: bool, timing_on: bool) -> void:
	var split := str(data.get("split",""))
	var delta: Variant = data.get("delta",null)
	var width := 168.0 if compact else 196.0
	var height := 14.0+(46.0 if position_on else 0.0)+(32.0 if timing_on else 0.0)+(14.0 if timing_on and not split.is_empty() else 0.0)
	box(Rect2(12,12,width,height))
	var x := 22.0
	var y := 20.0
	if position_on:
		RR_PixelFont.draw(self,Vector2(x,y),fit(str(data.name),width-20.0,1.0),1.0,accent)
		y += 12.0
		if int(data.count) > 1:
			var place := int(data.place)
			var big := str(place)+ordinal(place)
			RR_PixelFont.draw(self,Vector2(x,y),big,4.0,place_color(place),SHADOW)
			RR_PixelFont.draw(self,Vector2(x+RR_PixelFont.width(big,4.0)+6.0,y+14.0),"/ "+str(data.count),2.0,ink(MUTED))
		else:
			RR_PixelFont.draw(self,Vector2(x,y+6),fit(str(data.mode).replace("_"," "),width-20.0,2.0),2.0,TEXT,SHADOW)
		y += 34.0
	if timing_on:
		RR_PixelFont.draw(self,Vector2(x,y),fit(str(data.stage),width-20.0,1.0),1.0,ink(MUTED))
		RR_PixelFont.draw(self,Vector2(x,y+11),str(data.clock).replace(" s",""),2.0,TEXT,SHADOW)
		y += 30.0
		if not split.is_empty():
			RR_PixelFont.draw(self,Vector2(x,y),fit(split,width-70.0,1.0),1.0,TEXT)
			if delta != null:
				var d := float(delta)
				RR_PixelFont.draw_right(self,Vector2(12.0+width-10.0,y),("+" if d >= 0.0 else "-")+"%.2f" % absf(d),1.0,BAD if d > 0.0 else GOOD)

static func ordinal(n: int) -> String:
	if n % 100 in [11,12,13]:return "TH"
	return {1:"ST",2:"ND",3:"RD"}.get(n % 10,"TH")

static func place_color(n: int) -> Color:
	return [Color("ffd54a"),Color("dfe6ee"),Color("e39a5b")][n-1] if n <= 3 else TEXT

## Shortens text to fit a width at a pixel scale.
static func fit(text: String, width: float, scale: float) -> String:
	var limit := maxi(1,floori((width+scale)/(scale*6.0)))
	return text if text.length() <= limit else text.substr(0,maxi(1,limit-1))+"."

func draw_notice(screen: Vector2, compact: bool) -> void:
	var notice := str(data.notice)
	if notice.is_empty():return
	var scale := 3.0 if compact else 4.0
	# Countdown digits and GO get the big start-light treatment.
	var countdown := notice in ["1","2","3"]
	if countdown or notice == "GO":scale = 6.0 if compact else 8.0
	while scale > 1.0 and RR_PixelFont.width(notice,scale) > screen.x-60.0:
		scale -= 1.0
	var width := RR_PixelFont.width(notice,scale)
	var top := screen.y*0.33
	var color := Color("ffc978")
	if countdown:color = RED
	elif notice == "GO":color = GOOD
	elif notice in ["Wrong way","Eliminated","Did not finish","Busted","Time up"] or notice.begins_with("Busted"):color = BAD
	elif notice == "Escaped" or notice.begins_with("+"):color = GOOD
	elif notice == "Finished":color = Color("ffd54a")
	if countdown:
		# A row of start lights above the number: one lights per second gone.
		var lit := 3-int(notice)+1
		for index in range(3):
			var at := Vector2(screen.x*0.5+(index-1)*28.0,top-26.0)
			draw_circle(at,10.0,Color(0.05,0.05,0.06,0.9))
			draw_circle(at,7.0,RED if index < lit else Color(0.25,0.08,0.08))
	elif notice == "GO":
		for index in range(3):
			var at := Vector2(screen.x*0.5+(index-1)*28.0,top-26.0)
			draw_circle(at,10.0,Color(0.05,0.05,0.06,0.9))
			draw_circle(at,7.0,GOOD)
	box(Rect2(Vector2((screen.x-width)*0.5-16,top-10),Vector2(width+32,7.0*scale+20)))
	RR_PixelFont.draw(self,Vector2((screen.x-width)*0.5,top),notice,scale,color,SHADOW)

func draw_instruments(_font: Font, screen: Vector2, compact: bool, visibility: Dictionary) -> void:
	var speed_on := bool(visibility.hud_instruments)
	var meters_on := bool(visibility.hud_meters)
	var rpm_on := bool(visibility.hud_rpm) or speed_on
	if not (speed_on or meters_on):return
	var dial := 0.0 if not speed_on else (46.0 if compact else 56.0)
	var width := (156.0 if compact else 186.0)
	var height := 16.0+(dial+46.0 if speed_on else 0.0)+(42.0 if meters_on else 0.0)
	var panel := Rect2(screen.x-width-12.0,screen.y-height-12.0,width,height)
	box(panel)
	var y := panel.position.y+8.0
	if speed_on:
		var centre := Vector2(panel.position.x+width*0.5,y+dial+4.0)
		draw_tach(centre,dial,float(data.get("rpm",0.0)),rpm_on)
		var gear := str(data.gear)
		RR_PixelFont.draw_centred(self,centre-Vector2(0,30 if not compact else 24),gear,3.0,accent,SHADOW)
		var speed_text := "%03d" % roundi(data.speed)
		RR_PixelFont.draw_centred(self,centre+Vector2(0,4),speed_text,3.0 if not compact else 2.0,TEXT,SHADOW)
		RR_PixelFont.draw_centred(self,centre+Vector2(0,28 if not compact else 22),"KM/H",1.0,ink(MUTED))
		y += dial+46.0
	if meters_on:
		var x := panel.position.x+10.0
		segments(Vector2(x,y),width-20.0,float(data.boost),"BOOST",accent)
		segments(Vector2(x,y+13),width-20.0,float(data.tires),"TIRES",Color("93b9ee"))
		segments(Vector2(x,y+26),width-20.0,float(data.get("condition",1.0)),"HEALTH",Color("f9aa84"))

## An analog tachometer: a 240-degree arc to 8000 RPM with a red band from the shift point.
func draw_tach(centre: Vector2, radius: float, rpm: float, ticks: bool) -> void:
	var start := deg_to_rad(150.0)
	var sweep := deg_to_rad(240.0)
	var redline := 6800.0/8000.0
	draw_arc(centre,radius,start,start+sweep*redline,36,Color(1,1,1,0.18),4.0,true)
	draw_arc(centre,radius,start+sweep*redline,start+sweep,10,Color(RED,0.85),4.0,true)
	var fraction := clampf(rpm/8000.0,0.0,1.0)
	draw_arc(centre,radius-5.0,start,start+sweep*fraction,36,Color(accent,0.55) if fraction < redline else Color(RED,0.8),3.0,true)
	if ticks:
		for k in range(9):
			var a := start+sweep*float(k)/8.0
			var inner := radius-(7.0 if k % 2 == 0 else 4.0)
			draw_line(centre+Vector2.from_angle(a)*inner,centre+Vector2.from_angle(a)*(radius+1.0),Color(1,1,1,0.5) if k < 7 else RED,1.0)
	var needle := start+sweep*fraction
	draw_line(centre,centre+Vector2.from_angle(needle)*(radius-2.0),Color("fff3d6"),2.0,true)
	draw_circle(centre,3.0,Color("fff3d6"))

func segments(position: Vector2, width: float, value: float, caption: String, color: Color) -> void:
	RR_PixelFont.draw(self,position,caption,1.0,ink(MUTED))
	var start := position.x+40.0
	var count := 12
	var cell := (width-40.0)/count
	var filled := roundi(clampf(value,0.0,1.0)*count)
	for index in range(count):
		var tint := color if index < filled else Color("2a3a42")
		if index < filled and value < 0.25:tint = BAD
		draw_rect(Rect2(start+index*cell,position.y,cell-1.0,7.0),tint)

func box(rect: Rect2) -> void:
	if data.get("visibility",{}).get("hud_high_contrast",false):
		draw_rect(rect,Color("070b10"))
		draw_rect(rect,Color("c1d5df"),false,1.0)
		return
	draw_rect(rect,PANEL)
	# A bevelled arcade frame: light top-left edge, dark bottom-right edge, accent corner ticks.
	draw_line(rect.position,Vector2(rect.end.x,rect.position.y),Color(0.6,0.8,0.86,0.45),1.0)
	draw_line(rect.position,Vector2(rect.position.x,rect.end.y),Color(0.6,0.8,0.86,0.3),1.0)
	draw_line(Vector2(rect.position.x,rect.end.y),rect.end,Color(0,0,0,0.6),1.0)
	draw_line(Vector2(rect.end.x,rect.position.y),rect.end,Color(0,0,0,0.6),1.0)
	for corner in [rect.position,Vector2(rect.end.x-6,rect.position.y)]:
		draw_rect(Rect2(corner,Vector2(6,2)),Color(accent,0.8))

func line(font: Font, position: Vector2, value: String, text_size: int, color: Color, width: int = -1) -> void:
	draw_string(font,position,value,HORIZONTAL_ALIGNMENT_LEFT,width,text_size,ink(color))

func minimap(rect: Rect2) -> void:
	box(rect)
	if route.size() < 2:
		return
	var inner := rect.grow(-10.0)
	var zoom := minf(inner.size.x/route_bounds.size.x,inner.size.y/route_bounds.size.y)
	var origin := inner.get_center()-route_bounds.get_center()*zoom
	var path := PackedVector2Array()
	for point in route:path.append(origin+point*zoom)
	# The road at its scaled width, with a dark rim, so the shape reads like the course.
	var road := clampf(route_width*zoom,3.0,7.0)
	draw_polyline(path,Color(0,0,0,0.6),road+2.0,true)
	draw_polyline(path,Color("54707e"),road,true)
	if start_mark.size() == 2:
		draw_line(origin+start_mark[0]*zoom,origin+start_mark[1]*zoom,Color.WHITE,2.0)
	for dot in dots:
		var position: Vector2 = origin+Vector2(dot.position)*zoom
		position = position.clamp(inner.position,inner.end)
		var color: Color = dot.get("color",MUTED)
		if dot.slot == 0:color = P1
		elif dot.slot == 1:color = P2
		if dot.local:
			var heading := float(dot.get("heading",0.0))
			var tip := position+Vector2.from_angle(heading)*6.0
			var left := position+Vector2.from_angle(heading+2.5)*4.0
			var right := position+Vector2.from_angle(heading-2.5)*4.0
			draw_colored_polygon(PackedVector2Array([tip,left,right]),color)
			draw_arc(position,6.5,0,TAU,14,TEXT,1.0,true)
		else:
			draw_circle(position,2.6,Color(0,0,0,0.7))
			draw_circle(position,2.0,color)

func draw_guidance() -> void:
	var transform := viewport.get_canvas_transform()
	var path := PackedVector2Array()
	for point: Vector2 in data.get("guidance",[]):
		path.append(transform*point)
	if path.size() > 1:
		var color := Color(1.0,0.35,0.22,0.8) if data.brake else Color(0.40,1.0,0.69,0.68)
		for index in range(1,path.size(),2):draw_line(path[index-1],path[index],color,2.0,true)
