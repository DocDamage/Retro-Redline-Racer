extends Node2D
class_name RR_RaceLighting

static var head_texture: ImageTexture
static var tail_texture: ImageTexture
static var under_texture: ImageTexture
const UNDERGLOW_NAMES := ["Underglow off","Cyan underglow","Magenta underglow","Lime underglow","Amber underglow"]
const UNDERGLOW_COLORS := [Color(0,0,0,0),Color("39e6ff"),Color("ff4fd8"),Color("8dff4a"),Color("ffb238")]
var headlamps: Array[PointLight2D] = []
var taillamps: Array[PointLight2D] = []
var underlamps: Array[PointLight2D] = []
## Player-chosen neon index into UNDERGLOW_COLORS; zero disables. Lights only the ground and road layers.
var underglow := 0
## Rival cars at night: additive beam and tail-light sprites, which cost far less than
## PointLight2D, so every car on the grid can show its lights.
var traffic: Dictionary = {}
var traffic_root := Node2D.new()
## Trackside lighting: pools of warm light under the light towers and along circuit straights.
var lamp_root := Node2D.new()
var lamps_built := false
static var additive: CanvasItemMaterial
## CanvasModulate darkens additive sprites too; this lifts them back to full strength at night.
const NIGHT_LIFT := 2.2

func ensure_nodes() -> void:
	if lamp_root.get_parent() != null:return
	if additive == null:
		additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lamp_root.z_index = -1
	lamp_root.z_as_relative = false
	add_child(lamp_root)
	add_child(traffic_root)

## Lights for cars that do not get a full PointLight2D pair.
func set_traffic(vehicles: Array[RR_Vehicle], lit: Array[RR_Vehicle], quality: int) -> void:
	ensure_nodes()
	if quality == 0:
		traffic_root.hide()
		return
	traffic_root.show()
	if head_texture == null:
		head_texture = beam_texture()
		tail_texture = glow_texture()
	for vehicle in vehicles:
		if vehicle in lit.slice(0,4):
			if traffic.has(vehicle.id):traffic[vehicle.id].head.hide();traffic[vehicle.id].tail.hide()
			continue
		if not traffic.has(vehicle.id):
			var head := Sprite2D.new()
			head.texture = head_texture
			head.material = additive
			head.modulate = Color(1.0,0.94,0.78,0.42)*Color(NIGHT_LIFT,NIGHT_LIFT,NIGHT_LIFT,1.0)
			var tail := Sprite2D.new()
			tail.texture = tail_texture
			tail.material = additive
			tail.scale = Vector2.ONE*0.7
			traffic_root.add_child(head)
			traffic_root.add_child(tail)
			traffic[vehicle.id] = {"head":head,"tail":tail}
		var pair: Dictionary = traffic[vehicle.id]
		var on := vehicle.visible
		pair.head.visible = on
		pair.tail.visible = on
		if not on:continue
		var heading := vehicle.model.heading
		pair.head.position = to_local(vehicle.world_anchor("headlights"))
		pair.head.rotation = heading
		pair.head.modulate.a = 0.42
		var brake := float(vehicle.model.telemetry.get("brake",0.0))
		pair.tail.position = to_local(vehicle.world_anchor("exhaust"))
		var red := lerpf(0.45,1.0,brake)*NIGHT_LIFT
		pair.tail.modulate = Color(red,0.12*NIGHT_LIFT,0.1*NIGHT_LIFT,0.8)

## Builds the trackside lamp pools once per course, shown only at night.
func set_track_lamps(track: RR_Track, on: bool) -> void:
	ensure_nodes()
	lamp_root.visible = on
	if not on or lamps_built or track == null:return
	lamps_built = true
	if tail_texture == null:tail_texture = glow_texture()
	var spots: Array[Vector2] = []
	if track.scenery != null:
		for prop: Dictionary in track.scenery.placed:
			if prop.name == "light_tower":spots.append(Vector2(prop.p))
	if bool(track.spec.get("closed",false)) and str(track.spec.get("surface","")) == "asphalt":
		var half := float(track.spec.get("width",96))*0.5
		var side := 1.0
		var walked := 120.0
		while walked < track.route_length:
			var at: Dictionary = track.sample(walked)
			var right := Vector2.from_angle(float(at.heading)).orthogonal()
			spots.append(Vector2(at.p)+right*side*(half+10.0))
			side = -side
			walked += 230.0
	for spot in spots:
		var pool := Sprite2D.new()
		pool.texture = tail_texture
		pool.material = additive
		pool.position = to_local(track.to_global(spot))
		pool.scale = Vector2.ONE*4.6
		pool.modulate = Color(1.0,0.82,0.55,0.34)*Color(NIGHT_LIFT,NIGHT_LIFT,NIGHT_LIFT,1.0)
		lamp_root.add_child(pool)
		var bulb := Sprite2D.new()
		bulb.texture = tail_texture
		bulb.material = additive
		bulb.position = pool.position
		bulb.scale = Vector2.ONE*0.45
		bulb.modulate = Color(1.0,0.95,0.8,1.0)*Color(NIGHT_LIFT,NIGHT_LIFT,NIGHT_LIFT,1.0)
		lamp_root.add_child(bulb)

func set_targets(vehicles: Array[RR_Vehicle], quality: int, visual_only: bool = false) -> void:
	if quality == 0:
		hide()
		return
	show()
	if head_texture == null:
		head_texture = beam_texture()
		tail_texture = glow_texture()
		under_texture = underglow_texture()
	while headlamps.size() < mini(4,vehicles.size()):
		headlamps.append(add_lamp(head_texture,Color("fff0c7")))
		taillamps.append(add_lamp(tail_texture,Color("ff463d")))
		var under := add_lamp(under_texture,Color.WHITE)
		under.range_z_min = -3
		under.range_z_max = -2
		underlamps.append(under)
	var glow_index := clampi(underglow,0,UNDERGLOW_COLORS.size()-1)
	for index in range(headlamps.size()):
		var visible_car := index < vehicles.size() and vehicles[index].visible and (visual_only or vehicles[index].enabled)
		headlamps[index].visible = visible_car
		headlamps[index].shadow_enabled = quality == 2 and visible_car
		taillamps[index].visible = visible_car
		var vehicle_glow := glow_index
		if visible_car and int(vehicles[index].cosmetics.get("underglow",0)) > 0:
			vehicle_glow = int(vehicles[index].cosmetics.underglow)
		underlamps[index].visible = visible_car and vehicle_glow > 0
		if not visible_car:continue
		var vehicle := vehicles[index]
		headlamps[index].color = RR_Customs.headlight_color(vehicle.cosmetics)
		var heading := vehicle.model.heading
		headlamps[index].position = to_local(vehicle.world_anchor("headlights"))
		headlamps[index].rotation = heading
		# A battered car loses a headlight: the beam flickers and dims.
		var health := vehicle.model.health
		headlamps[index].energy = 0.92 if health > 0.6 else (0.5+0.3*float(int(Time.get_ticks_msec()/90) % 3 != 0))
		taillamps[index].position = to_local(vehicle.world_anchor("exhaust"))
		taillamps[index].energy = lerpf(0.37,1.0,float(vehicle.model.telemetry.get("brake",0.0)))
		if vehicle_glow > 0:
			var size := RR_Catalog.vec(vehicle.definition.get("size_px",[32,16]))
			underlamps[index].color = UNDERGLOW_COLORS[vehicle_glow]
			underlamps[index].position = to_local(vehicle.global_position)
			underlamps[index].rotation = heading
			underlamps[index].texture_scale = clampf(maxf(size.x,size.y)/24.0,0.6,2.8)
			underlamps[index].energy = 1.5 if quality == 2 else 1.2

func add_lamp(source: Texture2D, tint: Color) -> PointLight2D:
	var lamp := PointLight2D.new()
	lamp.texture = source
	lamp.color = tint
	lamp.shadow_enabled = false
	lamp.shadow_color = Color(0.0,0.0,0.0,0.85)
	lamp.range_z_min = -5
	lamp.range_z_max = 1
	add_child(lamp)
	return lamp

static func beam_texture() -> ImageTexture:
	var image := Image.create_empty(192,88,false,Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var forward := float(x) - 96.0
			var sideways := absf(float(y)-43.5)
			var half_width := 5.0+maxf(forward,0.0)*0.37
			var cone := 1.0-smoothstep(half_width*0.48,half_width,sideways)
			var length_fade := smoothstep(-5.0,8.0,forward)*(1.0-smoothstep(38.0,95.0,forward))
			image.set_pixel(x,y,Color(1.0,1.0,1.0,cone*length_fade*0.67))
	return ImageTexture.create_from_image(image)

static func glow_texture() -> ImageTexture:
	var image := Image.create_empty(36,36,false,Image.FORMAT_RGBA8)
	for y in range(36):
		for x in range(36):
			var distance := Vector2(x-17.5,y-17.5).length()
			image.set_pixel(x,y,Color(1.0,1.0,1.0,0.65*(1.0-smoothstep(4.0,17.0,distance))))
	return ImageTexture.create_from_image(image)

## Soft elongated pool, longer along the car's forward axis, with a dark center hidden by the body.
static func underglow_texture() -> ImageTexture:
	var image := Image.create_empty(48,32,false,Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(48):
			var distance := Vector2((x-23.5)/23.5,(y-15.5)/15.5).length()
			image.set_pixel(x,y,Color(1.0,1.0,1.0,0.9*(1.0-smoothstep(0.3,1.0,distance))))
	return ImageTexture.create_from_image(image)
