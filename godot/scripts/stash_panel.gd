# The wardrobe ("Szafa") in the cellar (port of src/cellar/stash.js): look at it, press E, and it opens (#679). This file holds
# what the stash DOES: opening, closing, what is stored (things, metal ready to sell, money), and emptying the raid bag into it.
# What you see is stash_cupboard_view.gd (walk-up, torch, captions), stash_cupboard_set.gd (the wardrobe and where things lie),
# stash_cupboard_things.gd (the few models only it has; the rest are the bag's, bag_sack_items.gd).
# The game is paused while open; Esc or E closes (and does not open the pause menu). Baked by tools/bake_place.gd
# (place_setup.json "cellar" -> "stash"); the wardrobe hangs on this node, so it moves with box_centre.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const CupboardSet := preload("res://scripts/stash_cupboard_set.gd")
const CupboardView := preload("res://scripts/stash_cupboard_view.gd")

@export var box_centre := Vector3(3.62, 0.95, 3.3)  # wardrobe at x ~3.72, z ~3.3, front faces -x
@export var box_size := Vector3(0.9, 1.9, 1.1)
@export var max_distance := 2.6

var is_open := false
var cupboard: CupboardSet
var view: CupboardView  # only while you stand at it (and while stepping back)
var _gs: Node
var _cfg: Dictionary

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("stash_view")["STASH_VIEW"]
	var it := InteractableScript.new()
	it.prompt_text = "Zajrzyj do szafy"
	it.max_distance = max_distance
	it.position = box_centre
	it.add_box(box_size)
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)
	cupboard = CupboardSet.new()
	cupboard.position = box_centre + Vector3(_cfg["origin"][0], _cfg["origin"][1], _cfg["origin"][2])
	cupboard.rotation_degrees.y = float(_cfg["yaw"])
	add_child(cupboard)
	cupboard.setup(_cfg)
	var old := get_parent().get_node_or_null(String(_cfg["hide"])) as Node3D
	if old != null:
		old.visible = false  # the plain wardrobe baked into the place; its collider stays

func _input(event: InputEvent) -> void:
	if not is_open or (event is InputEventKey and (event as InputEventKey).echo and not event.is_action("ui_down") and not event.is_action("ui_up")):
		return
	var esc := event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE
	if esc or event.is_action_pressed("interact"):
		close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
	elif view.handle(event):
		get_viewport().set_input_as_handled()

func open() -> void:
	if is_open:
		return
	if view != null:  # still stepping back from last time
		view.walk.leave(true)
	is_open = true
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # the torch is the cursor
	view = CupboardView.new()
	view.setup(cupboard, _cfg)
	view.unload.connect(unload)
	view.done.connect(_stepped_back)
	add_child(view)
	_fill(false)

# The game goes on at once; the view steps back and the doors shut behind it.
func close() -> void:
	if not is_open:
		return
	is_open = false
	view.leave()
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _stepped_back() -> void:
	view.queue_free()
	view = null

func _exit_tree() -> void:
	if is_open:
		close()

func unload() -> void:
	Proc.unload_bag(_gs)
	_gs.save_game()
	if is_open:
		_fill(true)

# ---- what is stored ----

# One entry per stored kind: {id, layer: "thing" | "metal", name, count, kg}.
func stored() -> Array:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var metals: Dictionary = GameData.load_data("metals")["METALS"]
	var out := []
	for e in _gs.state["inventory"]:
		var id := String(e["item"])
		out.append({"id": id, "layer": "thing", "name": items[id]["name"], "count": int(e["count"]), "kg": float(items[id]["weightKg"]) * int(e["count"])})
	for id: String in _gs.state["metals"]:
		out.append({"id": id, "layer": "metal", "name": metals[id]["name"], "count": 1, "kg": float(_gs.state["metals"][id])})
	return out

func _fill(fall: bool) -> void:
	var list := stored()
	var bag: Array = _gs.state["bag"]
	cupboard.fill(list, float(_gs.state["money"]), bag, clampf(_gs.bag_weight() / _gs.bag_capacity(), 0.0, 1.0), fall)
	var texts := {"money": ["Pieniądze", Proc.rub_text(float(_gs.state["money"]))],
		"bag": ["Torba", "%s kg do rozpakowania\nKlik albo Enter: wysyp na półki" % Proc.kg_text(_gs.bag_weight(), 0.1)]}
	var metal_kg := 0.0
	for e: Dictionary in list:
		if e["layer"] == "metal":
			metal_kg += e["kg"]
			texts[e["id"]] = [e["name"], "%s kg · metal do sprzedania" % Proc.kg_text(e["kg"])]
		else:
			texts[e["id"]] = [e["name"], "%d szt. · %s kg" % [e["count"], Proc.kg_text(e["kg"])]]
	var rest := "Szafa jest pusta." if list.is_empty() else "Poświeć na rzecz, żeby zobaczyć, co to."
	if not bag.is_empty():
		rest = "Torba stoi obok: %s kg do rozpakowania." % Proc.kg_text(_gs.bag_weight(), 0.1)
	view.show_things(texts, ["", rest], "Rzeczy: %s kg\nMetal: %s kg" % [Proc.kg_text(Proc.stash_weight(_gs)), Proc.kg_text(metal_kg)])

# The same as text, as stash.js overview(): money, pieces with weights, metal to sell. (For the tests.)
func overview_lines() -> Array:
	var lines: Array = ["Pieniądze: " + Proc.rub_text(float(_gs.state["money"])), "", "Rzeczy (%s kg):" % Proc.kg_text(Proc.stash_weight(_gs))]
	var list := stored()
	var things := list.filter(func(e: Dictionary) -> bool: return e["layer"] == "thing")
	var metal := list.filter(func(e: Dictionary) -> bool: return e["layer"] == "metal")
	if things.is_empty():
		lines.append("  (pusto)")
	for e: Dictionary in things:
		lines.append("  %d× %s · %s kg" % [e["count"], e["name"], Proc.kg_text(e["kg"])])
	lines.append_array(["", "Metal do sprzedania:"])
	if metal.is_empty():
		lines.append("  (brak)")
	for e: Dictionary in metal:
		lines.append("  %s kg %s" % [Proc.kg_text(e["kg"]), e["name"]])
	return lines
