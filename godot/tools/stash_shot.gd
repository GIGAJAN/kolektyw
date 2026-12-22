# Screenshots of the open wardrobe in the cellar (#679; needs a real window, NOT --headless).
#   godot --path godot --resolution 1280x720 -s res://tools/stash_shot.gd -- <out folder> [name ...]
# Names: closed, empty, few, full, selected, sack, unloaded, low, top (see SHOTS). Prints a PERF line for each.
extends SceneTree

const FEW := {"extension_cord": 2, "old_radio": 1, "stone": 3, "medal": 1, "scrap_rod": 1}
const FULL := {"extension_cord": 6, "telephone_cable": 3, "coax_cable": 4, "power_cable_copper": 3, "power_cable_aluminium": 2, "lead_sheathed_cable": 1, "catenary_wire": 2,
	"motor_winding": 3, "traction_motor": 1, "scrap_rod": 9, "scrap_radiator": 2, "scrap_rim": 3, "scrap_beam": 2, "stone": 7, "medal": 2, "wristwatch": 1, "old_coins": 3,
	"silver_spoons": 1, "old_tv": 1, "old_radio": 2, "circuit_board": 8, "military_board": 2, "old_fridge": 1, "relay_silver": 5}
const METALS := {"steel": 14.0, "aluminium": 3.2, "lead": 9.0, "brass": 2.4, "copper_burnt": 6.3, "copper_bright": 2.8, "silver": 0.05, "gold": 0.004, "palladium": 0.002, "platinum": 0.003, "copper_ingot": 6.0}
const BAG := ["old_radio", "extension_cord", "circuit_board", "medal", "telephone_cable", "relay_silver"]
# name -> [things, metals, bag, money, heap to choose ("" = none), where the pointer is on the picture]
const SHOTS := {
	"closed": [{}, {}, [], 0, "", Vector2(0.5, 0.5)],
	"empty": [{}, {}, [], 0, "", Vector2(0.5, 0.5)],
	"few": [FEW, {"copper_burnt": 1.2}, [], 340, "", Vector2(0.47, 0.3)],
	"full": [FULL, METALS, [], 12800, "", Vector2(0.5, 0.5)],
	"selected": [FULL, METALS, [], 12800, "circuit_board", Vector2.ZERO],
	"sack": [FEW, {"copper_burnt": 1.2}, BAG, 340, "bag", Vector2.ZERO],
	"unloaded": [FEW, {"copper_burnt": 1.2}, BAG, 340, "", Vector2(0.5, 0.5)],
	"low": [FULL, METALS, [], 12800, "scrap_radiator", Vector2.ZERO],
	"top": [FULL, METALS, [], 12800, "old_coins", Vector2.ZERO],
}
var _out := ""
var _todo: Array = []
var _scene: Node
var _stash: Node
var _f := 0

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	_out = a.pop_front()
	_todo = a if not a.is_empty() else SHOTS.keys()
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_scene = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_stash = _scene.get_node("Stash")
	var player := _scene.get_node("Player") as Node3D
	player.set_process_input(false)
	player.position = Vector3(1.6, 0, 2.6)
	player.rotation.y = deg_to_rad(-90)

func _process(_d: float) -> bool:
	if _todo.is_empty():
		quit()
		return true
	_f += 1
	var shot: Array = SHOTS[_todo[0]]
	var gs := root.get_node("GameState")
	if _f == 20:
		gs.reset_state()
		for id: String in shot[0]:
			gs.add_item(id, shot[0][id])
		for id: String in shot[1]:
			gs.add_metal(id, shot[1][id])
		gs.state["bag"] = (shot[2] as Array).duplicate()
		gs.state["money"] = shot[3]
		if _todo[0] != "closed":
			_stash.open()
		if _stash.get("view") != null:
			_stash.view.mouse_on = false
	elif _f == 160:
		if _todo[0] == "unloaded":
			_stash.unload()
		if _stash.get("view") != null:
			if shot[4] != "":
				_stash.view.choose(shot[4])
			else:
				_stash.view.look_at_picture(shot[5])
	elif _f == 260:
		print("%s PERF draw_calls=%d primitives=%d objects=%d" % [_todo[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		root.get_texture().get_image().save_png("%s/%s.png" % [_out, _todo[0]])
		_stash.close()
	elif _f == 400:
		_todo.pop_front()
		_f = 0
	return false
