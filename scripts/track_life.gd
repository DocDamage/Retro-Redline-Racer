extends Node2D
class_name RR_TrackLife
## Living trackside detail drawn over the dressed course:
## - crowds in grandstands and spectator groups wave as cars pass, with camera flashes at night;
## - marshals wave a yellow flag for a few seconds after a crash near their post;
## - a five-lamp start light panel counts down and turns green at GO;
## - confetti, and fireworks at night, burst over the line when a player finishes.
## Everything is presentation only: no physics and no effect on results.

const CROWD_PROPS := ["spectators","spectators_small","grandstand","grandstand_small"]
const CHEER_RANGE := 170.0
const FLAG_SECONDS := 4.0
const CONFETTI := [Color("ff4a3d"),Color("ffd54a"),Color("62d6ff"),Color("62f08a"),Color("f27aa0"),Color.WHITE]

var session: RR_RaceSession
var crowds: Array[Dictionary] = []
var marshals: Array[Dictionary] = []
var bits: Array[Dictionary] = []
var impact_seen: Dictionary = {}
var celebrated: Dictionary = {}
var start_panel := {}
var clock := 0.0
var quality := 2
var night := false
var rng := RandomNumberGenerator.new()

func setup(owner: RR_RaceSession) -> void:
	session = owner
	rng.seed = 7741
	z_index = 3
	z_as_relative = false
	var track := session.track
	if track.scenery != null:
		for prop: Dictionary in track.scenery.placed:
			var bounds: Rect2 = prop.bounds
			if prop.name in CROWD_PROPS:
				crowds.append({"rect":bounds.grow(-2.0),"centre":track.to_global(Vector2(prop.p)),"cheer":0.0,"stand":str(prop.name).begins_with("grandstand")})
			elif prop.name == "marshal_post":
				marshals.append({"p":track.to_global(Vector2(prop.p)),"flag":0.0})
	var gates: Array = track.spec.get("gates",[])
	if not gates.is_empty():
		var g: Dictionary = gates[0]
		var forward := Vector2.from_angle(float(g.heading))
		var across := forward.orthogonal()
		var centre := RR_Catalog.vec(g.p)
		var on_gantry := track.scenery != null and track.scenery.theme == "circuit"
		var half := float(track.spec.get("width",96))*0.5
		start_panel = {"p":track.to_global(centre if on_gantry else centre+across*(half+22.0)),"across":across}

func _process(dt: float) -> void:
	if session == null or not is_instance_valid(session) or session.paused:return
	clock += dt
	night = session.mood == "night"
	quality = session.effects.quality
	visible = quality > 0
	if not visible:return
	for crowd in crowds:
		crowd.cheer = maxf(0.0,float(crowd.cheer)-dt*0.8)
	for car in session.vehicles:
		if not car.visible:continue
		for crowd in crowds:
			if Vector2(crowd.centre).distance_squared_to(car.global_position) < CHEER_RANGE*CHEER_RANGE:
				crowd.cheer = minf(1.0,float(crowd.cheer)+dt*3.0)
		if car.impacts > int(impact_seen.get(car.id,0)):
			for marshal in marshals:
				if Vector2(marshal.p).distance_to(car.global_position) < 260.0:
					marshal.flag = FLAG_SECONDS
		impact_seen[car.id] = car.impacts
	for marshal in marshals:
		marshal.flag = maxf(0.0,float(marshal.flag)-dt)
	check_finishers()
	for index in range(bits.size()-1,-1,-1):
		var bit := bits[index]
		bit.life -= dt
		bit.v = Vector2(bit.v)*(1.0-(1.2 if bit.kind == "confetti" else 2.2)*dt)
		if bit.kind == "confetti":bit.v += Vector2(sin(clock*6.0+float(bit.seed))*30.0,18.0)*dt
		bit.p += Vector2(bit.v)*dt
		if bit.life <= 0.0:bits.remove_at(index)
	queue_redraw()

func check_finishers() -> void:
	for slot in range(session.player_count):
		var car := session.vehicles[slot]
		var row: Dictionary = session.progress[car.id]
		if row.status == "FINISHED" and not celebrated.has(car.id):
			celebrated[car.id] = true
			var place := session.finish_order.find(car.id)+1
			celebrate(car.global_position,place == 1)

## Confetti over a point, plus fireworks overhead at night. A win gets a bigger burst.
func celebrate(at: Vector2, win: bool) -> void:
	var count := (90 if win else 45) if quality == 2 else 30
	for index in range(count):
		bits.append({"kind":"confetti","p":at+Vector2(rng.randf_range(-60,60),rng.randf_range(-50,10)),"v":Vector2(rng.randf_range(-70,70),rng.randf_range(-120,-30)),
			"life":rng.randf_range(1.6,2.8),"duration":2.8,"color":CONFETTI[index % CONFETTI.size()],"seed":index})
	if night or win:
		for burst in range(4 if win else 2):
			var centre := at+Vector2(rng.randf_range(-120,120),rng.randf_range(-110,-40))
			var color: Color = CONFETTI[rng.randi_range(0,CONFETTI.size()-1)]
			for spark in range(28 if quality == 2 else 14):
				var direction := Vector2.from_angle(TAU*spark/28.0+rng.randf_range(-0.05,0.05))
				bits.append({"kind":"firework","p":centre,"v":direction*rng.randf_range(70,120),"life":rng.randf_range(0.8,1.3)+burst*0.15,"duration":1.4,"color":color,"seed":spark})

func _draw() -> void:
	if session == null or quality == 0:return
	for crowd in crowds:draw_crowd(crowd)
	for marshal in marshals:
		if float(marshal.flag) > 0.0:draw_flag(to_local(marshal.p))
	draw_start_lights()
	if session.mode == "pursuit":draw_sirens()
	for bit in bits:
		var fade := clampf(float(bit.life)/0.6,0.0,1.0)
		var color: Color = bit.color
		var at := to_local(bit.p)
		if bit.kind == "confetti":
			var flip := absf(sin(clock*9.0+float(bit.seed)))
			draw_rect(Rect2(at,Vector2(2.0,maxf(1.0,2.0*flip))),Color(color,fade))
		else:
			draw_line(at,at-Vector2(bit.v)*0.04,Color(color,fade),1.5)
			draw_rect(Rect2(at-Vector2.ONE,Vector2(2,2)),Color(1,1,1,fade*0.8))

## Raised arms and waved scarves flicker over a cheering crowd; flashes pop at night.
func draw_crowd(crowd: Dictionary) -> void:
	var cheer := float(crowd.cheer)
	if cheer <= 0.02:return
	var rect: Rect2 = crowd.rect
	rect.position = to_local(session.track.to_global(rect.position))
	var hands := int((14 if crowd.stand else 6)*cheer)
	var beat := int(clock*8.0)
	for index in range(hands):
		var h := hash([index,beat/2,rect.position])
		var x := rect.position.x+float(posmod(h,int(maxf(1.0,rect.size.x))))
		var y := rect.position.y+float(posmod(h/7,int(maxf(1.0,rect.size.y))))
		var color: Color = CONFETTI[posmod(h/13,CONFETTI.size())]
		draw_rect(Rect2(x,y-(1.0 if (beat+index) % 2 == 0 else 2.0),1,2),color)
	if night and crowd.stand:
		for index in range(int(3*cheer)):
			if rng.randf() < 0.25:
				var spot := rect.position+Vector2(rng.randf()*rect.size.x,rng.randf()*rect.size.y)
				draw_circle(spot,2.5,Color(1,1,1,0.85))
				draw_circle(spot,6.0,Color(1,1,1,0.18))

func draw_flag(at: Vector2) -> void:
	# A pole beside the post with a yellow flag that swings back and forth.
	var pole := at+Vector2(10,-4)
	draw_line(pole,pole+Vector2(0,-14),Color("2a2a2e"),1.0)
	var swing := sin(clock*12.0)*3.0
	var top := pole+Vector2(0,-14)
	draw_colored_polygon(PackedVector2Array([top,top+Vector2(7,swing*0.5),top+Vector2(7,5+swing),top+Vector2(0,5)]),Color("ffd23a"))

## Five red lamps light one by one over the countdown, then all turn green at GO.
func draw_start_lights() -> void:
	if start_panel.is_empty():return
	var running := session.state == "RUNNING"
	if not (session.state == "COUNTDOWN" or (running and session.timer < 2.0)):return
	var centre := to_local(start_panel.p)
	var across: Vector2 = start_panel.across
	var spacing := 6.0
	var body := PackedVector2Array()
	var half_len := spacing*2.5+3.0
	var thick := across.orthogonal()*5.0
	body.append_array([centre-across*half_len-thick,centre+across*half_len-thick,centre+across*half_len+thick,centre-across*half_len+thick])
	draw_colored_polygon(body,Color(0.04,0.04,0.05,0.95))
	var lit := 5 if running else clampi(int((3.0-session.countdown)/0.6)+1,0,5)
	for index in range(5):
		var spot := centre+across*(float(index)-2.0)*spacing
		var color := Color("62f08a") if running else (Color("ff3b30") if index < lit else Color(0.22,0.06,0.06))
		draw_circle(spot,2.4,color)
		if running or index < lit:draw_circle(spot,5.0,Color(color,0.25))

## Police cars flash red and blue from the roof bar, day and night.
func draw_sirens() -> void:
	var phase := int(clock*8.0) % 2
	for car in session.vehicles:
		if not car.visible or session.progress[car.id].player:continue
		var at := to_local(car.global_position)
		var across := Vector2.from_angle(car.model.heading).orthogonal()*3.0
		var red := Color(1.0,0.15,0.15,0.95)
		var blue := Color(0.2,0.45,1.0,0.95)
		var left := red if phase == 0 else blue
		var right := blue if phase == 0 else red
		draw_circle(at-across,1.6,left)
		draw_circle(at+across,1.6,right)
		draw_circle(at-across,6.0 if night else 4.0,Color(left,0.28 if night else 0.16))
		draw_circle(at+across,6.0 if night else 4.0,Color(right,0.28 if night else 0.16))
