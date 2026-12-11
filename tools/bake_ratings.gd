extends SceneTree
## Measures every stock vehicle with the real simulation and writes data/vehicle_ratings.json.
## Run: godot --headless --path . --script res://tools/bake_ratings.gd

func _initialize() -> void:
	var catalog := RR_Catalog.new()
	if not catalog.load_catalog():
		quit(1)
		return
	RR_Benchmarks.baked_loaded = true
	RR_Benchmarks.baked = {}
	var ratings := {}
	var vehicles := {}
	var grid := {}
	for id: String in catalog.ids():
		var definition := catalog.definition(id)
		var key := RR_Benchmarks.rating_key(definition.stats)
		if not ratings.has(key):
			ratings[key] = RR_Benchmarks.performance_rating(RR_Benchmarks.measure(definition.stats))
		var rating: int = ratings[key]
		var measured_class := RR_Benchmarks.class_name_for(rating)
		vehicles[id] = {"rating":rating,"class":measured_class}
		var row := "%s -> %s" % [definition.get("tier","?"),measured_class]
		grid[row] = int(grid.get(row,0))+1
	var file := FileAccess.open("res://data/vehicle_ratings.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"ratings":ratings,"vehicles":vehicles},"\t",true))
	file.close()
	var rows := grid.keys()
	rows.sort()
	for row in rows:
		print(row,": ",grid[row])
	print("Baked ",ratings.size()," ratings for ",vehicles.size()," vehicles")
	quit(0)
