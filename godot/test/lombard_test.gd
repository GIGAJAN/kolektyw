# Headless test of the pawnshop counter (#686: lombard_panel.gd, lombard_counter_view.gd, lombard_counter_set.gd). The rules
# themselves are tested in phone_test.gd; here: one thing and one price on the counter for every valuable you own, a mouse click
# sells or haggles exactly like sell() / haggle(), every answer to a haggle can be seen, nothing is left of the old panel,
# E and Esc leave, and the baked pictures are fresh.
#   godot --headless --path godot -s res://test/lombard_test.gd
# Prints "LOMBARD OK" (exit 0) or "LOMBARD FAIL: <reason>" (exit 1). Run it with a separate APPDATA folder: it deletes the save.
extends SceneTree

const Lombard := preload("res://scripts/lombard_logic.gd")
const Art := preload("res://scripts/lombard_counter_art.gd")
const CounterView := preload("res://scripts/lombard_counter_view.gd")
const GameData := preload("res://scripts/game_data.gd")

var _gs: Node
var _panel: Node
var _bad := false

func _check(ok: bool, why: String) -> bool:
	if not ok and not _bad:
		_bad = true
		print("LOMBARD FAIL: ", why)
		quit(1)
	return ok

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	Lombard.haggled.clear()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	await process_frame
	await process_frame
	_panel = cellar.get_node("Phone").call("call_number", "pawnshop")
	var chance = Lombard.cfg()["haggleWin"]
	for part: Callable in [_empty_part, _counter_part, _haggle_part, _sale_part, _hot_part, _leave_part, _baked_part]:
		part.call()
		if _bad:
			break
	Lombard.cfg()["haggleWin"] = chance
	DirAccess.remove_absolute("user://save.json")
	if not _bad:
		print("LOMBARD OK")
		quit(0)

func _empty_part() -> void:
	var v = _panel.view
	_check(_panel.is_open and paused, "the phone's Lombard call did not open the counter")
	_check(v.things.is_empty() and v.tags.is_empty() and v.shut, "nothing to sell, but the hatch is open or something lies there")
	_check(v._labels[1].text.begins_with("Nie masz nic"), "an empty counter says '%s'" % v._labels[1].text)

func _counter_part() -> void:
	var all: Array = Lombard.items().keys().filter(func(id: String) -> bool: return Lombard.items()[id].get("valuable", false))
	var places: Array = CounterView.GameData.load_data("lombard_counter")["LOMBARD_COUNTER"]["things"]["slots"]
	_check(all.size() <= places.size(), "%d kinds of valuables, only %d places on the counter" % [all.size(), places.size()])
	_gs.add_item("extension_cord", 1)
	for id: String in all:
		_gs.add_item(id, 5 if id == "medal" else 1)
	_panel.close()
	_panel.open()
	var v = _panel.view
	_check(not v.shut, "the hatch is shut although there are things to sell")
	_same()
	_check(v.things["medal"].get_child_count() == 3 and v.things["wristwatch"].get_child_count() == 1, "wrong number of pieces on the counter")
	for id: String in v.ids():
		var p: Vector2 = v.on_picture(id)
		_check(v.pick_at(p) == id and Rect2(Vector2.ZERO, v.vp.size).has_point(p), "pointing at %s (%s) picks '%s'" % [id, p, v.pick_at(p)])
	for kind in ["VBoxContainer", "HBoxContainer", "Button", "PanelContainer"]:
		_check(_panel.find_children("*", kind, true, false).is_empty(), "a %s of the old panel is still there" % kind)

# The counter shows exactly what the rules say.
func _same() -> void:
	var v = _panel.view
	var own: Array = Lombard.valuables(_gs).map(func(e: Dictionary) -> String: return e["item"])
	var lie: Array = v.things.keys()
	own.sort()
	lie.sort()
	_check(own == lie, "owned %s, on the counter %s" % [own, lie])
	for id: String in own:
		_check(v.written[id][0] == Lombard.offer_for(_gs, id), "the scrap of %s says %s, the offer is %d" % [id, v.written[id], Lombard.offer_for(_gs, id)])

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

func _haggle_part() -> void:
	var v = _panel.view
	var c: Dictionary = Lombard.cfg()
	for q: Array in [["wristwatch", 1.0, CounterView.Mood.GAVE_IN], ["silver_spoons", 0.0, CounterView.Mood.OFFENDED], ["old_coins", 1.0, CounterView.Mood.GAVE_IN]]:
		var id: String = q[0]
		var won: bool = q[2] == CounterView.Mood.GAVE_IN
		var before := Lombard.offer_for(_gs, id)
		c["haggleWin"] = q[1]
		_click("tag:" + id)
		var now := Lombard.offer_for(_gs, id)
		var want := before * (1.0 + float(c["haggleBonus"]) if won else 1.0 - float(c["haggleOffence"]))
		_check(Lombard.has_haggled(_gs, id) and absf(now - want) <= 1.0, "haggling for %s by mouse: %d -> %d" % [id, before, now])
		_check(v.thinking and v.written[id][0] == before, "the new price of %s shows before the scrap came back" % id)
		v.finish()
		_check(not v.thinking and v.written[id] == [now, before, q[2]], "the scrap of %s says %s, expected %d -> %d" % [id, v.written[id], before, now])
		_check(v.shut != won and v._set.card.visible != won, "%s: won %s, hatch shut %s, card %s" % [id, won, v.shut, v._set.card.visible])
		_check(absf(v._set.shutter.position.y) < 0.001 if v.shut else v._set.shutter.position.y > 0.1, "the shutter hangs halfway")
		_check(v._labels[0].text.begins_with("Dołożył" if won else "Obraził"), "after the haggle: '%s'" % v._labels[0].text)
		_click("tag:" + id)  # once a day
		v.finish()
		_check(Lombard.offer_for(_gs, id) == now and not v.thinking, "a second haggle for %s did something" % id)
	_same()
	# He remembers for the day: the struck-out price is there when you come back
	var keep: Array = v.written["silver_spoons"]
	_panel.close()
	_panel.open()
	_check(_panel.view.written["silver_spoons"] == keep, "after coming back the scrap says %s, not %s" % [_panel.view.written["silver_spoons"], keep])

func _sale_part() -> void:
	var v = _panel.view
	for id: String in ["wristwatch", "medal", "medal", "silver_spoons"]:
		var offer := Lombard.offer_for(_gs, id)
		var had := int(_gs.state["money"])
		var count: int = _gs.count_item(id)
		_click(id)
		_check(int(_gs.state["money"]) == had + offer and _gs.count_item(id) == count - 1, "a click on %s paid %d, expected %d" % [id, int(_gs.state["money"]) - had, offer])
		_same()
		if id == "medal":
			continue  # the next click comes while the tray still moves
		v.finish()
		_check(v.inside != null and v.inside.position.z < CounterView.CounterSet.WIN_Z, "the sold %s is not behind the glass" % id)
		_check(not v.money.is_empty() and v.money[0].get_parent() == v._set.tray and v._set.tray.position.z > CounterView.CounterSet.WIN_Z, "no money on the tray for %s" % id)
	var had := int(_gs.state["money"])  # the panel's own call pays the same
	var offer := Lombard.offer_for(_gs, "old_coins")
	_check(_panel.call("sell", "old_coins") == offer and int(_gs.state["money"]) == had + offer, "sell() paid something else than the offer")
	_same()

# The catalytic converter (#864): 220 flat, Heat +8 a sale, no haggling.
func _hot_part() -> void:
	var id := "catalytic_converter"
	_gs.add_item(id, 2)
	_gs.state["heat"] = 10.0
	_panel.close()
	_panel.open()
	var v = _panel.view
	_check(v.things.has(id) and v.written[id][0] == 220, "the converter is not on the counter at 220")
	_click("tag:" + id)
	v.finish()
	_check(Lombard.offer_for(_gs, id) == 220 and not Lombard.has_haggled(_gs, id) and v.written[id][0] == 220, "he haggled over a converter")
	for n in 2:
		var had := int(_gs.state["money"])
		var heat := float(_gs.state["heat"])
		_click(id)
		_check(int(_gs.state["money"]) == had + 220 and is_equal_approx(float(_gs.state["heat"]), heat + 8.0), "converter: paid %d, heat %.0f -> %.0f" % [int(_gs.state["money"]) - had, heat, _gs.state["heat"]])
		v.finish()
	_check(_gs.count_item(id) == 0 and _panel.call("sell", id) == 0, "sold a converter I do not have")
	# nobody else: the other buyers take metals only, and it is not one
	_check(not Lombard.items()[id].get("valuable", false) and not GameData.load_data("metals")["METALS"].has(id), "somebody else could buy it")

func _leave_part() -> void:
	for key: Key in [KEY_E, KEY_ESCAPE]:
		if not _panel.is_open:
			_panel.open()
		for down: bool in [false, true, false]:
			_check(_panel.is_open or key == KEY_ESCAPE, "E closed the counter before it was let go")
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.keycode = key
			e.pressed = down
			root.push_input(e, true)
		_check(not _panel.is_open and not paused, "%s did not close the counter" % OS.get_keycode_string(key))

func _baked_part() -> void:
	for n: String in Art.NAMES:
		var fresh: Image = Art.paint(n)
		var baked: Image = CounterView.picture(Art.DIR + n + ".png")
		baked.convert(Image.FORMAT_RGBA8)
		_check(fresh.get_size() == baked.get_size(), "%s.png has another size: run tools/bake_lombard_counter.gd" % n)
		var a := fresh.get_data()
		var b := baked.get_data()
		var off := 0
		for i in range(0, mini(a.size(), b.size()), 7):
			off += 1 if absi(a[i] - b[i]) > 2 else 0
		_check(off == 0, "%s.png is not a fresh bake (%d bytes differ): run tools/bake_lombard_counter.gd" % [n, off])
