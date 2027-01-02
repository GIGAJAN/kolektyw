# Picture of the travel map with the vehicles to choose from (#1210), needs a real window, NOT --headless:
#   python godot/tools/quiet.py -s res://tools/map_vehicles_shot.gd -- <out.png> [own=lada,uaz] [ride=lada] [place=depot] [minutes=1320] [bag=traction_motor,...] [take=2] [crew=3]
extends SceneTree

var _opt := {"own": "lada,uaz", "ride": "lada", "place": "depot", "minutes": "1320", "bag": "", "take": "0", "crew": "1"}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	for s in a.slice(1):
		_opt[s.get_slice("=", 0)] = s.get_slice("=", 1)
	root.get_node("Menu").queue_free()  # the title would lie over the picture
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["minutes"] = float(_opt["minutes"])
	gs.state["ownedVehicles"] = ["bicycle"] + Array(String(_opt["own"]).split(",", false))
	gs.state["vehicle"] = _opt["ride"]
	gs.state["bag"] = Array(String(_opt["bag"]).split(",", false))
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	if int(_opt["crew"]) > 1:  # a room as the map counts it (#1291): only names on the list, no port and no messages
		var net := root.get_node("Net")
		net.get_node("NetView").send_local = false
		net.online = true
		net.players = {1: {"name": "Janek", "colour_idx": 0}}
		for i in range(1, int(_opt["crew"])):
			net.players[i + 1] = {"name": ["Ola", "Kuba"][i - 1], "colour_idx": i}
		net.room_changed.emit()
	for i in 20:
		await process_frame
	var board := cellar.get_node("MapBoard")
	board.call("open", true)
	for i in 5:
		await process_frame
	board.call("_select", _opt["place"])
	if int(_opt["take"]) > 0:
		await process_frame
		board.call("_take_vehicle", int(_opt["take"]))
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	print("SHOT saved ", a[0])
	quit(0)
