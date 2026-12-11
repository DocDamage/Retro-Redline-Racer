extends Node2D
class_name RR_CarKit
## Bolt-on body parts drawn in the car's frame: rear wings, a roof roundel and a light bar.
## The parent vehicle rotates this node to match the displayed directional frame.

const CARBON := Color("1b1c21")
const CARBON_EDGE := Color("5b606a")
var look: Dictionary = {}
var half := Vector2(10,5)

func configure(cosmetics: Dictionary, half_size: Vector2) -> void:
	look = RR_Customs.normalize(cosmetics)
	half = half_size
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = int(look.wing) > 0 or int(look.roundel) > 0 or int(look.light_bar) > 0
	queue_redraw()

## Rectangles in car space (+X forward, +Y right) that the kit occupies; used by tests and previews.
func shapes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var rear := -half.x*0.9
	match int(look.get("wing",0)):
		1:
			out.append(Rect2(rear-1.0,-half.y*0.8,2.0,half.y*1.6))
		2:
			out.append(Rect2(rear-3.0,-half.y*1.05,2.5,half.y*2.1))
			out.append(Rect2(rear-1.0,-half.y*0.55,1.5,1.0))
			out.append(Rect2(rear-1.0,half.y*0.55-1.0,1.5,1.0))
		3:
			out.append(Rect2(rear-5.0,-half.y*1.2,2.5,half.y*2.4))
			out.append(Rect2(rear-3.0,-half.y*0.5,3.0,1.0))
			out.append(Rect2(rear-3.0,half.y*0.5-1.0,3.0,1.0))
	if int(look.get("light_bar",0)) > 0:
		out.append(Rect2(half.x*0.12,-half.y*0.7,1.5,half.y*1.4))
	return out

func _draw() -> void:
	var wing := int(look.get("wing",0))
	var rects := shapes()
	var wing_count := 0 if wing == 0 else (1 if wing == 1 else 3)
	for index in range(wing_count):
		var rect: Rect2 = rects[index]
		draw_rect(rect,CARBON,true,-1.0,false)
		if index == 0:
			draw_rect(Rect2(rect.position,Vector2(rect.size.x,1.0)),CARBON_EDGE,true,-1.0,false)
			draw_rect(Rect2(rect.position+Vector2(0,rect.size.y-1.0),Vector2(rect.size.x,1.0)),CARBON_EDGE,true,-1.0,false)
	if int(look.get("light_bar",0)) > 0:
		var bar: Rect2 = rects[-1]
		draw_rect(bar,CARBON,true,-1.0,false)
		for lamp in range(4):
			var y := bar.position.y+0.5+(bar.size.y-1.5)*float(lamp)/3.0
			draw_rect(Rect2(bar.position.x+0.25,y,1.0,1.0),Color("fff3c4") if lamp % 3 == 0 else Color("ffbf4a"),true,-1.0,false)
	var roundel := int(look.get("roundel",0))
	if roundel > 0:
		var fill: Color = [Color.TRANSPARENT,Color("f4f1e8"),Color("f2cf3d"),Color("17171c")][roundel]
		var center := Vector2(-half.x*0.12,0)
		var radius := maxf(1.5,half.y*0.5)
		draw_circle(center,radius,fill,true,-1.0,false)
		draw_circle(center,maxf(0.75,radius*0.42),Color("17171c") if roundel != 3 else Color("f4f1e8"),true,-1.0,false)
