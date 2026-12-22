# Headless test of the scrapyard and the elevator panel (market_logic.gd, scrapyard_panel.gd, elevator_logic.gd, elevator_panel.gd):
# prices start at the base price, selling burnt copper pays money and removes the metal, silver sells below the board price and
# pushes its price down, the wall map's "Skup złomu" pin opens the screen (pausing the game), donating fills the elevator stage
# and completes it (stage + 1, Heat, the site grows), the saved stage is shown when the courtyard loads, save+load keeps it all.
#   godot --headless --path godot -s res://test/market_test.gd
# Prints "MARKET OK" (exit 0) or "MARKET FAIL: <reason>" (exit 1).
extends SceneTree

const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")

var _gs: Node

func _fail(why: String) -> void:
	print("MARKET FAIL: ", why)
	quit(1)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	await process_frame
	await process_frame
	if not await _scrapyard_part(cellar):
		return
	cellar.queue_free()
	await process_frame
	var yard := (load("res://scenes/places/courtyard.tscn") as PackedScene).instantiate()
	root.add_child(yard)
	current_scene = yard
	await process_frame
	await process_frame
	if not await _elevator_part(yard):
		return
	DirAccess.remove_absolute("user://save.json")
	print("MARKET OK")
	quit(0)

func _scrapyard_part(cellar: Node) -> bool:
	# Prices start at the base price from metals.json, with one history point.
	if absf(Market.price_of(_gs, "copper_burnt") - 30.0) > 1e-9 or absf(Market.price_of(_gs, "steel") - 2.0) > 1e-9:
		_fail("starting prices are not the base prices")
		return false
	if (_gs.state["priceHistory"]["steel"] as Array).size() != 1 or Market.change_percent(_gs, "steel") != 0.0:
		_fail("day-1 history/change wrong")
		return false
	# Selling with nothing in hand pays nothing.
	if Market.sell_metal(_gs, "copper_burnt") != 0 or int(_gs.state["money"]) != 0:
		_fail("sold metal that is not there")
		return false
	# The cellar phone's "Skup" call opens the screen and pauses the game (the map pin is gone, #433).
	var phone := cellar.get_node_or_null("Phone")
	if phone == null:
		_fail("no Phone in the cellar")
		return false
	var yard = phone.call("call_number", "scrapyard")
	if yard == null or not yard.is_open or not paused:
		_fail("the phone's Skup call did not open the screen (paused=%s)" % paused)
		return false
	# 10 kg burnt copper: money 300, metal gone, the common price does not move.
	_gs.add_metal("copper_burnt", 10.0)
	yard.call("refill")
	if not _view_part(yard, ["copper_burnt"]):
		return false
	var pay: int = yard.call("sell", "copper_burnt")
	if pay != 300 or int(_gs.state["money"]) != 300:
		_fail("10 kg copper_burnt paid %d, money %s (expected 300)" % [pay, _gs.state["money"]])
		return false
	if _gs.state["metals"].has("copper_burnt"):
		_fail("the copper is still there after selling")
		return false
	if absf(Market.price_of(_gs, "copper_burnt") - 30.0) > 1e-9:
		_fail("a common metal's price moved after a sale")
		return false
	# Silver: a small batch pays a little under the board price and pushes today's price down.
	_gs.add_metal("silver", 0.003)
	_gs.add_metal("steel", 5.0)
	var silver_before := Market.price_of(_gs, "silver")
	var quote: Dictionary = Market.quote_sale(_gs, "silver", 0.003)
	if float(quote["pay"]) >= silver_before * 0.003 or float(quote["newPrice"]) >= silver_before:
		_fail("silver quote has no slide: %s" % [quote])
		return false
	var total: int = yard.call("sell_everything")
	if total != 10 + roundi(float(quote["pay"])):  # 5 kg steel at 2 rub. + the silver
		_fail("sell all paid %d, expected %d" % [total, 10 + roundi(float(quote["pay"]))])
		return false
	if not (_gs.state["metals"] as Dictionary).is_empty():
		_fail("metal left after Sprzedaj wszystko: %s" % [_gs.state["metals"]])
		return false
	if Market.price_of(_gs, "silver") >= silver_before:
		_fail("silver price did not drop after selling it")
		return false
	if Market.price_of(_gs, "silver") < 6000.0 * 0.2 - 1e-6:
		_fail("silver price fell below the floor")
		return false
	if int(_gs.state["money"]) != 300 + total:
		_fail("money %s != 300 + %d" % [_gs.state["money"], total])
		return false
	if not await _weighing_part(yard):
		return false
	# Esc / close returns to the cellar: unpaused.
	yard.call("close")
	if paused or yard.is_open:
		_fail("closing the scrapyard left the game paused")
		return false
	# A new day moves prices within the limits and keeps the history short.
	for i in 30:
		Market.advance_day(_gs)
	for id in Market.metals().keys():
		var base := float(Market.metals()[id]["pricePerKg"])
		var p := Market.price_of(_gs, id)
		if p < base * 0.2 - 0.06 or p > base * 3.0 + 0.06:
			_fail("price of %s out of range after 30 days: %s" % [id, p])
			return false
		if (_gs.state["priceHistory"][id] as Array).size() > 14:
			_fail("history of %s longer than 14 days" % id)
			return false
	if int(_gs.state["day"]) != 31:
		_fail("day counter is %s, expected 31" % _gs.state["day"])
		return false
	# Save and load keep money and prices.
	var money: int = int(_gs.state["money"])
	var silver_price: float = Market.price_of(_gs, "silver")
	if not _gs.save_game():
		_fail("save_game failed")
		return false
	_gs.reset_state()
	if not _gs.load_game() or int(_gs.state["money"]) != money or absf(Market.price_of(_gs, "silver") - silver_price) > 1e-6:
		_fail("save+load lost the money or the prices")
		return false
	return true

# The weighing spot (#685): a heap for every metal you have, each thing can be pointed at, nothing left of the old table.
func _view_part(yard: Node, owned: Array) -> bool:
	var view: Control = yard.view
	var heaps: Array = view.heaps.keys()
	heaps.sort()
	owned.sort()
	if heaps != owned:
		_fail("heaps on the cart %s, owned %s" % [heaps, owned])
		return false
	for id: String in view.ids():
		var got: String = view.pick_at(view.on_picture(id))
		if got != id or not Rect2(Vector2.ZERO, view.vp.size).has_point(view.on_picture(id)):
			_fail("pointing at %s (%s) picks '%s'" % [id, view.on_picture(id), got])
			return false
	for kind in ["GridContainer", "Button", "PanelContainer"]:
		if not yard.find_children("*", kind, true, false).is_empty():
			_fail("a %s of the old panel is still there" % kind)
			return false
	return true

# Selling by clicking a heap pays what sell() pays, and the needle turns in proportion to the weight and settles there.
func _weighing_part(yard: Node) -> bool:
	var view: Control = yard.view
	for id: String in Market.metals():
		_gs.add_metal(id, 0.02 if Market.is_precious(id) else 12.5)
	yard.call("refill")
	if not _view_part(yard, Market.metals().keys()):
		return false
	# The real mouse and keys: pointing selects, a click sells, E let go leaves (and only a press made here counts).
	var p: Vector2 = view.on_picture("brass") / Vector2(view.vp.size) * view.size
	var brass := Market.value_of(_gs, "brass", 12.5)
	var had := int(_gs.state["money"])
	var move := InputEventMouseMotion.new()
	move.position = p
	root.push_input(move, true)
	if view.focused != "brass":
		_fail("the mouse on the brass selects '%s'" % view.focused)
		return false
	var click := InputEventMouseButton.new()
	click.position = p
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	if int(_gs.state["money"]) != had + brass:
		_fail("a click on the brass paid %d, expected %d" % [int(_gs.state["money"]) - had, brass])
		return false
	_gs.add_metal("brass", 12.5)
	yard.call("refill")
	for down: bool in [false, true, false]:
		if not yard.is_open:
			_fail("E closed the scrapyard before it was let go")
			return false
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
		e.pressed = down
		root.push_input(e, true)
	if yard.is_open:
		_fail("E did not close the scrapyard")
		return false
	yard.call("open")
	view = yard.view
	for step: Array in [["steel", 12.5], ["lead", 12.5], ["all", 0.0]]:
		var kg := float(step[1])
		var want := 0
		if step[0] == "all":
			for id: String in _gs.state["metals"]:
				kg += float(_gs.state["metals"][id])
				want += Market.value_of(_gs, id, float(_gs.state["metals"][id]))
		else:
			want = Market.value_of(_gs, step[0], kg)
		var before := int(_gs.state["money"])
		view.focus(step[0])
		view.picked.emit(view.focused)
		if int(_gs.state["money"]) != before + want or want <= 0:
			_fail("selling %s at the scale paid %d, expected %d" % [step[0], int(_gs.state["money"]) - before, want])
			return false
		if absf(view.needle_target - kg / 50.0 * TAU) > 1e-6:
			_fail("needle target %.3f for %.2f kg" % [view.needle_target, kg])
			return false
		var top := 0.0
		for i in 400:
			view.step_needle(1.0 / 60.0)
			top = maxf(top, view.needle_angle)
		if absf(view.needle_angle - view.needle_target) > 0.01:
			_fail("the needle stopped at %.3f, not %.3f" % [view.needle_angle, view.needle_target])
			return false
		print("SCALE %s: %.2f kg -> %.1f deg, highest swing %.1f deg" % [step[0], kg, rad_to_deg(view.needle_target), rad_to_deg(top)])
	if not view.heaps.is_empty() or view.on_plate.size() != Market.metals().size() - 2:
		_fail("after selling all: %d heaps on the cart, %d on the plate" % [view.heaps.size(), view.on_plate.size()])
		return false
	await process_frame
	return true

func _elevator_part(yard: Node) -> bool:
	_gs.reset_state()
	DirAccess.remove_absolute("user://save.json")
	var site := yard.get_node_or_null("ElevatorSite")
	var panel := site.get_node_or_null("ElevatorPanel") if site != null else null
	if panel == null:
		_fail("no ElevatorPanel under the courtyard's ElevatorSite")
		return false
	var has_use := false
	for c in site.get_children():
		if c is Interactable:
			has_use = true
	if not has_use:
		_fail("the build site has no Interactable (E)")
		return false
	if int(site.get("stage")) != 0 or Elevator.stage_index(_gs) != 0:
		_fail("a new game does not start at stage 0")
		return false
	# Nothing in hand: nothing is donated.
	if Elevator.donate(_gs, "steel", 5.0) != 0.0 or Elevator.donated(_gs, "steel") != 0.0:
		_fail("donated metal that is not there")
		return false
	# Stage 1 (foundation) needs 50 kg steel: 20 kg in, 30 still missing, the stage does not move.
	_gs.add_metal("steel", 70.0)
	panel.call("open")
	if not paused or not panel.is_open:
		_fail("the elevator panel did not pause the game")
		return false
	var used: float = panel.call("donate", "steel", 20.0)
	if absf(used - 20.0) > 1e-9 or absf(Elevator.donated(_gs, "steel") - 20.0) > 1e-9:
		_fail("donating 20 kg used %s, donated %s" % [used, Elevator.donated(_gs, "steel")])
		return false
	if absf(float(Elevator.still_needed(_gs)["steel"]) - 30.0) > 1e-9 or Elevator.stage_index(_gs) != 0:
		_fail("after 20 of 50 kg the stage should still need 30 kg")
		return false
	if absf(float(_gs.state["metals"]["steel"]) - 50.0) > 1e-9:
		_fail("steel left in the stash is not 50")
		return false
	# Donating all: only the 30 missing go in, the stage completes, the site grows, Heat goes up, 20 kg stay in the stash.
	var heat0 := float(_gs.state["heat"])
	used = panel.call("donate", "steel", INF)
	if absf(used - 30.0) > 1e-9:
		_fail("'donate all' used %s kg, expected 30" % used)
		return false
	if Elevator.stage_index(_gs) != 1 or int(site.get("stage")) != 1:
		_fail("stage did not advance (state %d, site %d)" % [Elevator.stage_index(_gs), int(site.get("stage"))])
		return false
	if not (_gs.state["elevator"]["donated"] as Dictionary).is_empty():
		_fail("donated was not cleared for the next stage")
		return false
	if absf(float(_gs.state["heat"]) - heat0 - 10.0) > 1e-9:
		_fail("heat is %s, expected +10 for the foundation" % _gs.state["heat"])
		return false
	if absf(float(_gs.state["metals"].get("steel", 0.0)) - 20.0) > 1e-9:
		_fail("the leftover steel is not 20 kg")
		return false
	if panel.is_open or paused:
		_fail("the panel stayed open (or the game paused) after a stage completed")
		return false
	# Stage 2 needs aluminium and steel.
	var need: Dictionary = Elevator.current_stage(_gs)["needs"]
	if not need.has("aluminium") or not need.has("steel"):
		_fail("stage 2 needs are not aluminium + steel")
		return false
	# The saved stage is shown when the place loads.
	_gs.state["elevator"]["stage"] = 3
	_gs.save_game()
	_gs.reset_state()
	_gs.load_game()
	var yard2 := (load("res://scenes/places/courtyard.tscn") as PackedScene).instantiate()
	root.add_child(yard2)
	await process_frame
	if int(yard2.get_node("ElevatorSite").get("stage")) != 3:
		_fail("a saved stage 3 loaded as site stage %d" % int(yard2.get_node("ElevatorSite").get("stage")))
		return false
	# The last stage takes money; a finished elevator needs nothing.
	_gs.state["elevator"]["stage"] = 5
	_gs.state["money"] = 30000
	if Elevator.donate(_gs, "money") != 25000.0 or int(_gs.state["money"]) != 5000 or not Elevator.is_finished(_gs):
		_fail("the launch stage did not take 25000 rub. (money %s, stage %d)" % [_gs.state["money"], Elevator.stage_index(_gs)])
		return false
	if not Elevator.still_needed(_gs).is_empty() or Elevator.donate(_gs, "money") != 0.0:
		_fail("a finished elevator still takes things")
		return false
	return true
