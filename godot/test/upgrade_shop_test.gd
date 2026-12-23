# Headless test of station upgrades by phone (#1036, upgrade_shop.gd): the number is on the card, the call reads out the next
# level of each ported station, too little money takes nothing, a buy takes the price once, survives save+load and reaches a
# room-mate, level 3 is never sold, and the stove and the strip bench work by the level-2 numbers afterwards.
#   godot --headless --path godot -s res://test/upgrade_shop_test.gd
# Prints "UPGRADE SHOP OK" (exit 0) or "UPGRADE SHOP FAIL: <reason>" (exit 1).
extends SceneTree

const Shop := preload("res://scripts/upgrade_shop.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const PhoneSet := preload("res://scripts/phone_set.gd")
const GameData := preload("res://scripts/game_data.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _bad := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _check(ok: bool, why: String) -> bool:
	if not ok and not _bad:
		_bad = true
		print("UPGRADE SHOP FAIL: ", why)
		quit(1)
	return ok

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		_run()
		if not _bad:
			print("UPGRADE SHOP OK")
			quit(0)
	return false

func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = true
	root.push_input(e)

func _ids() -> Array:
	return Shop.offers(_gs).map(func(o: Dictionary) -> String: return o["id"])

func _run() -> void:
	var data: Dictionary = GameData.load_data("upgrades")["UPGRADES"]
	var calls: Array = GameData.load_data("phone")["PHONE"]["calls"]
	_check(calls.size() == 6 and calls[5]["key"] == "upgrades", "the number is not on the card")
	var last := PhoneSet.spot(5)
	_check(last.end.y < 0.253 and last.end.y > 0.2, "the sixth number is off the card (%.3f)" % last.end.y)

	# The ported stations only; the others appear when their scripts do.
	var want := ["stove", "strippingBench"]
	for extra: Array in [["electronicsBench", "electronics_station"], ["scrapStation", "scrap_station"]]:
		if ResourceLoader.exists("res://scripts/%s.gd" % extra[1]):
			want.append(extra[0])
	_check(_ids() == want, "offered %s, wanted %s" % [_ids(), want])
	for o: Dictionary in Shop.offers(_gs):
		_check(o["level"] == 2 and o["price"] == int(data[o["id"]]["levels"][2]["price"]) and o["desc"] == data[o["id"]]["levels"][2]["desc"], "wrong offer %s" % [o])

	# Dial it for real: key 6, E to skip the ringing.
	var phone := _place.find_child("Phone", true, false)
	var view: Node = phone.view
	phone.open(true)
	_key(KEY_6)
	_key(KEY_E)
	_check(view.on() and view.talk != null and paused, "key 6 did not reach him with the handset up")
	var said: Array = view.talk.words()
	print(said[0], " | ", said[1].replace("\n", " / "), " | ", said[2])
	# Too little money: a plain line, nothing taken.
	_gs.state["money"] = 100
	_key(KEY_E)
	_check(int(_gs.state["money"]) == 100 and _gs.state["upgrades"]["stove"] == 1 and view.talk.words()[0] == Shop.cfg()["lines"]["poor"], "poor buy: %s rub., %s" % [_gs.state["money"], view.talk.words()[0]])

	var before_stove: Dictionary = Proc.stove_effects(_gs)
	_gs.state["money"] = 2000
	_key(KEY_1)
	_key(KEY_E)
	var price := int(data["stove"]["levels"][2]["price"])
	_check(int(_gs.state["money"]) == 2000 - price and _gs.state["upgrades"]["stove"] == 2, "stove: %s rub." % _gs.state["money"])
	_check(Shop.buy(_gs, "stove") == "none" and int(_gs.state["money"]) == 2000 - price, "the stove could be bought past level 2")
	_check(view.talk != null and _ids() == want.slice(1), "after the stove: %s" % [_ids()])
	_key(KEY_1)
	_key(KEY_ENTER)
	_check(_gs.state["upgrades"]["strippingBench"] == 2, "the bench was not bought")
	_key(KEY_ESCAPE)
	_check(view.talk == null, "Esc did not hang up")
	view.hang_up(true)

	# Saved and loaded.
	var money := int(_gs.state["money"])
	_gs.reset_state()
	_check(_gs.load_game() and int(_gs.state["money"]) == money and int(_gs.state["upgrades"]["stove"]) == 2 and int(_gs.state["upgrades"]["strippingBench"]) == 2, "lost by save and load")

	# The stations read the level when used.
	var stove := Proc.stove_effects(_gs)
	var l2: Dictionary = data["stove"]["levels"][2]["effects"]
	_check(stove == l2 and stove != before_stove, "stove effects %s" % [stove])
	_gs.add_item("extension_cord", 1)
	var station := _place.find_child("Stove", true, false)
	_check(station != null, "no Stove in the cellar")
	if station != null:
		station._on_used()
		_check(is_equal_approx(station.burn_total, float(l2["burnSeconds"])), "the stove burns %.1f s" % station.burn_total)
		print("stove: burn %.1f s, smoke x%.1f" % [station.burn_total, stove["smokeFactor"]])
	var tool := Proc.strip_tool(_gs)
	var t2: Dictionary = data["strippingBench"]["levels"][2]["effects"]
	var cfg := Proc.strip_config(_gs, "extension_cord")
	var strip: Dictionary = GameData.load_data("minigames")["STRIPPING"]
	var base: Dictionary = (strip["default"] as Dictionary).merged((strip["byItem"] as Dictionary).get("extension_cord", {}), true)
	_check(tool == t2 and is_equal_approx(cfg["sweetWidth"], minf(0.6, float(base["sweetWidth"]) * 1.4)) and is_equal_approx(cfg["seconds"], float(base["seconds"]) / 1.3), "bench: %s, %s" % [tool, cfg])
	print("bench: yield x%.2f, band %.3f -> %.3f, %.2f s -> %.2f s" % [tool["copperYield"], base["sweetWidth"], cfg["sweetWidth"], base["seconds"], cfg["seconds"]])

	# Level 3 by no path, however rich.
	_gs.state["money"] = 100000
	for id: String in data:
		Shop.buy(_gs, id)
		Shop.buy(_gs, id)
	for id: String in data:
		_check(int(_gs.state["upgrades"].get(id, 1)) <= 2, "%s reached level %d" % [id, _gs.state["upgrades"][id]])
	_check(Shop.offers(_gs).is_empty() and Shop.new(_gs).words()[0] == Shop.cfg()["lines"]["none"], "something is still offered")
	_room()

# Two copies of the save kept alike by net_state.gd's own ops, without a network (as in shop_test.gd).
func _room() -> void:
	var State: GDScript = load("res://scripts/save_state.gd")
	var sides := []
	for i in 2:
		var g: Node = State.new()
		g.state = _gs._fresh_state()
		g.state["money"] = 1000
		g.state["inventory"] = []
		g.net_guest = true  # keeps this copy off the disk
		var n: Node = load("res://scripts/net_state.gd").new()
		n.gs = g
		n._snap = n._view(g.state)
		sides.append([g, n])
	_check(Shop.buy(sides[0][0], "stove") == "", "the first player could not buy")
	var ops: Array = []
	sides[0][1]._diff_dict(sides[0][1]._snap, sides[0][1]._view(sides[0][0].state), [], ops)
	var clean: Array = sides[1][1].clean_ops(ops)
	_check(clean.size() == ops.size(), "the host would drop some of %s" % [ops])
	sides[1][1]._apply_remote(clean)
	_check(int(sides[1][0].state["upgrades"]["stove"]) == 2 and int(sides[1][0].state["money"]) == 400, "the other player sees level %s, %s rub." % [sides[1][0].state["upgrades"]["stove"], sides[1][0].state["money"]])
	_check(Shop.buy(sides[1][0], "stove") == "none", "the other player could buy it again")
	for s: Array in sides:
		s[1].free()
		s[0].free()
