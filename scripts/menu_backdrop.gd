extends Control
class_name RR_MenuBackdrop

var catalog: RR_Catalog
var player_car := "Hachiroku_Drifter"
var selected_livery := "default"
var course_name := "Redline GP"
var title_screen := true
var route: Array = []
var route_closed := false
var player_cosmetics: Dictionary = {}
var preview := Node2D.new()
var preview_sprite := Sprite2D.new()
var preview_kit := RR_CarKit.new()
var preview_material := ShaderMaterial.new()
## Showroom: the hero car turns slowly on a lit turntable (garage, dealership, paint shop).
var turntable := false
var spin := 0.0

func _process(dt: float) -> void:
	if turntable and is_visible_in_tree():
		spin = wrapf(spin+dt*0.55,-PI,PI)
		queue_redraw()

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_material.shader = preload("res://shaders/vehicle_finish.gdshader")
	preview_sprite.material = preview_material
	preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.add_child(preview_sprite)
	preview.add_child(preview_kit)
	preview.hide()
	add_child(preview)

func _draw() -> void:
	if catalog == null or size.x < 100.0:
		return
	var midnight := Color("0b1924")
	var asphalt := Color("152835")
	var border := Color("274858")
	var accent := Color("83efd0")
	var width := size.x
	var height := size.y
	draw_rect(Rect2(Vector2.ZERO,size),midnight)
	var baseline := height*0.77
	draw_colored_polygon(PackedVector2Array([Vector2(0,baseline-40),Vector2(width,baseline-height*0.48),Vector2(width,baseline+24),Vector2(0,height)]),asphalt)
	draw_line(Vector2(0,baseline-40),Vector2(width,baseline-height*0.48),border,3.0,true)
	draw_line(Vector2(0,height-2),Vector2(width,baseline+24),Color("dd6246"),4.0,true)
	for i in range(13):
		var start := i*width/13.0
		var finish := start+width/24.0
		var start_y := lerpf(height*0.93,baseline-height*0.19,start/width)
		var finish_y := lerpf(height*0.93,baseline-height*0.19,finish/width)
		draw_line(Vector2(start,start_y),Vector2(finish,finish_y),Color("607681"),2.0,true)
	var scale_factor := clampf(width/900.0,0.6,1.2)
	draw_car("Italian_Supercar_87","default",Vector2(width*0.35,height*0.77),scale_factor*3.5,Color(0.49,0.58,0.63,0.82))
	draw_car("Group_B_Legend","default",Vector2(width*0.82,height*0.53),scale_factor*3.6,Color(0.64,0.73,0.75,0.9))
	var hero := Vector2(width*0.60,height*0.67)
	var heading := -PI/8.0
	if turntable:
		heading = spin
		draw_turntable(hero,scale_factor)
	if not show_preview(player_car,selected_livery,hero,scale_factor*5.2,heading):
		draw_car(player_car,selected_livery,hero,scale_factor*5.2,Color.WHITE,heading)
	var font := get_theme_default_font()
	var margin := clampf(width*0.08,20.0,88.0)
	var headline := clampi(roundi(width/13.0),26,75)
	if title_screen:
		draw_string(font,Vector2(margin,height*0.20),"RETRO",HORIZONTAL_ALIGNMENT_LEFT,-1,headline,Color("edf6f5"))
		draw_string(font,Vector2(margin,height*0.20+headline*0.95),"REDLINE",HORIZONTAL_ALIGNMENT_LEFT,-1,headline,accent)
	else:
		var name_text := player_car.replace("_"," ")
		var text_size := mini(36,roundi((width-margin*2.0)/maxf(1.0,float(name_text.length()))*1.5))
		draw_string(font,Vector2(margin,height*0.20),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,Color("d0dce1"))
		draw_string(font,Vector2(margin,height*0.20+30),course_name,HORIZONTAL_ALIGNMENT_LEFT,-1,17,accent)
		if route.size() > 1 and width > 650.0:
			draw_route_preview(Rect2(width-228,48,188,115))

func draw_route_preview(rect: Rect2) -> void:
	var bounds := Rect2(RR_Catalog.vec(route[0]),Vector2.ZERO)
	for point: Array in route:bounds = bounds.expand(RR_Catalog.vec(point))
	bounds = bounds.grow(20.0)
	var scale_factor := minf(rect.size.x/bounds.size.x,rect.size.y/bounds.size.y)
	var offset := rect.get_center()-bounds.get_center()*scale_factor
	var line := PackedVector2Array()
	for point: Array in route:line.append(offset+RR_Catalog.vec(point)*scale_factor)
	if route_closed:line.append(line[0])
	draw_polyline(line,Color("678a9e"),3.0,true)
	draw_circle(line[0],4.0,Color("83efd0"),true,-1.0,true)
	if not route_closed:draw_circle(line[-1],3.5,Color("ffb764"),true,-1.0,true)

## A lit disc under the hero car, with a soft spotlight and rim lights.
func draw_turntable(center: Vector2, scale_factor: float) -> void:
	var radius := 120.0*scale_factor
	draw_set_transform(center+Vector2(0,10*scale_factor),0.0,Vector2(1.0,0.42))
	draw_circle(Vector2.ZERO,radius*1.35,Color(0.51,0.94,0.82,0.05))
	draw_circle(Vector2.ZERO,radius,Color("1d3442"))
	draw_circle(Vector2.ZERO,radius*0.92,Color("213c4c"))
	draw_arc(Vector2.ZERO,radius,0.0,TAU,64,Color("83efd0"),3.0,true)
	for k in range(12):
		var a := spin+TAU*k/12.0
		draw_circle(Vector2.from_angle(a)*radius*0.97,3.0,Color(1.0,0.86,0.5,0.6+0.4*sin(a)))
	draw_set_transform(Vector2.ZERO)
	var top := Vector2(center.x,0)
	draw_colored_polygon(PackedVector2Array([top-Vector2(30,0),top+Vector2(30,0),center+Vector2(radius,0),center-Vector2(radius,0)]),Color(1,1,1,0.035))

func draw_car(id: String,livery: String,center: Vector2,zoom: float,tint: Color,heading: float = -PI/8.0) -> void:
	var definition := catalog.definition(id)
	if definition.is_empty():return
	var frame: Dictionary = definition.liveries.get(livery,definition.liveries.default)
	var art := catalog.texture(frame.path)
	if art == null:return
	var frame_size := RR_Catalog.vec(frame.frame_size)
	var destination := Rect2((center-frame_size*zoom*0.5).round(),(frame_size*zoom).round())
	var atlas_index := RR_Vehicle.frame_index(frame,heading)
	draw_texture_rect_region(art,destination,RR_Vehicle.frame_region(frame,atlas_index),tint)

## Draws the hero car through the race paint shader and body kit when it has a custom look.
func show_preview(id: String, livery: String, center: Vector2, zoom: float, heading: float = -PI/8.0) -> bool:
	var definition := catalog.definition(id)
	if definition.is_empty() or RR_Customs.is_stock(player_cosmetics):
		preview.hide()
		return false
	var frame: Dictionary = definition.liveries.get(livery,definition.liveries.default)
	var art := catalog.texture(frame.path)
	if art == null:
		preview.hide()
		return false
	var index := RR_Vehicle.frame_index(frame,heading)
	var atlas := preview_sprite.texture as AtlasTexture
	if atlas == null:
		atlas = AtlasTexture.new()
		atlas.filter_clip = true
		preview_sprite.texture = atlas
	atlas.atlas = art
	atlas.region = RR_Vehicle.frame_region(frame,index)
	var size := RR_Catalog.vec(definition.size_px)
	RR_Customs.apply_material(preview_material,player_cosmetics,size*0.55)
	var body_angle := deg_to_rad(float(frame.zero_deg))+RR_Vehicle.frame_angle(frame)*float(frame.step_sign)*index
	preview_material.set_shader_parameter("body_angle",body_angle)
	preview_kit.configure(player_cosmetics,size*0.5)
	preview_kit.rotation = body_angle
	preview.position = center.round()
	preview.scale = Vector2.ONE*zoom
	preview.show()
	return true
