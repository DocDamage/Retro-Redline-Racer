extends SceneTree
## Actual shared race session, same movement/collision/AI code as player races. Use --disable-render-loop --fixed-fps 60.
var catalog:=RR_Catalog.new()
var session: RR_RaceSession
var output: Array=[]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if not catalog.load_catalog():quit(1);return
	if not catalog.verify_all().is_empty():printerr("Asset load error");quit(1);return
	var track_ids := ["redline_gp", "copper_rally", "desert_dunes"]
	var library := RR_TrackLibrary.new(catalog)
	var args := OS.get_cmdline_user_args()
	var seeds := [1,2]
	if not args.is_empty():
		if args.size() != 1 or (args[0] not in ["extended","launch_circuits","launch_stages","elevation"] and args[0] not in library.shipped):
			printerr("Supply a shipped track ID, 'extended', 'launch_circuits' or 'launch_stages' after --, or omit it for the core matrix.")
			quit(2)
			return
		var suites := {"extended":["harbor_loop","foundry_ring","switchback_pass","millbrook_mixed","quarry_drift"],
			"launch_circuits":["breakwater","rainmarket","pine_hollows","stonebridge","sunbank","cedar_sprint"],
			"launch_stages":["ash_plain","fen_crossing","ledge_road","boardwalk_sprint"],
			"elevation":["overpass_interchange","canyon_leap"]}
		if suites.has(args[0]):
			track_ids = suites[args[0]].duplicate()
			track_ids += track_ids.map(func(id: String)->String:return id+"_reverse")
			seeds = [1]
		else:track_ids = [args[0]]
	for track_id in track_ids:
		var data: Variant = library.course(track_id)
		if not data is Dictionary:
			printerr("Missing course: ",track_id)
			quit(2)
			return
		var mode := "circuit" if "circuit" in data.modes else ("rally" if "rally" in data.modes else ("drag" if "drag" in data.modes else ""))
		if mode.is_empty():
			printerr("Course has no supported eight-driver rule: ",track_id)
			quit(2)
			return
		for wet in [0.0,1.0]:
			for seed_value in seeds:
				session=RR_RaceSession.new()
				root.add_child(session)
				if not session.setup(catalog,data,{"players":0,"count":8,"mode":mode,"laps":1,"seed":seed_value,"wetness":wet,"max_time":180,"fast_start":true}):quit(1);return
				session.record_replay=false
				session.effects.enabled=false
				var report: Dictionary=await session.completed
				var finished:=0
				var impacts:=0
				var resets:=0
				for row: Dictionary in report.rows:
					finished+=int(row.status=="FINISHED")
					impacts+=int(row.impacts)
					resets+=int(row.resets)
				output.append({"track":track_id,"wetness":wet,"seed":seed_value,"finished":finished,"impacts":impacts,"resets":resets,"time":report.time,"rows":report.rows})
				print("%s wet=%.0f seed=%d: %d/8 finished, %d resets, %d impacts" % [track_id, wet, seed_value, finished, resets, impacts])
				await process_frame
				session.free()
				await process_frame
	var report_name := "ai_matrix" if args.is_empty() else "ai_matrix_" + args[0]
	var err:=RR_SaveStore.write("user://qa/%s.json" % report_name,output)
	var low:=0
	for r: Dictionary in output:
		if int(r.finished)<6:low+=1
	print("AI matrix: ",output.size()," scenarios, ",low," below minimum 6/8 finishers")
	quit(0 if err==OK and low==0 else 1)
