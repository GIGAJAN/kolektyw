# Headless test of vehicles (vehicle_logic.gd, garage_panel.gd, save_state.gd bag_capacity): the bicycle locks the far pins,
# buying a Lada unlocks them and raises the bag limit, too little money refuses, a heavier bag after a switch leaves overflow behind.
# The garage yard (#687, garage_yard_view.gd): one vehicle for each in the data, mouse and keys do exactly what buy() / select() do,
# how a vehicle stands matches the rules, nothing is left of the old panel, E and Esc leave, the baked pictures are fresh.
#   godot --headless --path godot -s res://test/vehicles_test.gd
# Prints "VEHICLES OK" (exit 0) or "VEHICLES FAIL: <reason>" (exit 1).
extends SceneTree

const V := preload("res://scripts/vehicle_logic.gd")
const GarageScript := preload("res://scripts/garage_panel.gd")
const YardView := preload("res://scripts/garage_yard_view.gd")
const Art := preload("res://scripts/garage_yard_art.gd")

var _panel: Node
var _done := false

func _initialize() -> void:
	if _run():
		return

func _run() -> bool:
	DirAccess.remove_absolute("user://save.json")
	var gs := root.get_node("GameState")
	gs.reset_state()
	var places: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/travel_places.json"))["places"]
	var by := {}
	for p in places:
		by[String(p["id"])] = p
	if V.access_of(gs, by["phoneExchange"])["locked"] != true or V.access_of(gs, by["radarBase"])["locked"] != true:
		return _fail("bicycle should lock the phone exchange and radar base")
	if V.access_of(gs, by["kolkhoz"])["locked"] or V.access_of(gs, by["depot"])["locked"]:
		return _fail("bicycle should open tier 1 and the depot")
	if String(V.access_of(gs, by["phoneExchange"])["need"]) != "Łada 2105":
		return _fail("need text wrong: %s" % V.access_of(gs, by["phoneExchange"])["need"])
	if absf(gs.bag_capacity() - 20.0) > 0.01:
		return _fail("bicycle capacity %s" % gs.bag_capacity())
	gs.state["money"] = 1999
	var r: Dictionary = V.buy(gs, "lada")
	if r["ok"] or String(gs.state["vehicle"]) != "bicycle" or int(gs.state["money"]) != 1999:
		return _fail("buying without enough money should refuse and change nothing")
	gs.state["money"] = 2500
	r = V.buy(gs, "lada")
	if not r["ok"] or int(gs.state["money"]) != 500 or String(gs.state["vehicle"]) != "lada":
		return _fail("buying the Lada failed: %s" % r)
	if V.access_of(gs, by["phoneExchange"])["locked"] or not V.access_of(gs, by["radarBase"])["locked"]:
		return _fail("Lada should open tier 2 but not the radar base (tier 4)")
	if absf(gs.bag_capacity() - 40.0) > 0.01:
		return _fail("Lada capacity %s, want 40" % gs.bag_capacity())
	if V.buy(gs, "lada")["ok"]:
		return _fail("buying twice should refuse")
	# 35 kg in the bag (three 10 kg pieces... use whatever heavy item exists), then back to the bicycle: overflow stays behind.
	var items: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")))["ITEMS"]
	var heavy := ""
	for id in items:
		var w := float(items[id]["weightKg"])
		if w >= 5.0 and w <= 10.0:
			heavy = String(id)
			break
	if heavy == "":
		return _fail("no 5-10 kg item to test with")
	while gs.bag_weight() + float(items[heavy]["weightKg"]) <= 39.0:
		gs.bag_add(heavy)
	var before: int = (gs.state["bag"] as Array).size()
	var note: String = V.select(gs, "bicycle")
	if note == "" or not note.begins_with("Nie zmieści się"):
		return _fail("no overflow note when going back to the bicycle: '%s'" % note)
	if gs.bag_weight() > 20.0 + 1e-6 or (gs.state["bag"] as Array).size() >= before or gs.count_item(heavy) == 0:
		return _fail("overflow was not left behind in the cellar")
	_panel = GarageScript.new()
	root.add_child(_panel)  # its _ready runs next frame, so the panel part is in _process
	return false

func _process(_delta: float) -> bool:
	if _panel == null or _done:
		return false
	_done = true
	var gs := root.get_node("GameState")
	_panel.open()
	if not _panel.is_open:
		return _fail("garage panel did not open")
	gs.state["money"] = 9000
	if not _panel.buy("uaz") or absf(gs.bag_capacity() - 70.0) > 0.01:
		return _fail("buying the UAZ through the panel failed")
	_panel.close()
	for part: Callable in [_yard_part, _keys_part, _leave_part, _baked_part]:
		var why: String = part.call(gs)
		if why != "":
			return _fail(why)
	DirAccess.remove_absolute("user://save.json")
	print("VEHICLES OK")
	quit(0)
	return true

func _fail(reason: String) -> bool:
	print("VEHICLES FAIL: ", reason)
	quit(1)
	return true

# ---- the garage yard: every part returns what is wrong, "" = fine ----

func _fresh(gs: Node, money: int) -> void:
	if _panel.is_open:
		_panel.close()
	gs.reset_state()
	gs.state["money"] = money
	_panel.open()

# The yard shows what the rules say.
func _same(gs: Node) -> String:
	var v = _panel.view
	v.finish()
	for id: String in V.order():
		var want := YardView.Stand.TOO_DEAR
		if V.current_id(gs) == id:
			want = YardView.Stand.IN_USE
		elif V.owns(gs, id):
			want = YardView.Stand.MINE
		elif int(gs.state["money"]) >= int(V.vehicles()[id]["price"]):
			want = YardView.Stand.FOR_SALE
		var b: Dictionary = v._set.bits[id]
		if v.stands[id] != want or not v._set.rides[id].transform.is_equal_approx(v._pose(id)):
			return "%s stands as %d, the rules say %d" % [id, v.stands[id], want]
		if b["owned"].visible != (want >= YardView.Stand.MINE) or b["current"].visible != (want == YardView.Stand.IN_USE) or b["chain"].visible != (want == YardView.Stand.TOO_DEAR):
			return "%s (%d) has the wrong things on it" % [id, want]
		if b["card"] != null and b["card"].visible != (want == YardView.Stand.FOR_SALE):
			return "%s (%d): price card shown %s" % [id, want, b["card"].visible]
		if v.written[id] != int(V.vehicles()[id]["price"]):
			return "%s is written up for %d" % [id, v.written[id]]
	if absf(v._set.lamp_x() - v._set.rides[V.current_id(gs)].position.x) > 0.01:
		return "the bulb does not hang over the vehicle in use"
	return ""

func _click(id: String) -> String:
	var v = _panel.view
	v.finish()
	var p: Vector2 = v.on_picture(id) / Vector2(v.vp.size) * v.size
	var move := InputEventMouseMotion.new()
	move.position = p
	root.push_input(move, true)
	if v.focused != id:
		return "the mouse on %s selects '%s'" % [id, v.focused]
	var click := InputEventMouseButton.new()
	click.position = p
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	return ""

func _yard_part(gs: Node) -> String:
	_fresh(gs, 1999)
	var v = _panel.view
	var have: Array = v.ids()
	have.sort()
	var want: Array = V.order()
	want.sort()
	if have != want:
		return "vehicles in the yard %s, in the data %s" % [have, want]
	for kind in ["VBoxContainer", "HBoxContainer", "Button", "PanelContainer"]:
		if not _panel.find_children("*", kind, true, false).is_empty():
			return "a %s of the old panel is still there" % kind
	# Too dear: a click changes nothing. Then the same clicks with money, against what the logic alone does.
	for id: String in ["lada", "uaz"]:
		var why := _click(id)
		if why != "" or int(gs.state["money"]) != 1999 or V.owns(gs, id) or V.current_id(gs) != "bicycle":
			return "a click on the %s you cannot afford: %s, money %s" % [id, why, gs.state["money"]]
	for step: Array in [["lada", 10500 - 2000], ["uaz", 500], ["bicycle", 500], ["lada", 500], ["lada", 500]]:
		if step[0] == "lada" and not V.owns(gs, "lada"):
			_fresh(gs, 10500)
			if _same(gs) != "":
				return _same(gs)
		var why := _click(step[0])
		if why == "":
			why = _same(gs)
		if why != "" or int(gs.state["money"]) != step[1] or V.current_id(gs) != step[0]:
			return "click on %s: money %s (want %d), you ride %s. %s" % [step[0], gs.state["money"], step[1], V.current_id(gs), why]
	if (gs.state["ownedVehicles"] as Array).count("lada") != 1:
		return "owned after the clicks: %s" % [gs.state["ownedVehicles"]]
	return ""

func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	root.push_input(e, true)

func _keys_part(gs: Node) -> String:
	_fresh(gs, 2500)
	for i in 6:
		if _panel.view.focused == "lada":
			break
		_key(KEY_RIGHT, true)
		_key(KEY_RIGHT, false)
	if _panel.view.focused != "lada":
		return "the arrows never reach the Lada (at '%s')" % _panel.view.focused
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	if int(gs.state["money"]) != 500 or V.current_id(gs) != "lada":
		return "Enter on the Lada: money %s, you ride %s" % [gs.state["money"], V.current_id(gs)]
	if not _panel.view._labels[0].text.begins_with("Kupiono"):
		return "after buying the caption says '%s'" % _panel.view._labels[0].text
	return _same(gs)

func _leave_part(_gs: Node) -> String:
	for k: Key in [KEY_E, KEY_ESCAPE]:
		if not _panel.is_open:
			_panel.open()
		for down: bool in [true, false]:
			_key(k, down)
		if _panel.is_open or paused:
			return "%s did not close the garage" % OS.get_keycode_string(k)
	return ""

func _baked_part(_gs: Node) -> String:
	for n: String in Art.NAMES:
		var fresh: Image = Art.paint(n)
		var baked: Image = YardView.picture(Art.DIR + n + ".png")
		baked.convert(Image.FORMAT_RGBA8)
		if fresh.get_size() != baked.get_size():
			return "%s.png has another size: run tools/bake_garage_yard.gd" % n
		var a := fresh.get_data()
		var b := baked.get_data()
		for i in range(0, a.size(), 7):
			if absi(a[i] - b[i]) > 2 and (i % 4 == 3 or a[i - i % 4 + 3] > 0):  # the import may recolour what is see-through
				return "%s.png is not a fresh bake: run tools/bake_garage_yard.gd" % n
	return ""
