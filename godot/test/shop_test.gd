# Headless test of the kiosk (#760, #772: shop_logic.gd, shop_panel.gd, shop_kiosk_view.gd): money down, one piece into the
# stash, stock down, refusals change nothing, a new day fills the shelf, save and load keep it, every thing can be bought and
# taken into the bag, the screen is reached from the phone and a mouse click buys, the baked pictures are fresh.
#   godot --headless --path godot -s res://test/shop_test.gd
# Prints "SHOP OK" (exit 0) or "SHOP FAIL: <reason>" (exit 1). Run it with a separate APPDATA folder: it deletes the save.
extends SceneTree

const Shop := preload("res://scripts/shop_logic.gd")
const Art := preload("res://scripts/shop_kiosk_art.gd")
const Pen := preload("res://scripts/scrapyard_scale_art.gd")
const KioskView := preload("res://scripts/shop_kiosk_view.gd")

var _gs: Node
var _panel: Node
var _cellar: Node
var _bad := false

func _check(ok: bool, why: String) -> bool:
	if not ok and not _bad:
		_bad = true
		print("SHOP FAIL: ", why)
		quit(1)
	return ok

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cellar = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_cellar)
	current_scene = _cellar
	await process_frame
	await process_frame
	for part: Callable in [_rules_part, _save_part, _tool_part, _all_part, _room_part, _screen_part, _baked_part]:
		part.call()
		if _bad:
			break
	DirAccess.remove_absolute("user://save.json")
	if not _bad:
		print("SHOP OK")
		quit(0)

# Money, the stash piece and today's stock of one thing.
func _now(id: String) -> Array:
	return [int(_gs.state["money"]), _gs.count_item(id), Shop.stock(_gs, id)]

func _rules_part() -> void:
	_gs.reset_state()
	_gs.state["money"] = 100
	var a := _now("bandage")
	var why := Shop.buy(_gs, "bandage")
	var b := _now("bandage")
	print("bandage: money %d -> %d, stash %d -> %d, stock %d -> %d" % [a[0], b[0], a[1], b[1], a[2], b[2]])
	_check(why == "" and a == [100, 0, 3] and b == [85, 1, 2], "buying a bandage: '%s' %s -> %s" % [why, a, b])
	_gs.state["money"] = 5
	a = _now("bandage")
	why = Shop.buy(_gs, "bandage")
	_check(why == "money" and _now("bandage") == a, "money 5: '%s' %s -> %s" % [why, a, _now("bandage")])
	_check(Shop.buy(_gs, "medal") == "unknown" and int(_gs.state["money"]) == 5 and _gs.count_item("medal") == 0, "the kiosk sold a medal")
	_gs.state["money"] = 100
	_check(Shop.buy(_gs, "splint") == "" and _now("splint") == [75, 1, 0], "the last splint: %s" % [_now("splint")])
	why = Shop.buy(_gs, "splint")
	_check(why == "soldOut" and _now("splint") == [75, 1, 0], "a second splint: '%s' %s" % [why, _now("splint")])
	_gs.state["day"] = 2
	_check(Shop.stock(_gs, "splint") == 1 and Shop.stock(_gs, "bandage") == 3, "the next day the shelf is not full again")
	_check(Shop.buy(_gs, "splint") == "" and _now("splint") == [50, 2, 0], "buying on day 2: %s" % [_now("splint")])
	_check((_gs.state["shop"]["sold"] as Dictionary).keys() == ["d2"], "old days stay in the save: %s" % _gs.state["shop"])

func _save_part() -> void:
	_check(_gs.save_game(), "could not save")
	_gs.reset_state()
	_check(Shop.stock(_gs, "splint") == 1, "a new game has sold splints")
	_check(_gs.load_game(), "could not load")
	_check(int(_gs.state["day"]) == 2 and _now("splint") == [50, 2, 0] and _gs.count_item("bandage") == 1, "after loading: %s" % [_now("splint")])

func _all_part() -> void:
	_gs.reset_state()
	_gs.state["money"] = 1000
	var stash: Node = _cellar.get_node("Stash")
	var spent := 0
	var goods := Shop.ids().filter(func(g: String) -> bool: return not Shop.sells_tool(g))
	for id: String in goods:
		var had: int = _gs.count_item(id)
		_check(Shop.buy(_gs, id) == "" and _gs.count_item(id) == had + 1, "could not buy %s" % id)
		spent += Shop.price(id)
		_check(stash.stored().any(func(e: Dictionary) -> bool: return e["id"] == id), "%s has no place in the wardrobe" % id)
		var bag: int = _gs.state["bag"].size()
		_check(_gs.stash_to_bag(id) and _gs.state["bag"].size() == bag + 1 and _gs.state["bag"].back() == id, "%s cannot be taken into the bag" % id)
	_check(goods.size() == 6 and Shop.ids().size() == 15 and int(_gs.state["money"]) == 1000 - spent, "%d goods, money %s after spending %d" % [goods.size(), _gs.state["money"], spent])

# The tools (#864): money once, into state["tools"] (not the stash), kept by save and load; kiosk prices as agreed.
func _tool_part() -> void:
	for q: Array in [["bandage", 15, 3], ["dressing", 40, 2], ["splint", 25, 1], ["sausage", 30, 3], ["bottle", 10, 4], ["vodka", 35, 2]]:
		_check(Shop.price(q[0]) == q[1] and int(Shop.good(q[0])["perDay"]) == q[2], "%s: price or pieces changed" % q[0])
	for q: Array in [["hacksaw", 120], ["jack", 350], ["angle_grinder", 1500], ["screwdriver", 60], ["pliers", 90], ["insulated_gloves", 500], ["crowbar", 300], ["wrench", 250], ["voltage_tester", 600]]:
		_gs.reset_state()
		var id: String = q[0]
		_check(Shop.price(id) == q[1], "%s costs %d" % [id, Shop.price(id)])
		_gs.state["money"] = int(q[1]) - 1
		_check(Shop.buy(_gs, id) == "money" and _gs.state["tools"].is_empty(), "%s sold for too little" % id)
		_gs.state["money"] = 2000
		_check(Shop.buy(_gs, id) == "" and Shop.buy(_gs, id) == "owned", "%s: buy, then buy again" % id)
		_check(int(_gs.state["money"]) == 2000 - int(q[1]) and _gs.state["tools"] == [id] and _gs.count_item(id) == 0, "%s: money %s, tools %s" % [id, _gs.state["money"], _gs.state["tools"]])
		_check(_gs.save_game(), "could not save")
		_gs.reset_state()
		_check(_gs.load_game() and _gs.state["tools"] == [id] and Shop.stock(_gs, id) == 0, "%s lost by save and load" % id)

# Two copies of the save kept alike by net_state.gd's own ops, without a network.
func _room_part() -> void:
	var State: GDScript = load("res://scripts/save_state.gd")
	var sides := []
	for i in 2:
		var g: Node = State.new()
		g.state = _gs._fresh_state()
		g.state["money"] = 100
		g.state["worldSeed"] = 1
		g.state["inventory"] = []
		var n: Node = load("res://scripts/net_state.gd").new()
		n.gs = g
		sides.append([g, n])
	var send := func(from: int) -> void:
		var f: Array = sides[from]
		var t: Array = sides[1 - from]
		var ops: Array = []
		f[1]._diff_dict(f[1]._snap, f[1]._view(f[0].state), [], ops)
		f[1]._snap = f[1]._view(f[0].state)
		var clean: Array = t[1].clean_ops(ops)
		_check(clean.size() == ops.size(), "the host would drop some of %s" % [ops])
		t[1]._apply_remote(clean)
	for s: Array in sides:
		s[1]._snap = s[1]._view(s[0].state)
	_check(Shop.buy(sides[0][0], "splint") == "", "the host could not buy")
	send.call(0)
	_check(Shop.stock(sides[1][0], "splint") == 0 and int(sides[1][0].state["money"]) == 75, "the guest does not see the sale: stock %d, money %s" % [Shop.stock(sides[1][0], "splint"), sides[1][0].state["money"]])
	_check(Shop.buy(sides[1][0], "splint") == "soldOut", "the guest bought the sold splint")
	_check(Shop.buy(sides[1][0], "bandage") == "", "the guest could not buy")
	send.call(1)
	_check(Shop.stock(sides[0][0], "bandage") == 2 and sides[0][0].count_item("bandage") == 1 and int(sides[0][0].state["money"]) == 60, "the host does not see the guest's buy")
	for s: Array in sides:
		s[1].free()
		s[0].free()

func _screen_part() -> void:
	_gs.reset_state()
	_gs.state["money"] = 100
	var phone: Node = _cellar.get_node("Phone")
	_panel = phone.call("call_number", "shop")
	_check(_panel != null and _panel.is_open and paused, "the phone's Kiosk call did not open the kiosk")
	var v = _panel.view
	_check(v.ids().size() == 30, "%d things to point at, expected 30" % v.ids().size())
	for id: String in v.ids():
		var p: Vector2 = v.on_picture(id)
		_check(v.pick_at(p) == id and Rect2(Vector2.ZERO, v.vp.size).has_point(p), "pointing at %s (%s) picks '%s'" % [id, p, v.pick_at(p)])
	for kind in ["VBoxContainer", "HBoxContainer", "Button", "PanelContainer"]:
		_check(_panel.find_children("*", kind, true, false).is_empty(), "a %s: the kiosk must have no panels" % kind)
	_click("splint")
	v.finish()
	_check(_now("splint") == [75, 1, 0] and v.things["splint"].get_child_count() == 0 and v.written["splint"] == [25, true] and v.bought != null,
		"after buying the splint: %s, %d on the shelf, card %s" % [_now("splint"), v.things["splint"].get_child_count(), v.written["splint"]])
	_check(not v.ids().has("splint") and v.focused == "tag:splint", "the empty spot can still be pointed at (%s)" % v.focused)
	_click("tag:splint")
	_check(_now("splint") == [75, 1, 0] and v._labels[1].text.contains("Jutro"), "sold out says '%s'" % v._labels[1].text)
	_gs.state["money"] = 5
	_click("vodka")
	_check(_now("vodka") == [5, 0, 2] and v._labels[1].text.begins_with("Sprzedawczyni"), "too little money says '%s'" % v._labels[1].text)
	v.focus("tag:bandage")
	_check(not v._labels[1].text.begins_with("Sprzedawczyni"), "her line stays on another thing")
	var lit: float = (v.cards["bandage"].material_override as StandardMaterial3D).emission_energy_multiplier
	_check(lit > (v.cards["vodka"].material_override as StandardMaterial3D).emission_energy_multiplier, "the pointed card does not light")
	_panel.close()
	_check(not paused, "closing the kiosk left the game paused")
	_gs.state["day"] = 2
	_panel.open()
	_check(_panel.view.written["splint"] == [25, false] and _panel.view.things["splint"].get_child_count() == 1, "the next day the splint is not back on the shelf")
	_panel.close()

func _click(id: String) -> void:
	var v = _panel.view
	var p: Vector2 = v.on_picture(id) / Vector2(v.vp.size) * v.size
	var move := InputEventMouseMotion.new()
	move.position = p
	root.push_input(move, true)
	_check(v.focused == id, "the mouse on %s selects '%s'" % [id, v.focused])
	var click := InputEventMouseButton.new()
	click.position = p
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)

func _baked_part() -> void:
	for ch in "КИОСКНЕТР0123456789":
		_check(not Pen.glyph(ch).is_empty(), "no strokes for '%s'" % ch)
	for n: String in Art.NAMES:
		var fresh: Image = Art.paint(n)
		var baked: Image = KioskView.picture(Art.DIR + n + ".png")
		baked.convert(Image.FORMAT_RGBA8)
		_check(fresh.get_size() == baked.get_size(), "%s.png has another size: run tools/bake_shop_kiosk.gd" % n)
		var a := fresh.get_data()
		var b := baked.get_data()
		var off := 0
		for i in range(0, mini(a.size(), b.size()), 7):
			off += 1 if absi(a[i] - b[i]) > 2 else 0
		_check(off == 0, "%s.png is not a fresh bake (%d bytes differ): run tools/bake_shop_kiosk.gd" % [n, off])
