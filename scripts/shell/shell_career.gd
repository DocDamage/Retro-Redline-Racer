extends "res://scripts/shell/shell_menus.gd"

## Shell layer 5: career screens: garage, dealership, events and licenses, championship.

func build_career() -> void:
	career_summary=Label.new()
	career_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	career_rows.add_child(career_summary)
	if not career_available:
		career_summary.text=career.last_error
		return
	var garage := new_page("garage","Garage")
	label_for(garage,"Free starter")
	starter_pick=option(garage,RR_Career.STARTERS)
	button(garage,"Choose starter",choose_starter)
	label_for(garage,"Owned vehicles")
	garage_pick=option(garage,[])
	garage_pick.item_selected.connect(func(i:int):
		career.select_instance(str(garage_pick.get_item_metadata(i)))
		refresh_garage()
		update_menu_backdrop())
	label_for(garage,"Owned vehicle livery")
	garage_livery=option(garage,[])
	garage_livery.item_selected.connect(func(_index: int):
		if career.set_livery(str(career.profile.active),selected(garage_livery)):
			update_menu_backdrop()
		else:status.text = "That livery could not be saved.")
	button(garage,"Test drive active vehicle",test_owned_vehicle)
	button(garage,"Customize appearance",func():
		var active: Dictionary = career.profile.owned.get(career.profile.active,{})
		if active.is_empty():status.text = "Choose a starter or an owned vehicle first."
		else:paint_shop.open(str(active.vehicle),"garage"))
	part_pick=option(garage,[])
	for part_id: String in RR_Career.PARTS:
		part_pick.add_item(RR_Career.part_caption(part_id))
		part_pick.set_item_metadata(part_pick.item_count-1,part_id)
	button(garage,"Purchase / equip part",buy_part)
	button(garage,"Remove selected part",func():
		if career.unequip(str(career.profile.active),selected(part_pick)):status.text = "Part removed. It remains in inventory."
		else:status.text = "That part is not installed on this vehicle.")
	add_tuning_sliders(garage,garage_tune)
	button(garage,"Apply garage tuning",func():
		if career.tune(str(career.profile.active),read_tuning(garage_tune)):status.text = "Tuning saved."
		else:status.text = "Select an owned vehicle first.")
	preset_pick=option(garage,["Circuit","Rally","Drift","Drag"])
	button(garage,"Save tuning preset",save_preset)
	button(garage,"Apply tuning preset",apply_preset)
	button(garage,"Compare with Quick Race vehicle",compare_vehicles)
	var dealer := new_page("dealer","Dealership")
	dealer_pack = make_pack_filter(dealer,true)
	dealer_pack.item_selected.connect(func(_index: int):refresh_dealer())
	dealer_search = LineEdit.new()
	dealer_search.placeholder_text = "Search vehicle or brand"
	dealer.add_child(dealer_search)
	dealer_search.text_changed.connect(func(_query: String):refresh_dealer())
	dealer_class = option(dealer,["All classes","D","C","B","A","S"])
	dealer_class.item_selected.connect(func(_index: int):refresh_dealer())
	dealer_specialty = option(dealer,["All specialties"]+RR_VehicleProfile.SPECIALTIES.values().map(func(info: Dictionary) -> String: return str(info.label)))
	dealer_specialty.item_selected.connect(func(_index: int):refresh_dealer())
	used_toggle=check(dealer,"Used stock",false)
	used_toggle.toggled.connect(func(_value: bool):refresh_dealer())
	dealer_affordable=check(dealer,"Within budget",false)
	dealer_affordable.toggled.connect(func(_value: bool):refresh_dealer())
	dealer_pick=option(dealer,[])
	dealer_pick.item_selected.connect(func(_index: int):show_dealer())
	dealer_buy_button = button(dealer,"Buy selected vehicle",buy_selected)
	dealer_test_button = button(dealer,"Test drive selected vehicle",test_dealer_vehicle)
	var events := new_page("events","Events and licenses")
	story_label = Label.new()
	story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	events.add_child(story_label)
	selected_event=option(events,RR_Career.EVENTS.map(func(e:Dictionary)->String:return e.name))
	event_details = Label.new()
	event_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	events.add_child(event_details)
	selected_event.item_selected.connect(func(_index: int):refresh_event_details())
	button(events,"Enter selected event",enter_event)
	for license_id: String in RR_Career.LICENSE_TESTS:
		var challenge: Dictionary = RR_Career.LICENSE_TESTS[license_id]
		button(events,str(challenge.name),func():enter_license(license_id))
		label_for(events,"Gold %.1fs · Silver %.1fs · Bronze %.1fs" % challenge.medals)
	var championship := new_page("championship","Championship")
	button(championship,"Start Redline Cup",start_stock_championship)
	championship_input=LineEdit.new()
	championship_input.placeholder_text="Comma-separated closed track IDs"
	championship_input.text="redline_gp,copper_rally,desert_dunes"
	championship.add_child(championship_input)
	button(championship,"Create custom championship",create_championship)
	button(championship,"Continue championship",enter_championship)
	button(championship,"Show standings",show_history)
	refresh_garage()

func refresh_garage() -> void:
	if garage_pick==null:return
	garage_pick.clear()
	for id in career.profile.owned:
		var d: Dictionary=career.profile.owned[id]
		var s:=career.effective(id)
		garage_pick.add_item("%s · %s %d"%[str(d.vehicle).replace("_"," "),RR_Benchmarks.class_name_for(int(s.rating)),int(s.rating)])
		var i:=garage_pick.item_count-1
		garage_pick.set_item_metadata(i,id)
		if id==career.profile.active:garage_pick.select(i)
	career_summary.text="%d credits · %d owned · %d wins"%[career.profile.credits,career.profile.owned.size(),career.profile.stats.wins]
	refresh_story()
	starter_pick.disabled = not career.profile.owned.is_empty()
	garage_livery.clear()
	var active: Dictionary = career.profile.owned.get(career.profile.active,{})
	if not active.is_empty():
		var definition := assets.definition(str(active.vehicle))
		var keys: Array = definition.liveries.keys()
		keys.sort()
		for key: String in keys:garage_livery.add_item(key)
		garage_livery.select(keys.find(active.livery))
		for key in garage_tune:garage_tune[key].value = active.tuning[key]

func test_owned_vehicle() -> void:
	var id := str(career.profile.active)
	var active: Dictionary = career.profile.owned.get(id,{})
	if active.is_empty():
		status.text = "Choose a starter or an owned vehicle first."
		return
	launch_practice("garage",str(active.vehicle),str(active.livery),career.effective(id),float(active.condition))

func test_dealer_vehicle() -> void:
	if dealer_pick.selected < 0:return
	var item: Dictionary = dealer_pick.get_item_metadata(dealer_pick.selected)
	launch_practice("dealer",str(item.vehicle),"default",assets.definition(str(item.vehicle)).stats,0.85 if item.used else 1.0)

## Labels each event with its chapter and a win mark, and points at the next main event.
func refresh_story(select_next: bool = false) -> void:
	if story_label == null or selected_event == null:return
	story_label.text = career.story_line()
	for i in range(RR_Career.EVENTS.size()):
		var event: Dictionary = RR_Career.EVENTS[i]
		var chapter := RR_Career.chapter_of(str(event.id))
		var tag := "Ch %d" % chapter if chapter > 0 else "Side"
		selected_event.set_item_text(i,"%s · %s%s" % [tag,event.name," · won" if career.won_event(str(event.id)) else ""])
	if not select_next:return
	var next := str(career.story().next)
	for i in range(RR_Career.EVENTS.size()):
		if RR_Career.EVENTS[i].id == next:
			selected_event.select(i)
			refresh_event_details()
			break

func refresh_event_details() -> void:
	if event_details == null or selected_event.selected < 0:
		return
	var event: Dictionary = RR_Career.EVENTS[selected_event.selected]
	var length := "%d laps" % event.laps if event.mode == "circuit" else "Point-to-point"
	if event.mode == "drift":
		length = "%d s drift trial" % event.max_time
	var lines: PackedStringArray = [track_library.display_name(event.track)+" · "+length,
		"%d credits for first place" % event.reward]
	if event.has("min_score"):
		lines.append("%d points required for a payout" % event.min_score)
	if event.get("class","*") != "*":
		lines.append("Class "+str(event["class"]))
	if event.has("family"):
		lines.append("Vehicle family · "+str(event.family).capitalize())
	if event.has("vehicles"):
		lines.append(" / ".join(event.vehicles.map(func(id: String) -> String: return id.replace("_"," "))))
	if not str(event.license).is_empty():
		lines.append("License · "+str(event.license).replace("_"," "))
	var issue := career.event_entry_issue(event,str(career.profile.active))
	lines.append("Eligible to enter" if issue.is_empty() else issue)
	event_details.text = "\n".join(lines)

func enter_event() -> void:
	var event: Dictionary=RR_Career.EVENTS[selected_event.selected]
	var id:=str(career.profile.active)
	var issue := career.event_entry_issue(event,id)
	if not issue.is_empty():
		status.text="Not eligible · " + issue
		return
	var d: Dictionary=career.profile.owned[id]
	var config := {"weather_mode":event.get("weather_mode","fixed"),"wetness":float(event.get("wetness",0.0)),"context":"career","event":event,"instance":id,"track":event.track,"mode":event.mode,"laps":event.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(id)],"spec_race":event.get("spec_race",false),"eligible_vehicles":eligible_rivals(event),"condition":d.condition,"opponents":[event.rival] if event.has("rival") else [],"count":2 if event.has("rival") else 8,"max_time":900 if event.laps>6 else 360}
	if event.has("max_time"):
		config.max_time = event.max_time
	if event.has("mood"):
		config.mood = event.mood
	launch(config)

func championship_rivals() -> Array:
	return RR_AIDriver.RIVALS.map(func(rival: Dictionary) -> String: return rival.name)

func refresh_achievements() -> void:
	var profile := career.profile
	var stats: Dictionary = profile.stats
	career_statistics.text = "%d races · %d wins · %.1f km\n%d vehicles · %d licenses" % [
		stats.races,stats.wins,float(stats.distance_m)/1000.0,profile.owned.size(),profile.licenses.size()]
	for id in RR_Career.ACHIEVEMENTS:
		var description: Array = RR_Career.ACHIEVEMENTS[id]
		var state := "Earned" if id in profile.achievements else "Locked"
		if id in RR_Career.COLLECTIONS and id not in profile.achievements:
			var progress := RR_Career.collection_progress(profile,id)
			state = "%d / %d" % [mini(int(progress[0]),int(progress[1])),int(progress[1])]
		achievement_rows[id].text = "%s · %s\n%s" % [description[0],state,description[1]]

func start_stock_championship() -> void:
	if career.profile.owned.is_empty():
		status.text = "Choose a starter before entering the Redline Cup."
		return
	var cup: Dictionary = career.profile.championship
	if not cup.is_empty() and int(cup.round) < cup.rounds.size():
		status.text = "Continue the active championship to finish it."
		return
	if career.create_championship("Redline Cup",RR_Career.STOCK_CUP,championship_rivals()):
		enter_championship()
	else:
		status.text = "Could not save the Redline Cup."

func create_championship() -> void:
	var rounds: Array=[]
	for key in championship_input.text.split(",",false):
		var track_id:=key.strip_edges()
		if not RR_SaveStore.safe_id(track_id):status.text="Invalid track ID";return
		var d: Variant=track_library.course(track_id)
		if not d is Dictionary or not d.get("modes",[]).has("circuit"):status.text="Track is not circuit compatible: "+track_id;return
		rounds.append({"track":track_id,"laps":3})
	if career.create_championship("Custom cup",rounds,championship_rivals()):
		refresh_garage()
	else:status.text="Invalid championship configuration"

func enter_championship() -> void:
	var c: Dictionary=career.profile.championship
	if c.is_empty() or int(c.round)>=c.rounds.size() or not career.profile.owned.has(career.profile.active):
		status.text="No pending championship round or no vehicle."
		return
	var r: Dictionary=c.rounds[int(c.round)]
	var d: Dictionary=career.profile.owned[career.profile.active]
	launch({"context":"championship","round":c.round,"track":r.track,"mode":"circuit","laps":r.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(career.profile.active)],"opponents":c.opponents,"count":mini(8,c.opponents.size()+1)})

func show_history() -> void:
	var lines: Array[String]=[]
	for r: Dictionary in career.profile.history.slice(maxi(0,career.profile.history.size()-10)):
		lines.append("%s | %s | P%d | +%d"%[r.event,r.vehicle,r.place,r.payout])
	status.text="Recent races\n"+"\n".join(lines)
	var owned: Dictionary = career.profile.owned.get(career.profile.active,{})
	if not owned.is_empty():
		status.text += "\n\n%s mastery · %d races · %d wins · %.1f km · %.0f%% condition" % [owned.vehicle, owned.races, owned.wins, float(owned.distance_m)/1000.0, float(owned.condition)*100.0]
	if not career.profile.championship.is_empty():
		status.text += "\n\n" + championship_table(str(career.profile.championship.name))

func championship_table(title: String) -> String:
	var lines: PackedStringArray = [title]
	var place := 0
	for row: Dictionary in career.championship_standings():
		place += 1
		lines.append("%d. %s · %d pts · %d wins" % [place, row.name, row.points, row.wins])
	return "\n".join(lines)

func compare_vehicles() -> void:
	var quick := assets.definition(selected(car_pick))
	if quick.is_empty():
		status.text = "Choose a Quick Race vehicle to compare."
		return
	var a:=RR_Benchmarks.measure(quick.stats)
	var b:=career.effective(career.profile.active)
	if b.is_empty():return
	var m:=RR_Benchmarks.measure(b)
	status.text="Quick Race · PR %d\n%.1f km/h · stop %.1f m\n\nGarage · PR %d\n%.1f km/h · stop %.1f m"%[RR_Benchmarks.performance_rating(a),a.peak_kmh,a.brake_distance_m,b.rating,m.peak_kmh,m.brake_distance_m]

func choose_starter() -> void:
	if career.choose_starter(selected(starter_pick)):
		refresh_garage()
		status.text = "Starter added to your garage."
	else:
		status.text="Starter unavailable or already selected."

func buy_selected() -> void:
	var vehicle := "" if dealer_pick.selected < 0 else str(dealer_pick.get_item_metadata(dealer_pick.selected).vehicle)
	if not vehicle.is_empty() and career.buy_vehicle(vehicle,used_toggle.button_pressed):
		refresh_garage()
		refresh_dealer()
		status.text += "\n%s added to your garage." % vehicle.replace("_"," ")
	else:
		status.text="Vehicle purchase rejected. Check funds."

func buy_part() -> void:
	if career.buy_equip(career.profile.active,selected(part_pick)):
		refresh_garage()
	else:
		status.text="Part incompatible or insufficient funds."

func save_preset() -> void:
	var values := read_tuning(garage_tune)
	if career.tune(career.profile.active,values,selected(preset_pick)):
		refresh_garage()

func apply_preset() -> void:
	if career.apply_preset(career.profile.active,selected(preset_pick)):
		refresh_garage()

func enter_license(id: String) -> void:
	if not career.can_enter_license(id):
		status.text="National D required."
		return
	var challenge: Dictionary = RR_Career.LICENSE_TESTS[id]
	var config := {"context":"license","license":id,"track":challenge.track,"mode":challenge.mode,"laps":1,"count":1,
		"vehicle_ids":[challenge.vehicle],"liveries":["default"],"wetness":challenge.wetness,"max_time":float(challenge.medals[2])+25.0,
		"manual":false,"absolute_mode":false,"abs":true,"tcs":true,"damage":true,"steering_assist":false,"launch_control":false}
	if challenge.has("stop_box"):config.stop_box = challenge.stop_box
	launch(config)

func eligible_rivals(event: Dictionary) -> Array:
	var out:=[]
	for id: String in assets.ids():
		var d:=assets.definition(id)
		var rating := 0 if event.get("class","*") == "*" else RR_Benchmarks.build_rating(d.stats)
		if RR_Career.matches_event(event,id,d,rating):out.append(id)
	return out

func show_dealer() -> void:
	var has_offer := dealer_pick.selected >= 0
	dealer_test_button.disabled = not has_offer
	dealer_buy_button.disabled = true
	if not has_offer:
		status.text = "No vehicles match your filters."
		update_menu_backdrop()
		return
	var item: Dictionary = dealer_pick.get_item_metadata(dealer_pick.selected)
	dealer_buy_button.disabled = item.price > career.profile.credits
	status.text="%s · Class %s · PR %d\n%d credits · %d available\n%s"%[item.brand,item["class"],item.rating,item.price,career.profile.credits,RR_VehicleProfile.spec_sheet(assets.definition(str(item.vehicle)))]
	if item.used:status.text += "\n18,000 km · 85% condition"
	update_menu_backdrop()

func refresh_dealer() -> void:
	if dealer_pick == null:return
	var previous := "" if dealer_pick.selected < 0 else str(dealer_pick.get_item_metadata(dealer_pick.selected).vehicle)
	dealer_pick.clear()
	var index := 0
	var entries := career.dealer(used_toggle.button_pressed)
	var pack := selected(dealer_pack)
	var class_filter := dealer_class.get_item_text(dealer_class.selected)
	var query := dealer_search.text.replace("_"," ").strip_edges().to_lower()
	entries.sort_custom(func(a: Dictionary,b: Dictionary)->bool:return a.price < b.price if a.price != b.price else a.vehicle < b.vehicle)
	for item: Dictionary in entries:
		if not in_pack(str(item.vehicle),pack,query):
			continue
		if dealer_class.selected > 0 and item["class"] != class_filter:
			continue
		if dealer_specialty.selected > 0 and item.specialty != RR_VehicleProfile.SPECIALTIES.keys()[dealer_specialty.selected-1]:
			continue
		if dealer_affordable.button_pressed and item.price > career.profile.credits:
			continue
		var name := str(item.vehicle).replace("_"," ")
		if not query.is_empty() and query not in name.to_lower() and query not in str(item.brand).to_lower():
			continue
		dealer_pick.add_item("%s · %s %s · %s · %d cr" % [name,item["class"],item.tier_label,item.specialty_label,item.price])
		var position := dealer_pick.item_count-1
		dealer_pick.set_item_metadata(position,item)
		if previous == item.vehicle:index = position
	dealer_pick.disabled = dealer_pick.item_count == 0
	dealer_pick.select(index if dealer_pick.item_count > 0 else -1)
	show_dealer()

func simulate_economy() -> void:
	var report:=RR_Economy.simulate(assets,50)
	status.text=JSON.stringify(report,"  ")
