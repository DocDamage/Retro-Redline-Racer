extends RefCounted
class_name RR_PhotoMode
## Photo mode for a paused race, a finished race or a replay. The game stays frozen while a
## free camera pans (WASD / arrows / left stick), zooms (Q/E, shoulders) and tilts (Z/C).
## F cycles the colour grade, H toggles the frame guides, Enter or A saves a PNG to
## user://photos, and Esc or B leaves. The HUD, menus and speed effects are hidden.

const DIRECTORY := "user://photos"
const PAN_SPEED := 420.0

var game: Node
var active := false
var camera: Camera2D
var origin := Vector2.ZERO
var zoom := 2.0
var tilt := 0.0
var guides := true
var hidden: Array[CanvasItem] = []
var overlay: Control
var last_saved := ""

func _init(owner: Node) -> void:
	game = owner

func enter() -> bool:
	if active or not is_instance_valid(game.race) or game.cameras.is_empty():return false
	active = true
	camera = game.cameras[0]
	origin = camera.position
	zoom = camera.zoom.x
	tilt = camera.rotation
	camera.position_smoothing_enabled = false
	camera.offset = Vector2.ZERO
	if game.replay_state != null:game.replay_state.playing = false
	if not game.race.paused and game.race.state == "RUNNING":
		game.race.paused = true
		game.paused = true
	hidden.clear()
	for node: CanvasItem in [game.sidebar] + Array(game.view_huds) + Array(game.speed_layers):
		if node.visible:
			hidden.append(node)
			node.hide()
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_overlay)
	game.add_child(overlay)
	return true

func leave() -> void:
	if not active:return
	active = false
	for node in hidden:
		if is_instance_valid(node):node.show()
	hidden.clear()
	if is_instance_valid(overlay):overlay.queue_free()
	if is_instance_valid(camera):camera.position_smoothing_enabled = game.quality.button_pressed
	if not is_instance_valid(game.race):return
	if game.race.state != "RESULTS":game.show_page("pause")
	else:game.show_page("replays" if game.replay_state != null else "results")

func process(dt: float) -> void:
	if not active or not is_instance_valid(camera):return
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):move.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):move.y += 1.0
	for pad in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(pad,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad,JOY_AXIS_LEFT_Y))
		if stick.length() > 0.2:move += stick
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_SHOULDER):zoom /= 1.0+dt*1.5
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_SHOULDER):zoom *= 1.0+dt*1.5
	if Input.is_physical_key_pressed(KEY_Q):zoom /= 1.0+dt*1.5
	if Input.is_physical_key_pressed(KEY_E):zoom *= 1.0+dt*1.5
	if Input.is_physical_key_pressed(KEY_Z):tilt -= dt*0.8
	if Input.is_physical_key_pressed(KEY_C):tilt += dt*0.8
	zoom = clampf(zoom,0.5,6.0)
	origin += move.rotated(tilt)*PAN_SPEED*dt/zoom
	camera.ignore_rotation = false
	camera.position = origin
	camera.zoom = Vector2.ONE*zoom
	camera.rotation = tilt
	camera.offset = Vector2.ZERO
	if is_instance_valid(overlay):overlay.queue_redraw()

## Handles a key or pad press. Returns true when photo mode used it.
func handle(event: InputEvent) -> bool:
	if not active or not event.is_pressed() or event.is_echo():return false
	var key: int = event.physical_keycode if event is InputEventKey else -1
	var button: int = event.button_index if event is InputEventJoypadButton else -1
	if key == KEY_ESCAPE or button == JOY_BUTTON_B:
		leave()
		return true
	if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or button == JOY_BUTTON_A:
		snap()
		return true
	if key == KEY_F or button == JOY_BUTTON_Y:
		game.grade_pick.select((game.grade_pick.selected+1) % game.grade_pick.item_count)
		game.update_crt_layers()
		return true
	if key == KEY_H or button == JOY_BUTTON_X:
		guides = not guides
		return true
	return false

## Saves the current view without the guides, one frame later.
func snap() -> void:
	var keep := guides
	guides = false
	if is_instance_valid(overlay):overlay.queue_redraw()
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = game.get_viewport().get_texture().get_image()
	guides = keep
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var name := "redline_%s.png" % Time.get_datetime_string_from_system().replace(":","-")
	var path := DIRECTORY.path_join(name)
	last_saved = name if image != null and image.save_png(path) == OK else "save failed"
	if is_instance_valid(overlay):overlay.queue_redraw()

func draw_overlay() -> void:
	var size := overlay.size
	if guides:
		var thirds := Color(1,1,1,0.18)
		for k in [1,2]:
			overlay.draw_line(Vector2(size.x*k/3.0,0),Vector2(size.x*k/3.0,size.y),thirds,1.0)
			overlay.draw_line(Vector2(0,size.y*k/3.0),Vector2(size.x,size.y*k/3.0),thirds,1.0)
		var help := "PHOTO  WASD PAN  Q/E ZOOM  Z/C TILT  F FILTER  H GUIDES  ENTER SAVE  ESC EXIT"
		var scale := 1.0 if size.x < 1100.0 else 2.0
		var width := RR_PixelFont.width(help,scale)
		overlay.draw_rect(Rect2(Vector2((size.x-width)*0.5-10,size.y-7*scale-22),Vector2(width+20,7*scale+14)),Color(0,0,0,0.55))
		RR_PixelFont.draw(overlay,Vector2((size.x-width)*0.5,size.y-7*scale-15),help,scale,Color("eaf2f5"))
		if not last_saved.is_empty():
			RR_PixelFont.draw(overlay,Vector2(16,16),"SAVED "+last_saved,scale,Color("62f08a"),Color(0,0,0,0.6))

func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	OS.shell_open(ProjectSettings.globalize_path(DIRECTORY))
