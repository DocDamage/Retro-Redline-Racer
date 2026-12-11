extends VBoxContainer
class_name RR_CourseEditor

signal test_requested(course: Dictionary)
signal course_saved(id: String)
signal load_requested

const CELL_LAYERS := ["paint_cells","road_edits"]
const ROUTE_POINTS := 0
const GATE_TOOL := 5
const GRID_TOOL := 6
const FILL_TOOL := 7
const ROAD_BRUSH := 8
const ROAD_ERASER := 9
const PROP_TOOL := 10
const AREA_TOOL := 11
const STRUCTURE_TOOL := 12
const STRUCTURE_SIZES := {"bridge":{"length":352.0,"ramp":96.0},"ramp":{"length":36.0,"lift":0.8}}

var library: RR_TrackLibrary
var builder: RR_TrackBuilder
var author: Dictionary = {}
var course: Dictionary = {}
var baseline_revision := ""
var baseline_id := ""
var clean_author := {}
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var preview: RR_Track
var reference: Sprite2D
var reference_opacity: SpinBox
var reference_scale: SpinBox
var reference_x: SpinBox
var reference_y: SpinBox
var canvas: Control
var overlay: Control
var title_input: LineEdit
var id_input: LineEdit
var width_input: SpinBox
var grid_input: SpinBox
var closed_input: CheckButton
var tool: OptionButton
var surface: OptionButton
var road_atlas: OptionButton
var ground_atlas: OptionButton
var brush_size: OptionButton
var gate_width: SpinBox
var grid_slot: SpinBox
var grid_angle: SpinBox
var prop_variant: OptionButton
var prop_angle: SpinBox
var area_kind: OptionButton
var pit_directional: CheckButton
var structure_kind: OptionButton
var structure_length: SpinBox
var selected_structure := -1
var selected_prop_layer := ""
var selected_prop_index := -1
var default_mode: OptionButton
var default_mood: OptionButton
var default_wet: SpinBox
var default_weather: OptionButton
var default_laps: SpinBox
var report: Label
var view_scale := 0.5
var origin := Vector2(16,16)
var active_point := -1
var active_gate := -1
var previous_cell := Vector2i.ZERO
var stroking := false
var stroke_before: Dictionary = {}
var fill_start := Vector2i.ZERO
var fill_end := Vector2i.ZERO
var cursor := Vector2i.ZERO
var controller_editing := false
var area_erasing := false

func setup(courses: RR_TrackLibrary, initial: Dictionary) -> void:
	library = courses
	builder = RR_TrackBuilder.new(library)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var actions := HFlowContainer.new()
	add_child(actions)
	add_button(actions,"Undo",undo)
	add_button(actions,"Redo",redo)
	add_button(actions,"Reverse as copy",reverse_route)
	add_button(actions,"Fit course",fit_course)
	add_button(actions,"New draft",func(): confirm_replace(new_draft))
	add_button(actions,"Load selected course",confirm_load)
	add_button(actions,"Save draft",save_draft)
	add_button(actions,"Browse saved drafts",request_draft)
	add_button(actions,"Save course",save_course)
	add_button(actions,"Save course as…",request_save_as)
	add_button(actions,"Export course JSON",export_course)
	add_button(actions,"Open exports folder",open_exports_folder)
	add_button(actions,"Test drive",test_course)
	var settings := HFlowContainer.new()
	add_child(settings)
	title_input = LineEdit.new()
	title_input.placeholder_text = "Course name"
	title_input.custom_minimum_size.x = 138
	settings.add_child(title_input)
	id_input = LineEdit.new()
	id_input.placeholder_text = "Course ID"
	id_input.custom_minimum_size.x = 115
	settings.add_child(id_input)
	width_input = spin(settings,"Road px",48,240)
	grid_input = spin(settings,"Grid slots",1,16)
	closed_input = CheckButton.new()
	closed_input.text = "Circuit"
	settings.add_child(closed_input)
	add_button(settings,"Apply course settings",apply_settings)
	road_atlas = atlas_palette(settings,"Road tiles")
	ground_atlas = atlas_palette(settings,"Ground tiles")
	var defaults := HFlowContainer.new()
	add_child(defaults)
	default_mode = choices(defaults,[])
	default_mood = choices(defaults,["Day","Sunset","Night"])
	default_weather = choices(defaults,["Fixed wetness","Clear","Rain","Random weather"])
	default_wet = spin(defaults,"Starting wetness %",0,100)
	default_laps = spin(defaults,"Default laps",1,99)
	closed_input.toggled.connect(func(value: bool):refresh_default_modes(value))
	var tools := HFlowContainer.new()
	add_child(tools)
	tool = choices(tools,["Route points","Surface brush","Barrier brush","Tire brush","Erase terrain and props","Checkpoint gates","Starting slots","Bounded surface fill","Road brush","Road eraser","Move or remove prop","Draw pit or hazard","Bridge or jump ramp"])
	surface = choices(tools,RR_TrackLibrary.SURFACES)
	for index in range(RR_TrackLibrary.SURFACES.size()):
		surface.set_item_icon(index,tile_icon(RR_Track.PAINT_ATLASES[RR_TrackLibrary.SURFACES[index]]))
	tool.set_item_icon(3,library.assets.texture(RR_Track.PROP_PATH+"tire.png"))
	brush_size = choices(tools,["1 × 1","3 × 3","5 × 5"])
	gate_width = spin(tools,"Gate px",16,240)
	grid_slot = spin(tools,"Slot",1,16)
	grid_angle = spin(tools,"Slot rotation",-180,180)
	add_button(tools,"Auto gates and grid",reset_markers)
	add_button(tools,"Focus canvas",func():overlay.grab_focus())
	add_button(tools,"Clear painted layer",func():confirm_clear_layer())
	var props := HFlowContainer.new()
	add_child(props)
	prop_variant = choices(props,RR_TrackLibrary.BARRIERS)
	for index in range(RR_TrackLibrary.BARRIERS.size()):
		var path := RR_Track.PROP_PATH+"barrier_%s.png" % RR_TrackLibrary.BARRIERS[index]
		prop_variant.set_item_icon(index,atlas_icon(path,Vector2i.ZERO))
	tool.set_item_icon(2,prop_variant.get_item_icon(0))
	prop_variant.item_selected.connect(func(index: int):tool.set_item_icon(2,prop_variant.get_item_icon(index)))
	prop_angle = spin(props,"Prop / pit angle",-180,180)
	add_button(props,"Apply barrier angle and color",apply_prop_style)
	area_kind = choices(props,["Pit lane","Oil patch","Puddle"])
	pit_directional = CheckButton.new()
	pit_directional.text = "Directional pit"
	props.add_child(pit_directional)
	var structures := HFlowContainer.new()
	add_child(structures)
	structure_kind = choices(structures,["Bridge (over/underpass)","Jump ramp"])
	structure_kind.item_selected.connect(func(index: int):
		structure_length.value = 352 if index == 0 else 36)
	structure_length = spin(structures,"Length px",16,960)
	structure_length.value = 352
	add_button(structures,"Switch road on top",switch_bridge_road)
	add_button(structures,"Flip ramp direction",flip_selected_structure)
	add_button(structures,"Apply length",apply_structure_length)
	var reference_controls := HFlowContainer.new()
	add_child(reference_controls)
	add_button(reference_controls,"Load reference PNG",open_reference)
	add_button(reference_controls,"Clear reference",clear_reference)
	reference_opacity = spin(reference_controls,"Opacity %",0,100)
	reference_opacity.value = 40
	reference_scale = spin(reference_controls,"Scale %",5,300)
	reference_scale.value = 100
	reference_x = spin(reference_controls,"Offset X",-4096,4096)
	reference_y = spin(reference_controls,"Offset Y",-4096,4096)
	for control in [reference_opacity,reference_scale,reference_x,reference_y]:
		control.value_changed.connect(func(_value: float): update_view())
	report = Label.new()
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(report)
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(260,220)
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.clip_contents = true
	add_child(canvas)
	overlay = Control.new()
	overlay.z_index = 2
	overlay.focus_mode = Control.FOCUS_ALL
	canvas.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_route)
	overlay.gui_input.connect(edit_canvas)
	overlay.focus_entered.connect(func():
		report.text = "D-pad / arrows move · A / Enter apply · X / Delete erase · B / Esc back"
		update_view())
	overlay.focus_exited.connect(func():
		cancel_controller_edit()
		update_view())
	load_course(initial)
	fit_course.call_deferred()

func add_button(row: Control, title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	row.add_child(button)

func choices(row: Control, items: Array) -> OptionButton:
	var control := OptionButton.new()
	for item: String in items:
		control.add_item(item.replace("_"," ").capitalize())
	row.add_child(control)
	return control

func atlas_palette(row: Control, caption: String) -> OptionButton:
	var label := Label.new()
	label.text = caption
	row.add_child(label)
	var palette := choices(row,RR_TrackLibrary.ATLASES)
	for index in range(RR_TrackLibrary.ATLASES.size()):
		palette.set_item_icon(index,tile_icon(RR_TrackLibrary.ATLASES[index]))
	return palette

func tile_icon(atlas: String) -> Texture2D:
	return atlas_icon(RR_Track.atlas_path(atlas),RR_Track.FILL_TILE)

func atlas_icon(path: String, cell: Vector2i) -> Texture2D:
	var icon := AtlasTexture.new()
	icon.atlas = library.assets.texture(path)
	icon.region = Rect2(Vector2(cell*RR_Track.TILE),Vector2.ONE*RR_Track.TILE)
	icon.filter_clip = true
	return icon

func spin(row: Control, text: String, minimum: int, maximum: int) -> SpinBox:
	var label := Label.new()
	label.text = text
	row.add_child(label)
	var control := SpinBox.new()
	control.min_value = minimum
	control.max_value = maximum
	control.step = 1.0
	row.add_child(control)
	return control

func load_course(initial: Dictionary) -> void:
	baseline_id = "" if library.is_shipped(initial.id) else str(initial.id)
	baseline_revision = str(initial.revision)
	author = {"id":str(initial.id)+"_custom" if baseline_id.is_empty() else initial.id,
		"name":str(initial.name)+" Custom" if baseline_id.is_empty() else initial.name,
		"size":initial.size,"points":initial.points,"road_width":initial.width,"grid_count":initial.grid.size(),
		"closed":initial.closed,"surface":initial.surface,"ground":initial.ground,"modes":initial.modes,
		"road_texture":initial.road_texture,"ground_texture":initial.ground_texture,"pits":initial.get("pits",[]),"zones":initial.get("zones",[]),
		"hazards":initial.get("hazards",[]),"defaults":initial.get("defaults",{}),"structures":initial.get("structures",[]),
		"paint_cells":initial.get("paint_cells",[]),"road_edits":[],"barriers":[],"tires":[],"manual_grid":{},"manual_gates":[]}.duplicate(true)
	var source: Variant = initial.get("author_spec")
	if source is Dictionary:
		if valid_cell_layer(source.get("road_edits",[]),"road_edits"):
			author.road_edits = source.get("road_edits",[]).duplicate(true)
		if source.get("manual_gates",[]) is Array and not source.get("manual_gates",[]).is_empty():
			for gate: Dictionary in initial.gates:
				author.manual_gates.append({"fraction":float(gate.distance)/float(initial.length_px),"width":gate.width})
		if source.get("manual_grid",{}) is Dictionary:
			for key in source.get("manual_grid",{}):
				if str(key).is_valid_int() and int(key) >= 0 and int(key) < initial.grid.size():
					author.manual_grid[str(key)] = initial.grid[int(key)].duplicate(true)
	for prop: Dictionary in initial.get("props", []):
		if prop.kind == "barrier":
			author.barriers.append(prop.p + [prop.heading,prop.get("variant","red")])
		elif prop.kind == "tire":
			author.tires.append(prop.p.duplicate())
	undo_stack.clear()
	redo_stack.clear()
	selected_prop_index = -1
	selected_structure = -1
	normalize_layers()
	place_cursor_at_start()
	clean_author = author.duplicate(true)
	sync_settings()
	rebuild()

func sync_settings() -> void:
	title_input.text = author.name
	id_input.text = author.id
	width_input.value = author.road_width
	grid_input.value = author.grid_count
	road_atlas.select(RR_TrackLibrary.ATLASES.find(author.get("road_texture",RR_TrackBuilder.ROAD_TEXTURES.get(author.surface,"race_track_1"))))
	ground_atlas.select(RR_TrackLibrary.ATLASES.find(author.get("ground_texture",RR_TrackBuilder.GROUND_TEXTURES.get(author.ground,"grass"))))
	closed_input.button_pressed = author.closed
	gate_width.value = roundf(float(author.road_width)*0.84)
	grid_slot.max_value = author.grid_count
	refresh_default_modes(bool(author.closed))
	var metadata: Dictionary = author.get("defaults",{})
	for index in range(default_mode.item_count):
		if default_mode.get_item_metadata(index) == metadata.get("mode"):
			default_mode.select(index)
	default_mood.select(maxi(0,["day","sunset","night"].find(metadata.get("mood","day"))))
	default_wet.value = roundf(float(metadata.get("wetness",0.0))*100.0)
	default_weather.select(maxi(0,RR_TrackLibrary.WEATHER_MODES.find(metadata.get("weather_mode","fixed"))))
	default_laps.value = int(metadata.get("laps",3))

func refresh_default_modes(closed: bool) -> void:
	var modes: Array = author.get("modes",[]) if bool(author.get("closed")) == closed else (["circuit","time_trial","drift","elimination"] if closed else ["rally"])
	default_mode.clear()
	for mode: String in modes:
		default_mode.add_item(mode.capitalize())
		default_mode.set_item_metadata(default_mode.item_count-1,mode)

func apply_settings() -> void:
	var previous := author.duplicate(true)
	author.name = title_input.text.strip_edges()
	author.id = id_input.text.strip_edges()
	author.road_width = width_input.value
	author.grid_count = int(grid_input.value)
	if road_atlas.selected >= 0:
		var texture: String = RR_TrackLibrary.ATLASES[road_atlas.selected]
		if author.has("road_texture") or texture != RR_TrackBuilder.ROAD_TEXTURES.get(author.surface):
			author.road_texture = texture
	if ground_atlas.selected >= 0:
		var texture: String = RR_TrackLibrary.ATLASES[ground_atlas.selected]
		if author.has("ground_texture") or texture != RR_TrackBuilder.GROUND_TEXTURES.get(author.ground):
			author.ground_texture = texture
	grid_slot.max_value = author.grid_count
	for key in author.manual_grid.keys():
		if int(key) >= author.grid_count:
			author.manual_grid.erase(key)
	if author.closed != closed_input.button_pressed:
		author.closed = closed_input.button_pressed
		author.modes = ["circuit","time_trial","drift","elimination"] if author.closed else ["rally"]
		author.manual_gates.clear()
		author.manual_grid.clear()
	if default_mode.selected >= 0:
		var metadata := {"mode":default_mode.get_item_metadata(default_mode.selected),"mood":["day","sunset","night"][default_mood.selected],"wetness":default_wet.value/100.0,"laps":int(default_laps.value)}
		if default_weather.selected > 0:
			metadata.weather_mode = RR_TrackLibrary.WEATHER_MODES[default_weather.selected]
		var implicit := {"mode":author.modes[0],"mood":"day","wetness":0.0,"laps":3}
		author.defaults = {} if author.get("defaults",{}).is_empty() and metadata == implicit else metadata
	commit_edit(previous)

func commit_edit(previous: Dictionary) -> void:
	normalize_layers()
	if previous == author:
		return
	push_history(undo_stack,make_patch(author,previous))
	redo_stack.clear()
	rebuild()

func push_history(stack: Array[Dictionary], patch: Dictionary) -> void:
	stack.append(patch)
	while stack.size() > 50:
		stack.pop_front()
	var cells := 0
	for entry in stack:
		cells += int(entry.cost)
	while cells > 100000 and stack.size() > 1:
		var entry: Dictionary = stack.pop_front()
		cells -= int(entry.cost)

func undo() -> void:
	if not undo_stack.is_empty():
		var patch: Dictionary = undo_stack.pop_back()
		push_history(redo_stack,apply_patch(patch))
		sync_settings()
		rebuild()

func redo() -> void:
	if not redo_stack.is_empty():
		var patch: Dictionary = redo_stack.pop_back()
		push_history(undo_stack,apply_patch(patch))
		sync_settings()
		rebuild()

static func cell_map(entries: Array) -> Dictionary:
	var mapped := {}
	for entry: Array in entries:
		mapped[Vector2i(int(entry[0]),int(entry[1]))] = entry[2]
	return mapped

static func sorted_cells(mapped: Dictionary) -> Array:
	var result := []
	var keys := mapped.keys()
	keys.sort_custom(func(a: Vector2i,b: Vector2i)->bool:return a.y < b.y if a.y != b.y else a.x < b.x)
	for key: Vector2i in keys:result.append([key.x,key.y,mapped[key]])
	return result

func normalize_layers() -> void:
	for layer in CELL_LAYERS:author[layer] = sorted_cells(cell_map(author.get(layer,[])))

static func make_patch(from: Dictionary, to: Dictionary) -> Dictionary:
	var patch := {"values":{},"cells":{},"cost":0}
	for key in to:
		if from.get(key) == to[key]:continue
		if key in CELL_LAYERS:
			var current := cell_map(from.get(key,[]))
			var target := cell_map(to[key])
			var changes := {}
			for cell in current:
				if current[cell] != target.get(cell):changes[cell] = target.get(cell)
			for cell in target:
				if not current.has(cell):changes[cell] = target[cell]
			patch.cells[key] = changes
			patch.cost += changes.size()
		else:
			var value: Variant = to[key]
			patch.values[key] = value.duplicate(true) if value is Array or value is Dictionary else value
			patch.cost += value.size() if value is Array or value is Dictionary else 1
	return patch

func apply_patch(patch: Dictionary) -> Dictionary:
	var before := author.duplicate(true)
	author.merge(patch.values.duplicate(true),true)
	for layer in patch.cells:
		var current := cell_map(author.get(layer,[]))
		for cell in patch.cells[layer]:
			var value: Variant = patch.cells[layer][cell]
			if value == null:current.erase(cell)
			else:current[cell] = value
		author[layer] = sorted_cells(current)
	return make_patch(author,before)

func reverse_route() -> void:
	if author.points.size() < (3 if author.closed else 2):
		report.text = "Add enough route points before reversing."
		return
	var previous := author.duplicate(true)
	var first: Array = author.points[0]
	author.points.reverse()
	if author.closed:
		author.points.pop_back()
		author.points.push_front(first)
	author.id += "_reverse"
	author.name += " Reverse"
	for gate: Dictionary in author.manual_gates:
		if not author.closed or float(gate.fraction) > 0.0:
			gate.fraction = 1.0-float(gate.fraction)
	sort_gates()
	author.manual_grid.clear()
	for pit: Dictionary in author.get("pits",[]):
		if pit.has("heading"):pit.heading = wrapf(float(pit.heading)+PI,-PI,PI)
	for entry: Dictionary in author.get("structures",[]):
		if entry.kind == "ramp":entry.heading = wrapf(float(entry.heading)+PI,-PI,PI)
	var reversed := builder.build(author)
	if not reversed.has("course"):
		author = previous
		report.text = "Cannot reverse this course. " + str(reversed.error)
		return
	sync_settings()
	commit_edit(previous)

func rebuild() -> void:
	var result := builder.build(author)
	course = result.get("course",{})
	if not course.is_empty():
		if is_instance_valid(preview):
			canvas.remove_child(preview)
			preview.queue_free()
		preview = RR_Track.new()
		canvas.add_child(preview)
		canvas.move_child(preview,0)
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.setup(course,library.assets)
		preview.set_debug(true)
		report.text = "%.1f m · %d gates · %d starting slots" % [float(course.length_px)/RR_VehicleModel.PPM,course.gates.size(),course.grid.size()]
	else:
		report.text = "Draft: " + str(result.error)
	update_view()

func fit_course() -> void:
	var bounds := RR_Catalog.vec(author.size) * RR_Track.TILE
	view_scale = clampf(minf((canvas.size.x-32.0)/bounds.x,(canvas.size.y-32.0)/bounds.y),0.05,1.0)
	origin = (canvas.size-bounds*view_scale)*0.5
	update_view()

func update_view() -> void:
	if is_instance_valid(preview):
		preview.position = origin
		preview.scale = Vector2.ONE*view_scale
	if is_instance_valid(reference):
		var bounds := RR_Catalog.vec(author.size)*RR_Track.TILE
		reference.position = origin+Vector2(reference_x.value,reference_y.value)*view_scale
		reference.scale = bounds/reference.texture.get_size()*view_scale*reference_scale.value/100.0
		reference.modulate.a = reference_opacity.value/100.0
	overlay.queue_redraw()

func open_reference() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Choose an editor reference image"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.add_filter("*.png", "PNG image")
	add_child(dialog)
	dialog.file_selected.connect(func(path: String):
		if not load_reference(path):
			report.text = "Choose a PNG no larger than 4096 × 4096 or 12 MB."
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.65)

func load_reference(path: String) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() < 24 or file.get_length() > 12*1024*1024:
		return false
	var bytes := file.get_buffer(file.get_length())
	if bytes.slice(0,8).hex_encode() != "89504e470d0a1a0a" or bytes.slice(12,16).get_string_from_ascii() != "IHDR":
		return false
	var width := (int(bytes[16])<<24)|(int(bytes[17])<<16)|(int(bytes[18])<<8)|int(bytes[19])
	var height := (int(bytes[20])<<24)|(int(bytes[21])<<16)|(int(bytes[22])<<8)|int(bytes[23])
	if width < 1 or height < 1 or width > 4096 or height > 4096:
		return false
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK:
		return false
	clear_reference()
	reference = Sprite2D.new()
	reference.centered = false
	reference.z_index = 1
	reference.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	reference.texture = ImageTexture.create_from_image(image)
	canvas.add_child(reference)
	update_view()
	return true

func clear_reference() -> void:
	if is_instance_valid(reference):
		canvas.remove_child(reference)
		reference.queue_free()
		reference = null

func draw_route() -> void:
	var points := PackedVector2Array()
	for entry: Array in author.get("points",[]):
		points.append(origin + RR_Catalog.vec(entry)*view_scale)
	if author.get("closed",false) and not points.is_empty():
		points.append(points[0])
	if points.size() > 1:
		overlay.draw_polyline(points,Color.SKY_BLUE,1.5,true)
	for i in range(author.get("points",[]).size()):
		overlay.draw_circle(points[i],4.0,Color.ORANGE if i == 0 else Color.SKY_BLUE)
	if stroking and tool.selected in [FILL_TOOL,AREA_TOOL] and not area_erasing:
		var begin := Vector2(fill_start.min(fill_end)*RR_Track.TILE)*view_scale+origin
		var extent := Vector2((fill_end-fill_start).abs()+Vector2i.ONE)*RR_Track.TILE*view_scale
		overlay.draw_rect(Rect2(begin,extent),Color.GOLD,false,2.0)
	for index in range(author.get("structures",[]).size()):
		var entry: Dictionary = author.structures[index]
		var half := Vector2(float(entry.get("length",36.0)),float(entry.get("width",72.0)))*0.5
		var corners := PackedVector2Array()
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),Vector2(-1,-1)]:
			corners.append(origin+(RR_Catalog.vec(entry.p)+(corner*half).rotated(float(entry.heading)))*view_scale)
		var color := Color.GOLD if index == selected_structure else (Color.LIGHT_SLATE_GRAY if entry.kind == "bridge" else Color.ORANGE)
		overlay.draw_polyline(corners,color,2.0 if index == selected_structure else 1.0)
		var center := origin+RR_Catalog.vec(entry.p)*view_scale
		overlay.draw_line(center,center+Vector2.from_angle(float(entry.heading))*maxf(12.0,half.x*view_scale),color,2.0)
	if has_selected_prop():
		var prop: Array = author[selected_prop_layer][selected_prop_index]
		var point := origin+Vector2(prop[0],prop[1])*view_scale
		overlay.draw_circle(point,8.0,Color.GOLD,false,2.0,true)
	if overlay.has_focus():
		var size_px := float(RR_Track.TILE)*view_scale
		var top_left := origin+Vector2(cursor*RR_Track.TILE)*view_scale
		overlay.draw_rect(Rect2(top_left,Vector2.ONE*size_px),Color.GOLD,false,2.0)
		var center := top_left+Vector2.ONE*size_px*0.5
		overlay.draw_circle(center,2.0,Color.WHITE)

func edit_canvas(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		if edit_controller(event):overlay.accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed and controller_editing:cancel_controller_edit()
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor: Vector2 = (event.position-origin)/view_scale
			view_scale = clampf(view_scale*(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.2),0.05,2.5)
			origin = event.position-anchor*view_scale
			update_view()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			begin_stroke(event.position,event.button_index == MOUSE_BUTTON_RIGHT)
		elif not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and stroking:
			stroking = false
			if tool.selected == FILL_TOOL:
				flood_surface(fill_start,fill_end)
				update_view()
			elif tool.selected == AREA_TOOL and not area_erasing:
				place_area(fill_start,fill_end)
			active_point = -1
			active_gate = -1
			sort_gates()
			commit_edit(stroke_before)
		overlay.accept_event()
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			origin += event.relative
			update_view()
		elif stroking:
			var position: Vector2 = (event.position-origin)/view_scale
			if tool.selected == 0 and active_point >= 0:
				author.points[active_point] = [roundf(position.x),roundf(position.y)]
				update_view()
			elif tool.selected == 5 and active_gate >= 0 and not is_endpoint(active_gate):
				author.manual_gates[active_gate].fraction = clampf(RR_TrackBuilder.nearest_route(author,position).fraction,0.001,0.999)
			elif tool.selected in [1,2,3,4,ROAD_BRUSH,ROAD_ERASER]:
				paint_to(Vector2i((position/RR_Track.TILE).floor()))
			elif tool.selected in [FILL_TOOL,AREA_TOOL]:
				fill_end = Vector2i((position/RR_Track.TILE).floor())
				update_view()
			elif tool.selected == PROP_TOOL:
				move_selected_prop(position)
				update_view()
			elif tool.selected == STRUCTURE_TOOL:
				move_selected_structure(position)
				update_view()

func place_cursor_at_start() -> void:
	if author.points.is_empty():
		cursor = Vector2i(int(author.size[0])/2,int(author.size[1])/2)
	else:
		cursor = Vector2i((RR_Catalog.vec(author.points[0])/RR_Track.TILE).floor())

func edit_controller(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		var directions := {JOY_BUTTON_DPAD_LEFT:Vector2i.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2i.RIGHT,
			JOY_BUTTON_DPAD_UP:Vector2i.UP,JOY_BUTTON_DPAD_DOWN:Vector2i.DOWN}
		if directions.has(event.button_index):
			move_cursor(directions[event.button_index])
			return true
	for input in [["ui_left",Vector2i.LEFT],["ui_right",Vector2i.RIGHT],["ui_up",Vector2i.UP],["ui_down",Vector2i.DOWN]]:
		if event.is_action_pressed(input[0],true):
			move_cursor(input[1])
			return true
	if event.is_action_pressed("ui_accept") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A):
		apply_cursor(false)
		return true
	var erase: bool = (event is InputEventKey and event.physical_keycode == KEY_DELETE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X)
	if erase and event.is_pressed():
		apply_cursor(true)
		return true
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		if controller_editing:cancel_controller_edit()
		else:tool.grab_focus()
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var world := cursor_world()
		var screen_position := origin+world*view_scale
		view_scale = clampf(view_scale*(1.2 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else 1.0/1.2),0.05,2.5)
		origin = screen_position-world*view_scale
		update_view()
		return true
	return false

func cursor_world() -> Vector2:
	return Vector2(cursor*RR_Track.TILE)+Vector2.ONE*RR_Track.TILE*0.5

func move_cursor(direction: Vector2i) -> void:
	var bounds := Vector2i(int(author.size[0]),int(author.size[1]))-Vector2i.ONE
	cursor = (cursor+direction).clamp(Vector2i.ZERO,bounds)
	var world := cursor_world()
	if controller_editing:
		if tool.selected == ROUTE_POINTS and active_point >= 0:
			author.points[active_point] = [world.x,world.y]
		elif tool.selected == GATE_TOOL and active_gate >= 0:
			author.manual_gates[active_gate].fraction = clampf(RR_TrackBuilder.nearest_route(author,world).fraction,0.001,0.999)
		elif tool.selected in [FILL_TOOL,AREA_TOOL]:
			fill_end = cursor
		elif tool.selected == PROP_TOOL:
			move_selected_prop(world)
		elif tool.selected == STRUCTURE_TOOL:
			move_selected_structure(world)
	var screen_position := origin+world*view_scale
	var inset := Vector2(28,28)
	origin += screen_position.clamp(inset,(overlay.size-inset).max(inset))-screen_position
	update_view()

func apply_cursor(erase: bool) -> void:
	if controller_editing:
		if erase:
			cancel_controller_edit()
			return
		if tool.selected == FILL_TOOL:flood_surface(fill_start,fill_end)
		elif tool.selected == AREA_TOOL:place_area(fill_start,fill_end)
		sort_gates()
		controller_editing = false
		stroking = false
		active_point = -1
		active_gate = -1
		commit_edit(stroke_before)
		return
	if tool.selected == FILL_TOOL and erase:return
	if erase and tool.selected in [1,2,3,ROAD_BRUSH]:
		var previous := author.duplicate(true)
		var old_tool := tool.selected
		tool.select(ROAD_ERASER if old_tool == ROAD_BRUSH else 4)
		previous_cell = cursor
		paint_to(cursor)
		tool.select(old_tool)
		commit_edit(previous)
		return
	begin_stroke(origin+cursor_world()*view_scale,erase)
	if not erase and ((tool.selected == ROUTE_POINTS and active_point >= 0) or (tool.selected == GATE_TOOL and active_gate >= 0 and not is_endpoint(active_gate)) or tool.selected in [FILL_TOOL,AREA_TOOL] or (tool.selected == PROP_TOOL and has_selected_prop()) or (tool.selected == STRUCTURE_TOOL and selected_structure >= 0 and grabbed_structure)):
		controller_editing = true
	else:
		stroking = false
		sort_gates()
		commit_edit(stroke_before)
	update_view()

func cancel_controller_edit() -> void:
	if not controller_editing:return
	controller_editing = false
	stroking = false
	active_point = -1
	active_gate = -1
	author = stroke_before
	rebuild()

func begin_stroke(screen_position: Vector2, erase: bool) -> void:
	stroke_before = author.duplicate(true)
	stroking = true
	var position := (screen_position-origin)/view_scale
	area_erasing = false
	if tool.selected == PROP_TOOL:
		pick_prop(position,erase)
		return
	if tool.selected == STRUCTURE_TOOL:
		edit_structure(position,erase)
		return
	if tool.selected == AREA_TOOL:
		area_erasing = erase
		if erase:
			erase_area(position)
		else:
			fill_start = Vector2i((position/RR_Track.TILE).floor())
			fill_end = fill_start
		update_view()
		return
	if tool.selected == 5:
		edit_gate(position,erase)
		return
	if tool.selected == 6:
		edit_grid(position,erase)
		return
	if tool.selected == 7:
		fill_start = Vector2i((position/RR_Track.TILE).floor())
		fill_end = fill_start
		update_view()
		return
	if tool.selected != 0:
		previous_cell = Vector2i((position/RR_Track.TILE).floor())
		paint_to(previous_cell)
		return
	active_point = -1
	for i in range(author.points.size()):
		if RR_Catalog.vec(author.points[i]).distance_to(position)*view_scale < 10.0:
			active_point = i
			break
	if erase and active_point >= 0:
		author.points.remove_at(active_point)
		active_point = -1
	elif not erase and active_point < 0 and author.points.size() < 256:
		author.points.append([roundf(position.x),roundf(position.y)])
		active_point = author.points.size()-1
	update_view()

var grabbed_structure := false

## Road directions under a point, nearest first; a crossing yields two.
func route_headings_at(position: Vector2) -> Array[float]:
	var path := PackedVector2Array()
	for entry: Array in author.get("points",[]):path.append(RR_Catalog.vec(entry))
	if author.get("closed",false) and not path.is_empty():path.append(path[0])
	var found: Array[Dictionary] = []
	for index in range(1,path.size()):
		var closest := Geometry2D.get_closest_point_to_segment(position,path[index-1],path[index])
		var distance := closest.distance_to(position)
		if distance <= float(author.road_width)*0.75:
			found.append({"distance":distance,"heading":(path[index]-path[index-1]).angle()})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	var headings: Array[float] = []
	for item in found:
		if not headings.any(func(h: float) -> bool: return absf(Vector2.from_angle(h).dot(Vector2.from_angle(float(item.heading)))) > 0.94):
			headings.append(float(item.heading))
	return headings

func structure_index_at(position: Vector2) -> int:
	for index in range(author.get("structures",[]).size()-1,-1,-1):
		var entry: Dictionary = author.structures[index]
		var local := (position-RR_Catalog.vec(entry.p)).rotated(-float(entry.heading))
		var half := Vector2(float(entry.get("length",36.0)),float(entry.get("width",72.0)))*0.5+Vector2.ONE*8.0/view_scale
		if absf(local.x) <= half.x and absf(local.y) <= half.y:return index
	return -1

## Click empty road to place, click a structure to select and drag it, right-click to remove it.
func edit_structure(position: Vector2, erase: bool) -> void:
	author.structures = author.get("structures",[])
	grabbed_structure = false
	var index := structure_index_at(position)
	if erase:
		if index >= 0:author.structures.remove_at(index)
		selected_structure = -1
		update_view()
		return
	if index >= 0:
		selected_structure = index
		grabbed_structure = true
		structure_kind.select(0 if author.structures[index].kind == "bridge" else 1)
		structure_length.value = float(author.structures[index].get("length",36.0))
		update_view()
		return
	var headings := route_headings_at(position)
	if headings.is_empty():
		report.text = "Place bridges and jump ramps on the road."
		selected_structure = -1
		return
	if author.structures.size() >= RR_TrackStructures.MAX_STRUCTURES:
		report.text = "A course can hold %d bridges and ramps." % RR_TrackStructures.MAX_STRUCTURES
		return
	var kind := "bridge" if structure_kind.selected == 0 else "ramp"
	var entry := {"kind":kind,"p":[roundf(position.x),roundf(position.y)],"heading":snappedf(headings[0],0.000001),
		"length":structure_length.value,"width":minf(200.0,float(author.road_width)-8.0 if kind == "bridge" else float(author.road_width)-24.0)}
	if kind == "bridge":
		entry.length = clampf(structure_length.value,160.0,960.0)
		entry.ramp = clampf(float(entry.length)*0.27,32.0,384.0)
		entry.width = clampf(float(entry.width),48.0,200.0)
	else:
		entry.length = clampf(structure_length.value,16.0,96.0)
		entry.lift = STRUCTURE_SIZES.ramp.lift
		entry.width = clampf(float(entry.width),24.0,200.0)
	author.structures.append(entry)
	selected_structure = author.structures.size()-1
	update_view()

func move_selected_structure(position: Vector2) -> void:
	if selected_structure < 0 or selected_structure >= author.get("structures",[]).size() or not grabbed_structure:return
	var entry: Dictionary = author.structures[selected_structure]
	entry.p = [roundf(position.x),roundf(position.y)]
	var headings := route_headings_at(position)
	if not headings.is_empty():
		# Keep the current road (and ramp direction) while dragging along it.
		var current := Vector2.from_angle(float(entry.heading))
		var best := headings[0]
		for heading in headings:
			if absf(current.dot(Vector2.from_angle(heading))) > absf(current.dot(Vector2.from_angle(best)))+0.01:best = heading
		entry.heading = snappedf(best if current.dot(Vector2.from_angle(best)) >= 0.0 else wrapf(best+PI,-PI,PI),0.000001)

func selected_structure_entry() -> Dictionary:
	if selected_structure < 0 or selected_structure >= author.get("structures",[]).size():
		report.text = "Select a bridge or jump ramp first."
		return {}
	return author.structures[selected_structure]

## At a crossing, carry the other road over the bridge instead.
func switch_bridge_road() -> void:
	var entry := selected_structure_entry()
	if entry.is_empty():return
	var headings := route_headings_at(RR_Catalog.vec(entry.p))
	var current := Vector2.from_angle(float(entry.heading))
	for heading in headings:
		if absf(current.dot(Vector2.from_angle(heading))) < 0.94:
			var previous := author.duplicate(true)
			entry.heading = snappedf(heading,0.000001)
			commit_edit(previous)
			return
	report.text = "Only one road passes here. Place the bridge where two roads cross."

func flip_selected_structure() -> void:
	var entry := selected_structure_entry()
	if entry.is_empty():return
	var previous := author.duplicate(true)
	entry.heading = snappedf(wrapf(float(entry.heading)+PI,-PI,PI),0.000001)
	commit_edit(previous)

func apply_structure_length() -> void:
	var entry := selected_structure_entry()
	if entry.is_empty():return
	var previous := author.duplicate(true)
	if entry.kind == "bridge":
		entry.length = clampf(structure_length.value,160.0,960.0)
		entry.ramp = clampf(float(entry.length)*0.27,32.0,384.0)
	else:
		entry.length = clampf(structure_length.value,16.0,96.0)
	commit_edit(previous)

func has_selected_prop() -> bool:
	return selected_prop_index >= 0 and author.has(selected_prop_layer) and selected_prop_index < author[selected_prop_layer].size()

func pick_prop(position: Vector2, erase: bool) -> void:
	selected_prop_index = -1
	var nearest := 14.0/view_scale
	for layer in ["barriers","tires"]:
		for index in range(author[layer].size()):
			var item: Array = author[layer][index]
			var distance := position.distance_to(Vector2(item[0],item[1]))
			if distance < nearest:
				nearest = distance
				selected_prop_layer = layer
				selected_prop_index = index
	if not has_selected_prop():return
	if erase:
		author[selected_prop_layer].remove_at(selected_prop_index)
		selected_prop_index = -1
	elif selected_prop_layer == "barriers":
		var item: Array = author.barriers[selected_prop_index]
		prop_angle.value = rad_to_deg(float(item[2]))
		prop_variant.select(maxi(0,RR_TrackLibrary.BARRIERS.find(item[3] if item.size() > 3 else "red")))
	update_view()

func move_selected_prop(position: Vector2) -> void:
	if not has_selected_prop():return
	var marker: Array = author[selected_prop_layer][selected_prop_index]
	marker[0] = roundf(position.x)
	marker[1] = roundf(position.y)

func apply_prop_style() -> void:
	if not has_selected_prop() or selected_prop_layer != "barriers":
		report.text = "Select a placed barrier first."
		return
	var previous := author.duplicate(true)
	var marker: Array = author.barriers[selected_prop_index]
	author.barriers[selected_prop_index] = [marker[0],marker[1],deg_to_rad(prop_angle.value),RR_TrackLibrary.BARRIERS[prop_variant.selected]]
	commit_edit(previous)

func place_area(first: Vector2i, last: Vector2i) -> void:
	var bounds := Rect2i(Vector2i.ZERO,Vector2i(int(author.size[0]),int(author.size[1])))
	var selection := Rect2i(first.min(last),(last-first).abs()+Vector2i.ONE).intersection(bounds)
	if not selection.has_area():return
	var pixels := Rect2i(selection.position*RR_Track.TILE,selection.size*RR_Track.TILE)
	var area := {"rect":[pixels.position.x,pixels.position.y,pixels.size.x,pixels.size.y]}
	if area_kind.selected == 0:
		if pit_directional.button_pressed:area.heading = deg_to_rad(prop_angle.value)
		author.pits.append(area)
	else:
		area.kind = RR_TrackLibrary.HAZARDS[area_kind.selected-1]
		author.hazards.append(area)

func erase_area(position: Vector2) -> void:
	var layer := "pits" if area_kind.selected == 0 else "hazards"
	for index in range(author[layer].size()-1,-1,-1):
		var area: Dictionary = author[layer][index]
		if layer == "hazards" and area.kind != RR_TrackLibrary.HAZARDS[area_kind.selected-1]:continue
		var box: Array = area.rect
		if Rect2(float(box[0]),float(box[1]),float(box[2]),float(box[3])).has_point(position):
			author[layer].remove_at(index)
			return

func reset_markers() -> void:
	var previous := author.duplicate(true)
	author.manual_gates.clear()
	author.manual_grid.clear()
	commit_edit(previous)

func confirm_clear_layer() -> void:
	var layer := ""
	match tool.selected:
		1,4,7:layer = "paint_cells"
		2:layer = "barriers"
		3:layer = "tires"
		ROAD_BRUSH,ROAD_ERASER:layer = "road_edits"
		AREA_TOOL:layer = "pits" if area_kind.selected == 0 else "hazards"
		STRUCTURE_TOOL:layer = "structures"
		_:report.text = "Select a road, terrain or prop tool first."
	if layer.is_empty():return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Clear layer edits"
	dialog.dialog_text = "Remove the selected layer's edits from this draft?"
	add_child(dialog)
	dialog.confirmed.connect(func():
		var previous := author.duplicate(true)
		author[layer].clear()
		commit_edit(previous)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func sort_gates() -> void:
	author.manual_gates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.fraction < b.fraction)

func is_endpoint(index: int) -> bool:
	var fraction := float(author.manual_gates[index].fraction)
	return is_zero_approx(fraction) or (not author.closed and is_equal_approx(fraction,1.0))

func edit_gate(position: Vector2, erase: bool) -> void:
	active_gate = -1
	if course.is_empty() and author.manual_gates.is_empty():
		return
	if author.manual_gates.is_empty():
		for gate: Dictionary in course.gates:
			author.manual_gates.append({"fraction":float(gate.distance)/float(course.length_px),"width":gate.width})
	var projected := RR_TrackBuilder.nearest_route(author,position)
	var route_length := float(course.get("length_px", 1000.0))
	var nearest := 14.0/view_scale
	for index in range(author.manual_gates.size()):
		var gap := absf(float(author.manual_gates[index].fraction)-float(projected.fraction))*route_length
		if author.closed:
			gap = minf(gap,route_length-gap)
		if gap < nearest:
			nearest = gap
			active_gate = index
	if erase:
		if active_gate >= 0 and not is_endpoint(active_gate):
			author.manual_gates.remove_at(active_gate)
		active_gate = -1
		return
	var width := clampf(gate_width.value,16.0,float(author.road_width))
	if active_gate >= 0:
		author.manual_gates[active_gate].width = width
	elif author.manual_gates.size() < 24:
		author.manual_gates.append({"fraction":clampf(float(projected.fraction),0.001,0.999),"width":width})
		active_gate = author.manual_gates.size()-1

func edit_grid(position: Vector2, erase: bool) -> void:
	var key := str(int(grid_slot.value)-1)
	if erase:
		author.manual_grid.erase(key)
	else:
		var heading := float(RR_TrackBuilder.nearest_route(author,position).heading)+deg_to_rad(grid_angle.value)
		author.manual_grid[key] = {"p":[roundf(position.x),roundf(position.y)],"heading":wrapf(heading,-PI,PI)}

func paint_to(cell: Vector2i) -> void:
	var steps := mini(512,maxi(abs(cell.x-previous_cell.x),abs(cell.y-previous_cell.y)))
	var layer := "road_edits" if tool.selected in [ROAD_BRUSH,ROAD_ERASER] else ("paint_cells" if tool.selected == 1 else "")
	var edits := cell_map(author[layer]) if not layer.is_empty() else {}
	var bounds := Rect2i(Vector2i.ZERO,Vector2i(int(author.size[0]),int(author.size[1])))
	for i in range(steps+1):
		var location := Vector2i(Vector2(previous_cell).lerp(Vector2(cell),float(i)/maxi(1,steps)).round())
		var radius := brush_size.selected if tool.selected in [1,4,ROAD_BRUSH,ROAD_ERASER] else 0
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var address := location+Vector2i(x,y)
				if not bounds.has_point(address):continue
				if layer == "road_edits":edits[address] = tool.selected == ROAD_BRUSH
				elif layer == "paint_cells":edits[address] = RR_TrackLibrary.SURFACES[surface.selected]
				else:paint_cell(address)
	if not layer.is_empty():author[layer] = sorted_cells(edits)
	previous_cell = cell

func paint_cell(cell: Vector2i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= int(author.size[0]) or cell.y >= int(author.size[1]):
		return
	var center := Vector2(cell*RR_Track.TILE)+Vector2.ONE*8
	if tool.selected in [ROAD_BRUSH,ROAD_ERASER]:
		author.road_edits = author.road_edits.filter(func(entry: Array)->bool:return entry[0] != cell.x or entry[1] != cell.y)
		author.road_edits.append([cell.x,cell.y,tool.selected == ROAD_BRUSH])
		return
	if tool.selected in [1,4]:
		author.paint_cells = author.paint_cells.filter(func(entry: Array) -> bool: return entry[0] != cell.x or entry[1] != cell.y)
		if tool.selected == 1:
			author.paint_cells.append([cell.x,cell.y,RR_TrackLibrary.SURFACES[surface.selected]])
	if tool.selected in [2,4]:
		author.barriers = author.barriers.filter(func(entry: Array) -> bool: return Vector2(entry[0],entry[1]).distance_to(center) > 8.0)
		if tool.selected == 2:
			author.barriers.append([center.x,center.y,deg_to_rad(prop_angle.value),RR_TrackLibrary.BARRIERS[prop_variant.selected]])
	if tool.selected in [3,4]:
		author.tires = author.tires.filter(func(entry: Array) -> bool: return RR_Catalog.vec(entry).distance_to(center) > 8.0)
		if tool.selected == 3:
			author.tires.append([center.x,center.y])

func flood_surface(first: Vector2i, last: Vector2i) -> bool:
	var bounds := Rect2i(Vector2i.ZERO,Vector2i(int(author.size[0]),int(author.size[1])))
	if not bounds.has_point(first):
		return false
	var selection := Rect2i(first.min(last),(last-first).abs()+Vector2i.ONE).intersection(bounds)
	if selection.get_area() > 4096:
		report.text = "Select a fill rectangle of at most 4096 tiles."
		return false
	var paint := {}
	for entry: Array in author.paint_cells:
		paint[Vector2i(int(entry[0]),int(entry[1]))] = entry[2]
	var target: Variant = paint.get(first)
	var replacement: String = RR_TrackLibrary.SURFACES[surface.selected]
	if target == replacement:
		return false
	var queue: Array[Vector2i] = [first]
	paint[first] = replacement
	var head := 0
	while head < queue.size():
		for direction: Vector2i in RR_TrackLibrary.CARDINAL:
			var next := queue[head]+direction
			if selection.has_point(next) and paint.get(next) == target:
				paint[next] = replacement
				queue.append(next)
		head += 1
	author.paint_cells = []
	for cell: Vector2i in paint:
		author.paint_cells.append([cell.x,cell.y,paint[cell]])
	return true

func save_course() -> void:
	apply_settings()
	if course.is_empty():
		return
	var result := library.save_course(course,baseline_revision if author.id == baseline_id else "")
	if result.has("error"):
		report.text = str(result.error)
		return
	mark_course_saved(str(result.id))

func export_course() -> void:
	apply_settings()
	if course.is_empty():
		return
	var result := library.export_course(course)
	report.text = str(result.error) if result.has("error") else "Exported " + str(result.path).get_file()

func open_exports_folder() -> void:
	var directory := ProjectSettings.globalize_path(library.export_directory())
	if not DirAccess.dir_exists_absolute(directory):
		report.text = "Export a course to create the exports folder."
		return
	var error := OS.shell_open(directory)
	if error != OK:
		report.text = "Could not open the exports folder. " + directory

func request_save_as() -> void:
	apply_settings()
	var dialog := ConfirmationDialog.new()
	dialog.title = "Save course as"
	dialog.ok_button_text = "Save copy"
	var fields := VBoxContainer.new()
	dialog.add_child(fields)
	var copy_name := LineEdit.new()
	copy_name.placeholder_text = "New course name"
	copy_name.text = title_input.text + " Copy"
	fields.add_child(copy_name)
	var copy_id := LineEdit.new()
	copy_id.placeholder_text = "Unique course ID"
	copy_id.text = id_input.text + "_copy"
	fields.add_child(copy_id)
	dialog.confirmed.connect(func():
		save_as(copy_id.text.strip_edges(),copy_name.text.strip_edges())
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(340,144))
	copy_id.grab_focus()
	copy_id.select_all()

func save_as(id: String, title: String) -> void:
	if not RR_SaveStore.safe_id(id) or library.is_shipped(id) or FileAccess.file_exists(library.directory.path_join(id+".json")):
		report.text = "Enter a new custom course ID."
		return
	var candidate := author.duplicate(true)
	candidate.id = id
	candidate.name = title
	var built := builder.build(candidate)
	if not built.has("course"):
		report.text = str(built.error)
		return
	var result := library.save_course(built.course)
	if result.has("error"):
		report.text = str(result.error)
		return
	var previous := author
	author = candidate
	sync_settings()
	commit_edit(previous)
	mark_course_saved(id)

func mark_course_saved(id: String) -> void:
	baseline_id = id
	baseline_revision = str(library.course(baseline_id).revision)
	clean_author = author.duplicate(true)
	report.text = "Saved %s" % baseline_id
	course_saved.emit(baseline_id)

func test_course() -> void:
	apply_settings()
	if not course.is_empty():
		test_requested.emit(course.duplicate(true))

func confirm_load() -> void:
	confirm_replace(func(): load_requested.emit())

func confirm_replace(next: Callable) -> void:
	apply_settings()
	if author == clean_author:
		next.call()
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Replace editor draft"
	dialog.dialog_text = "Discard unsaved changes to the current editor draft?"
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.hide()
		next.call()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func new_draft() -> void:
	install_draft({"id":"new_course","name":"New Course","size":[100,72],"points":[],"road_width":128,
		"grid_count":8,"closed":true,"surface":"asphalt","ground":"grass","modes":["circuit","time_trial","drift","elimination"],
		"paint_cells":[],"road_edits":[],"barriers":[],"tires":[],"manual_grid":{},"manual_gates":[],"pits":[],"hazards":[],"structures":[],"defaults":{}})

func draft_path(id: String) -> String:
	return library.directory.path_join("drafts").path_join(id+".json")

func save_draft() -> void:
	apply_settings()
	var id: String = author.id
	if not RR_SaveStore.safe_id(id) or id != id.to_lower():
		report.text = "Enter a unique lowercase draft ID before saving."
		return
	var payload := {"schema":1,"author":author,"base_revision":baseline_revision if id == baseline_id else ""}
	var error := RR_SaveStore.write(draft_path(id),payload,valid_draft_payload.bind(id))
	if error == OK:
		clean_author = author.duplicate(true)
		report.text = "Draft saved as %s" % id
	else:
		report.text = "Draft save failed: " + error_string(error)

func request_draft() -> void:
	var drafts := saved_drafts()
	if drafts.is_empty():
		report.text = "No readable saved drafts."
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Saved course drafts"
	dialog.ok_button_text = "Load draft"
	var picker := OptionButton.new()
	picker.custom_minimum_size.x = 300
	for entry in drafts:
		picker.add_item("%s · %s" % [entry.author.name,entry.author.id])
		picker.set_item_metadata(picker.item_count-1,entry.author.id)
	dialog.add_child(picker)
	add_child(dialog)
	dialog.confirmed.connect(func():
		var id: String = picker.get_item_metadata(picker.selected)
		dialog.hide()
		dialog.queue_free()
		load_saved_draft(id))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	picker.grab_focus.call_deferred()

func saved_drafts() -> Array[Dictionary]:
	var directory := draft_path("draft").get_base_dir()
	var entries: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(directory):
		return entries
	var visited := {}
	for filename: String in DirAccess.get_files_at(directory):
		if not (filename.ends_with(".json") or filename.ends_with(".json.bak")):
			continue
		var id := filename.trim_suffix(".bak").trim_suffix(".json")
		if visited.has(id):
			continue
		visited[id] = true
		var entry := read_saved_draft(id)
		if not entry.is_empty():
			entries.append(entry)
	entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.author.name.naturalnocasecmp_to(b.author.name) < 0 if a.author.name != b.author.name else a.author.id < b.author.id)
	return entries

func read_saved_draft(id: String) -> Dictionary:
	if not RR_SaveStore.safe_id(id) or id != id.to_lower():
		return {}
	var saved: Variant = RR_SaveStore.recover(draft_path(id),valid_draft_payload.bind(id))
	return saved if saved is Dictionary else {}

static func valid_draft_payload(data: Variant, id: String) -> bool:
	if not data is Dictionary or data.get("schema") != 1 or not usable_draft(data.get("author")):
		return false
	var revision: Variant = data.get("base_revision","")
	return data.author.id == id and revision is String and (revision.is_empty() or RR_SaveStore.safe_id(revision))

func load_saved_draft(id: String) -> void:
	var saved := read_saved_draft(id)
	if saved.is_empty():
		report.text = "The selected draft could not be loaded."
		return
	confirm_replace(install_draft.bind(saved.author,saved.get("base_revision","")))

func install_draft(draft: Dictionary, saved_base_revision: String = "") -> void:
	author = draft.duplicate(true)
	for key in ["pits","hazards","structures"]:author[key] = author.get(key,[])
	selected_structure = -1
	author.defaults = author.get("defaults",{})
	baseline_id = ""
	baseline_revision = ""
	if not saved_base_revision.is_empty():
		baseline_id = str(author.id)
		baseline_revision = saved_base_revision
	undo_stack.clear()
	redo_stack.clear()
	normalize_layers()
	place_cursor_at_start()
	clean_author = author.duplicate(true)
	sync_settings()
	rebuild()
	fit_course()

static func usable_draft(draft: Variant) -> bool:
	if not draft is Dictionary or not draft.get("id") is String or not draft.get("name") is String or not draft.get("closed") is bool:
		return false
	if not RR_TrackLibrary.number(draft.get("road_width"),48,240) or not RR_TrackLibrary.integer(draft.get("grid_count"),1,16):
		return false
	if not draft.get("size") is Array or draft.size.size() != 2 or not RR_TrackLibrary.integer(draft.size[0],8,256) or not RR_TrackLibrary.integer(draft.size[1],8,256):
		return false
	for key in ["points","paint_cells","barriers","tires","manual_gates"]:
		if not draft.get(key) is Array or draft[key].size() > 65536:
			return false
	for key in ["points","barriers","tires"]:
		var length := 3 if key == "barriers" else 2
		for point in draft[key]:
			if not point is Array or (point.size() != length and not (key == "barriers" and point.size() == 4)) or not point.slice(0,length).all(func(value: Variant) -> bool: return RR_TrackLibrary.number(value,-10000,10000)):
				return false
			if key == "barriers" and point.size() == 4 and point[3] not in RR_TrackLibrary.BARRIERS:return false
	for key in ["pits","hazards"]:
		var areas: Variant = draft.get(key,[])
		if not areas is Array or areas.size() > 32:return false
		for area in areas:
			if not area is Dictionary or not area.get("rect") is Array or area.rect.size() != 4 or not area.rect.all(func(value: Variant)->bool:return RR_TrackLibrary.number(value,0,4096)):
				return false
	var structures: Variant = draft.get("structures",[])
	if not structures is Array or structures.size() > RR_TrackStructures.MAX_STRUCTURES:return false
	for entry in structures:
		if not entry is Dictionary or entry.get("kind") not in RR_TrackStructures.KINDS or not entry.get("p") is Array or entry.p.size() != 2 or not entry.p.all(func(value: Variant)->bool:return RR_TrackLibrary.number(value,0,4096)) or not RR_TrackLibrary.number(entry.get("heading"),-PI-0.01,PI+0.01):
			return false
	if not draft.get("defaults",{}) is Dictionary or draft.get("defaults",{}).get("weather_mode","fixed") not in RR_TrackLibrary.WEATHER_MODES:
		return false
	if not valid_cell_layer(draft.paint_cells,"paint_cells") or not valid_cell_layer(draft.get("road_edits",[]),"road_edits"):
		return false
	for gate in draft.manual_gates:
		if not gate is Dictionary or not gate.has("fraction") or not gate.has("width"):
			return false
	return draft.get("manual_grid") is Dictionary

static func valid_cell_layer(value: Variant, layer: String) -> bool:
	if not value is Array or value.size() > 65536:return false
	for entry in value:
		if not entry is Array or entry.size() != 3 or not RR_TrackLibrary.integer(entry[0],0,255) or not RR_TrackLibrary.integer(entry[1],0,255):
			return false
		if layer == "road_edits" and not entry[2] is bool:return false
		if layer == "paint_cells" and entry[2] not in RR_TrackLibrary.SURFACES:return false
	return true
