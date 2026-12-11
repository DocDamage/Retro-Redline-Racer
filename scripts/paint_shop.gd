extends RefCounted
class_name RR_PaintShop
## Menu page for free cosmetic customization of any vehicle model. Changes preview live on the
## menu backdrop and are saved per model in RR_Customs.PATH.

var shell: Node
var store: Dictionary = {}
var path := RR_Customs.PATH
var vehicle := ""
var return_page := "quick"
var controls: Dictionary = {}
var title: Label
var summary: Label

func _init(owner: Node, save_path: String = RR_Customs.PATH) -> void:
	shell = owner
	path = save_path
	store = RR_Customs.read_store(path)

func build(panel: VBoxContainer) -> void:
	title = Label.new()
	title.add_theme_font_size_override("font_size",18)
	panel.add_child(title)
	for key: String in RR_Customs.OPTIONS:
		var pick: OptionButton = shell.option(panel,RR_Customs.OPTIONS[key])
		pick.item_selected.connect(func(_index: int): preview_changed())
		controls[key] = pick
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(summary)
	shell.button(panel,"Save appearance",save)
	shell.button(panel,"Reset to factory look",reset)
	shell.button(panel,"Back",func(): shell.show_page(return_page))

func look_for(id: String) -> Dictionary:
	return RR_Customs.normalize(store.get(id,{}))

func open(id: String, back: String) -> void:
	vehicle = id
	return_page = back
	var look := look_for(id)
	for key in controls:
		controls[key].select(int(look[key]))
	title.text = id.replace("_"," ")
	shell.show_page("paint_shop")
	preview_changed()

func current() -> Dictionary:
	var look := {}
	for key in controls:
		look[key] = controls[key].selected
	return RR_Customs.normalize(look)

func preview_changed() -> void:
	summary.text = RR_Customs.describe(current())
	shell.update_menu_backdrop()

func save() -> bool:
	if vehicle.is_empty():
		return false
	var next := store.duplicate(true)
	next[vehicle] = current()
	var error := RR_Customs.write_store(next,path)
	if error != OK:
		shell.status.text = "Appearance could not be saved: " + error_string(error)
		return false
	store = next
	shell.status.text = "Appearance saved for every %s." % vehicle.replace("_"," ")
	return true

func reset() -> void:
	for key in controls:
		controls[key].select(0)
	preview_changed()
