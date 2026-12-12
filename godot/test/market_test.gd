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
	# The wall map's pin opens the screen and pauses the game.
	var board := cellar.get_node_or_null("MapBoard")
	if board == null:
		_fail("no MapBoard in the cellar")
		return false
	board.call("open")
	board.call("_select", "scrapyard")
	var go := board.get("_go") as Button
	if go.disabled:
		_fail("Jedz is disabled for the Skup złomu pin")
		return false
	go.pressed.emit()
	var yard := board.get_node_or_null("Scrapyard")
	if yard == null or not yard.is_open or not paused:
		_fail("the Skup złomu pin did not open the screen (paused=%s)" % paused)
		return false
	if board.get("_open"):
		_fail("the map stayed open behind the scrapyard")
		return false
	# 10 kg burnt copper: money 300, metal gone, the common price does not move.
	_gs.add_metal("copper_burnt", 10.0)
	yard.call("refill")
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
