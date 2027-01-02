# Two players spending the same thing in the same instant (#1035): a host and two guests in ONE process (as net_test.gd).
# Each case sets the host's cellar, lets both act before any message has travelled, then checks that it was counted once,
# everybody has the same cellar, and the one who came second heard a plain line. The last cases hold one guest's mail
# back (a slow connection) while he goes on playing.
#   godot --headless --path godot -s res://test/net_spend_test.gd
# Prints "NET SPEND OK" (exit 0) or "NET SPEND FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Lombard := preload("res://scripts/lombard_logic.gd")
const Shop := preload("res://scripts/shop_logic.gd")
const Vehicles := preload("res://scripts/vehicle_logic.gd")
const Travel := preload("res://scripts/travel.gd")
const NetRaid := preload("res://scripts/net_raid.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const Sheds := preload("res://scripts/plots/plots_build.gd")
const GameData := preload("res://scripts/game_data.gd")
const PhoneCalls := preload("res://scripts/phone_calls.gd")
const ShopPanel := preload("res://scripts/shop_panel.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")

# A guest's own legs and arms in this one process: his state, not the autoload's.
class SideHealth extends "res://scripts/player_health.gd":
	var side_gs: Node
	func _state() -> Node:
		return side_gs

var _fails: Array[String] = []
var _sides: Array[Node] = []
var _held: Node = null   # the side whose mail is not being read (a slow connection)
var host: Node
var g1: Node
var g2: Node
var hgs: Node
var gs1: Node
var gs2: Node

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var gs: Node = GameStateScript.new()
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	n.state_sync.clock_every = 1000.0
	n.state_sync.flush_every = 0.1
	n.set_meta("gs", gs)
	_sides.append(side)
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
		if _held != null:
			for side in _sides:
				if side != _held:
					get_multiplayer(side.get_path()).poll()
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _hold(net: Node) -> void:
	_held = net.get_parent()
	multiplayer_poll = false

func _release() -> void:
	_held = null
	multiplayer_poll = true

# What the cellar holds, in comparable form.
func _cellar(gs: Node) -> String:
	var inv := {}
	for e: Dictionary in gs.state["inventory"]:
		inv[e["item"]] = int(e["count"])
	var metals := {}
	for k: String in gs.state["metals"]:
		metals[k] = snappedf(float(gs.state["metals"][k]), 0.001)
	var donated := {}
	for k: String in gs.state["elevator"]["donated"]:
		donated[k] = snappedf(float(gs.state["elevator"]["donated"][k]), 0.001)
	return JSON.stringify({"money": int(gs.state["money"]), "inv": inv, "metals": metals, "donated": donated,
		"stage": int(gs.state["elevator"]["stage"]), "heat": snappedf(float(gs.state["heat"]), 0.001),
		"tools": _sorted(gs.state["tools"]), "up": gs.state["upgrades"], "sheds": gs.state["sheds"], "veh": _sorted(gs.state["ownedVehicles"])}, "", true)

func _sorted(a: Array) -> Array:
	var out := a.duplicate()
	out.sort()
	return out

func _same() -> bool:
	return _cellar(gs1) == _cellar(hgs) and _cellar(gs2) == _cellar(hgs)

# A fresh cellar on all three; `fill` writes the host's state.
func _fresh(name_of_case: String, fill: Callable) -> void:
	hgs.reset_state()
	fill.call()
	host.state_sync.flush()
	var ok := await _until(func(): return _same())
	_check(ok, "%s: the guests did not get the starting cellar" % name_of_case)
	await _quiet(150)
	for n in [g1, g2]:
		n.state_sync.set("last_message", "")

func _settle(name_of_case: String) -> void:
	await _quiet(500)
	_check(_same(), "%s: the three cellars differ: host %s | g1 %s | g2 %s" % [name_of_case, _cellar(hgs), _cellar(gs1), _cellar(gs2)])

func _heard() -> String:
	return String(g1.state_sync.get("last_message")) + String(g2.state_sync.get("last_message")) \
		if g1.state_sync.get("last_message") != null else ""

# What lies in a guest's OWN wardrobe, set aside while he is in the room (#1303).
func _at_home(n: Node, id: String) -> int:
	for e: Dictionary in (n.state_sync.get("_own") as Dictionary).get("inventory", []):
		if e["item"] == id:
			return int(e["count"])
	return 0

func _say(name_of_case: String, numbers: String) -> void:
	print("  %s: %s | heard: '%s'" % [name_of_case, numbers, _heard()])

func _money() -> int:
	return int(hgs.state["money"])

func _kg(id: String) -> float:
	return float(hgs.state["metals"].get(id, 0.0))

# ---- A: the same stock sold or donated twice ----

func _case_sales() -> void:
	# Both sell the same 10 kg of steel.
	await _fresh("scrapyard", func(): hgs.add_metal("steel", 10.0))
	var pay := Market.sell_metal(gs1, "steel")
	Market.sell_metal(gs2, "steel")
	gs1.save_game()
	gs2.save_game()
	await _settle("scrapyard")
	_say("scrapyard 10 kg sold by both", "host money %d (one sale = %d), steel %.1f" % [_money(), pay, _kg("steel")])
	_check(_money() == pay and _kg("steel") == 0.0, "scrapyard: 10 kg of steel paid %d rub, one sale is %d" % [_money(), pay])
	_check(_heard() == "Brakuje: 10 kg stali.", "scrapyard: the second seller heard '%s'" % _heard())

	# Both pawn the same medal.
	await _fresh("lombard", func(): hgs.add_item("medal", 1))
	var p := Lombard.sell(gs1, "medal")
	Lombard.sell(gs2, "medal")
	gs1.save_game()
	gs2.save_game()
	await _settle("lombard")
	_say("lombard 1 medal sold by both", "host money %d (one sale = %d), medals %d" % [_money(), p, hgs.count_item("medal")])
	_check(_money() == p and hgs.count_item("medal") == 0, "lombard: one medal paid %d rub, one sale is %d" % [_money(), p])
	_check(_heard() == "Ktoś był szybszy.", "lombard: the second seller heard '%s'" % _heard())

	# Both burn the same cable into metal.
	await _fresh("cable", func(): hgs.add_item("extension_cord", 1))
	var got := Proc.process_cable(gs1, "extension_cord", 1, "copper_burnt")
	Proc.process_cable(gs2, "extension_cord", 1, "copper_burnt")
	gs1.save_game()
	gs2.save_game()
	await _settle("cable")
	_say("1 cable processed by both", "host copper %.3f (one cable = %.3f)" % [_kg("copper_burnt"), got["copper_burnt"]])
	_check(is_equal_approx(_kg("copper_burnt"), float(got["copper_burnt"])), "cable: one cable made %.3f kg of copper twice over" % _kg("copper_burnt"))

func _case_elevator() -> void:
	# Stage 0 needs 50 kg of steel; both put in the same 20.
	await _fresh("elevator part", func(): hgs.add_metal("steel", 20.0))
	Elevator.donate(gs1, "steel")
	Elevator.donate(gs2, "steel")
	gs1.save_game()
	gs2.save_game()
	await _settle("elevator part")
	_say("elevator: both give the same 20 kg", "donated %.0f, steel left %.0f" % [Elevator.donated(hgs, "steel"), _kg("steel")])
	_check(is_equal_approx(Elevator.donated(hgs, "steel"), 20.0), "elevator: the same 20 kg counted as %.0f" % Elevator.donated(hgs, "steel"))
	_check(_heard() != "", "elevator: the second giver heard nothing")

	# Both finish the stage with the same stock: one heat, one stage.
	await _fresh("elevator finish", func(): hgs.add_metal("steel", 50.0))
	Elevator.donate(gs1, "steel")
	Elevator.donate(gs2, "steel")
	gs1.save_game()
	gs2.save_game()
	await _settle("elevator finish")
	_say("elevator: both finish with the same 50 kg", "stage %d, heat %.0f" % [Elevator.stage_index(hgs), float(hgs.state["heat"])])
	_check(Elevator.stage_index(hgs) == 1 and is_equal_approx(float(hgs.state["heat"]), 10.0), "elevator finish: stage %d heat %.0f" % [Elevator.stage_index(hgs), float(hgs.state["heat"])])

	# Enough metal for two, the stage takes it once.
	await _fresh("elevator twice", func(): hgs.add_metal("steel", 100.0))
	Elevator.donate(gs1, "steel")
	Elevator.donate(gs2, "steel")
	gs1.save_game()
	gs2.save_game()
	await _settle("elevator twice")
	_say("elevator: 100 kg in stock, both give the 50 needed", "steel left %.0f, stage %d" % [_kg("steel"), Elevator.stage_index(hgs)])
	_check(is_equal_approx(_kg("steel"), 50.0), "elevator twice: %.0f kg of steel left, the stage took 100 instead of 50" % _kg("steel"))

	# Stage 1 needs aluminium 35 and steel 30: each gives one at once. The stage must not be left full but unfinished.
	await _fresh("elevator two metals", func():
		hgs.state["elevator"]["stage"] = 1
		hgs.add_metal("aluminium", 35.0)
		hgs.add_metal("steel", 30.0))
	Elevator.donate(gs1, "aluminium")
	Elevator.donate(gs2, "steel")
	gs1.save_game()
	gs2.save_game()
	await _settle("elevator two metals")
	var stuck := Elevator.stage_index(hgs) == 1 and Elevator.still_needed(hgs).is_empty()
	_say("elevator: one gives aluminium, one steel, at once", "stage %d, still needed %s%s" % [Elevator.stage_index(hgs), str(Elevator.still_needed(hgs)), " STUCK" if stuck else ""])
	_check(not stuck, "elevator: the stage has everything and can never finish")
	for id: String in Elevator.still_needed(hgs).keys():   # the refused one tries again
		Elevator.donate(gs2, id)
	gs2.save_game()
	await _settle("elevator two metals, retry")
	_check(Elevator.stage_index(hgs) == 2, "elevator two metals: stage %d after the retry" % Elevator.stage_index(hgs))

# ---- B: buying the same one-off thing / the same money ----

func _case_buying() -> void:
	await _fresh("same tool", func(): hgs.state["money"] = 1000)
	Shop.buy(gs1, "hacksaw")
	Shop.buy(gs2, "hacksaw")
	gs1.save_game()
	gs2.save_game()
	await _settle("same tool")
	_say("both buy the hacksaw (120), money 1000", "host money %d" % _money())
	_check(_money() == 880 and hgs.state["tools"] == ["hacksaw"], "same tool: money %d, tools %s" % [_money(), str(hgs.state["tools"])])
	_check(_heard() == "Ktoś był szybszy.", "same tool: heard '%s'" % _heard())

	await _fresh("same money", func(): hgs.state["money"] = 400)
	Shop.buy(gs1, "jack")
	Shop.buy(gs2, "hacksaw")
	gs1.save_game()
	gs2.save_game()
	await _settle("same money")
	_say("jack 350 and hacksaw 120, money 400", "host money %d, tools %s" % [_money(), str(hgs.state["tools"])])
	_check((hgs.state["tools"] as Array).size() == 1 and _money() > 0, "same money: both bought (%s, money %d)" % [str(hgs.state["tools"]), _money()])
	_check(_heard() == "Brakuje pieniędzy.", "same money: heard '%s'" % _heard())

	await _fresh("same vehicle", func(): hgs.state["money"] = 5000)
	Vehicles.buy(gs1, "lada")
	Vehicles.buy(gs2, "lada")
	await _settle("same vehicle")
	_say("both buy the Łada (2000), money 5000", "host money %d" % _money())
	_check(_money() == 3000, "same vehicle: money %d, paid twice" % _money())

	# An upgrade is a level, not a list: both pay for level 2 (written as the upgrade shop of #1040 writes it).
	await _fresh("same upgrade", func(): hgs.state["money"] = 1000)
	for g: Node in [gs1, gs2]:
		g.state["money"] = int(g.state["money"]) - 300
		g.state["upgrades"]["stove"] = 2
		g.save_game()
	await _settle("same upgrade")
	_say("both buy stove level 2 (300), money 1000", "host money %d, stove %d" % [_money(), int(hgs.state["upgrades"]["stove"])])
	_check(_money() == 700 and int(hgs.state["upgrades"]["stove"]) == 2, "same upgrade: money %d, stove %d" % [_money(), int(hgs.state["upgrades"]["stove"])])
	_check(_heard() == "Ktoś był szybszy.", "same upgrade: heard '%s'" % _heard())

	# The shed on the allotments (#834): money and metal, stock enough for two.
	var shed: Dictionary = GameData.load_data("plots/build")["sheds"][0]
	await _fresh("same shed", func():
		for id: String in shed["price"]:
			if id == "money":
				hgs.state["money"] = 2 * int(shed["price"][id])
			else:
				hgs.add_metal(id, 2.0 * float(shed["price"][id])))
	Sheds.pay(gs1, shed)
	Sheds.pay(gs2, shed)
	await _settle("same shed")
	_say("both pay for one shed with stock for two", "host money %d, metals %s" % [_money(), str(hgs.state["metals"])])
	_check(Sheds.is_built(hgs, shed["id"]) and _money() == int(shed["price"]["money"]), "same shed: money left %d" % _money())
	_check(_heard() == "Ktoś był szybszy.", "same shed: heard '%s'" % _heard())

	await _fresh("last piece", func(): hgs.state["money"] = 1000)
	Shop.buy(gs1, "splint")
	Shop.buy(gs2, "splint")
	gs1.save_game()
	gs2.save_game()
	await _settle("last piece")
	_say("both buy the kiosk's last splint (25)", "host money %d, splints %d" % [_money(), hgs.count_item("splint")])
	_check(_money() == 975 and hgs.count_item("splint") == 1, "last piece: money %d, splints %d" % [_money(), hgs.count_item("splint")])

	# The host himself is first (his own change has not been sent yet).
	await _fresh("host first", func(): hgs.add_item("medal", 1))
	var p := Lombard.sell(hgs, "medal")
	Lombard.sell(gs1, "medal")
	gs1.save_game()
	host.state_sync.flush()
	await _settle("host first")
	_say("host and guest pawn one medal", "host money %d (one sale = %d)" % [_money(), p])
	_check(_money() == p, "host first: money %d" % _money())

# ---- a slow connection ----

func _case_slow() -> void:
	# Guest 2 has not heard that the host sold the steel. He sells it too, goes on working and spends the rest.
	await _fresh("slow", func():
		hgs.state["money"] = 500
		hgs.add_metal("steel", 10.0))
	_hold(g2)
	var pay := Market.sell_metal(hgs, "steel")
	host.state_sync.flush()
	Market.sell_metal(gs2, "steel")   # will be refused
	gs2.save_game()
	gs2.add_metal("copper_bright", 1.5)   # real work: must survive the refusal
	gs2.save_game()
	Shop.buy(gs2, "hacksaw")          # a good purchase after the refused sale
	gs2.save_game()
	await _quiet(200)
	_release()
	await _settle("slow")
	_say("slow guest: refused sale, then a gain and a purchase", "host money %d (want %d), copper %.1f, tools %s" % [_money(), 500 + pay - 120, _kg("copper_bright"), str(hgs.state["tools"])])
	_check(_money() == 500 + pay - 120 and is_equal_approx(_kg("copper_bright"), 1.5) and hgs.state["tools"] == ["hacksaw"], "slow: money %d copper %.1f tools %s" % [_money(), _kg("copper_bright"), str(hgs.state["tools"])])

	# Accepted, but the host's own changes were on the way meanwhile: the guest's till must end up the same.
	await _fresh("slow till", func(): hgs.state["money"] = 100)
	_hold(g2)
	gs2.state["money"] = 0   # he spends his 100
	gs2.save_game()
	hgs.state["money"] = 40   # the host spends 60...
	host.state_sync.flush()
	hgs.state["money"] = 140   # ...and earns 100
	host.state_sync.flush()
	await _quiet(200)
	_release()
	await _settle("slow till")
	_say("slow guest: host -60 +100 while the guest spends 100", "money host %d, guest %d" % [_money(), int(gs2.state["money"])])

# ---- D: nothing before it is paid (#1038): the nurse on the phone, and the "Kupiono" words ----

func _case_paid_first() -> void:
	var health := SideHealth.new()
	health.side_gs = gs2
	health.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(health)
	for refused: bool in [true, false]:
		var name_of_case := "nurse refused" if refused else "nurse paid"
		await _fresh(name_of_case, func(): hgs.state["money"] = 500)
		gs2.state["health"] = {"legs": 20, "arms": 10}
		var said: Array = []
		_hold(g2)
		if refused:   # the host spends it first; the guest still sees 500
			hgs.state["money"] = 0
			host.state_sync.flush()
		PhoneCalls.feldsher_visit(gs2, health, func(line: String): said.append(line))
		_check(said.is_empty() and health.hp("legs") == 20.0, "%s: healed or told before the host answered" % name_of_case)
		var bill := 500 - int(gs2.state["money"])
		PhoneCalls.feldsher_visit(gs2, health)   # asked again while she is on her way: no second bill
		_check(500 - int(gs2.state["money"]) == bill, "%s: billed twice" % name_of_case)
		_release()
		await _settle(name_of_case)
		_say(name_of_case, "bill %d, host money %d, legs %.0f arms %.0f, she said %s" % [bill, _money(), health.hp("legs"), health.hp("arms"), str(said)])
		if refused:
			_check(health.hp("legs") == 20.0 and health.hp("arms") == 10.0 and _money() == 0 and said == ["Brakuje pieniędzy."], "nurse refused: legs %.0f, said %s" % [health.hp("legs"), str(said)])
		else:
			_check(health.hp("legs") == 60.0 and health.hp("arms") == 40.0 and _money() == 500 - bill and said.size() == 1 and said[0] != "Brakuje pieniędzy.", "nurse paid: legs %.0f money %d said %s" % [health.hp("legs"), _money(), str(said)])
	health.free()

	# The kiosk and the garage: the other one took the money first; her words say so instead of "Kupiono".
	for shop: bool in [true, false]:
		var name_of_case := "kiosk words" if shop else "garage words"
		var id: String = "hacksaw" if shop else Vehicles.order()[1]
		var cost := Shop.price(id) if shop else int(Vehicles.vehicles()[id]["price"])
		await _fresh(name_of_case, func(): hgs.state["money"] = cost)
		var panel: Node = (ShopPanel if shop else GaragePanel).new()
		panel._gs = gs2
		_hold(g2)
		hgs.state["money"] = 0
		host.state_sync.flush()
		panel.buy(id)
		_check(String(panel.note).begins_with("Kupiono"), "%s: no words at the click: '%s'" % [name_of_case, panel.note])
		_release()
		await _settle(name_of_case)
		_say(name_of_case, "caption now '%s'" % panel.note)
		_check(panel.note == "Brakuje pieniędzy.", "%s: the caption still says '%s'" % [name_of_case, panel.note])
		panel.free()

	# A smaller vehicle pushes pieces out of the bag: only once it is paid for. Refused = bag, money, shelf as before.
	for refused: bool in [true, false]:
		var name_of_case := "smaller vehicle refused" if refused else "smaller vehicle bought"
		var cost := int(Vehicles.vehicles()["lada"]["price"])
		await _fresh(name_of_case, func():
			hgs.state["money"] = cost
			hgs.state["ownedVehicles"] = ["bicycle", "uaz"]
			hgs.state["vehicle"] = "uaz")
		gs2.state["bag"] = ["traction_motor", "traction_motor"]   # 52 kg: the UAZ takes it, the Lada does not
		var before := _cellar(gs2)
		var panel: Node = GaragePanel.new()
		panel._gs = gs2
		var home := _at_home(g2, "traction_motor")
		_hold(g2)
		if refused:
			hgs.state["money"] = 0
			host.state_sync.flush()
		panel.buy("lada")
		_check(gs2.state["bag"].size() == 2, "%s: the bag shrank before the host answered" % name_of_case)
		_release()
		await _settle(name_of_case)
		home = _at_home(g2, "traction_motor") - home
		_say(name_of_case, "bag %d, shelf %d, at g2's home %d, money %d, %s, caption '%s'" % [gs2.state["bag"].size(), hgs.count_item("traction_motor"), home, _money(), hgs.state["vehicle"], panel.note])
		if refused:
			_check(gs2.state["bag"] == ["traction_motor", "traction_motor"] and hgs.count_item("traction_motor") == 0 and home == 0 and _money() == 0 and hgs.state["vehicle"] == "uaz", "%s: something moved (was %s)" % [name_of_case, before])
		else:
			_check(gs2.state["bag"].size() == 1 and hgs.count_item("traction_motor") == 0 and home == 1 and _money() == 0 and hgs.state["vehicle"] == "lada" and String(panel.note).begins_with("Nie zmieści się"), "%s: bag %d shelf %d home %d note '%s'" % [name_of_case, gs2.state["bag"].size(), hgs.count_item("traction_motor"), home, panel.note])
		gs2.state["bag"] = []
		panel.free()
	# The room has one vehicle in use, whoever picked it last: the same trip minutes for everybody (#1210).
	await _fresh("one vehicle", func(): hgs.state["ownedVehicles"] = ["bicycle", "lada", "uaz"])
	for turn: Array in [[gs1, "lada", 34], [hgs, "uaz", 39], [gs2, "bicycle", 104]]:
		Vehicles.select(turn[0], turn[1])
		turn[0].save_game()
		await _settle("one vehicle")
		await _until(func(): return gs1.state["vehicle"] == turn[1] and gs2.state["vehicle"] == turn[1] and hgs.state["vehicle"] == turn[1])
		for g: Node in [hgs, gs1, gs2]:
			var got := Travel.minutes_for(NetRaid.place_info("depot"), g)
			_check(got == turn[2], "one vehicle: %s, a player's trip takes %d min, want %d" % [turn[1], got, turn[2]])
	# A friend takes a smaller one: everybody's own bag shrinks to it and he is told. The host's rest lies on the shared
	# shelves, a guest's own in his own wardrobe (#1303).
	await _fresh("friend's smaller vehicle", func():
		hgs.state["ownedVehicles"] = ["bicycle", "uaz"]
		hgs.state["vehicle"] = "uaz")
	var told: Array[String] = []
	var hear := func(t: String) -> void: told.append(t)
	for n: Node in [host, g2]:
		n.state_sync.left_behind.connect(hear)
		(n.get_meta("gs") as Node).state["bag"] = ["traction_motor", "traction_motor"]
	var g2_home := _at_home(g2, "traction_motor")
	Vehicles.select(gs1, "bicycle")
	gs1.save_game()
	await _settle("friend's smaller vehicle")
	g2_home = _at_home(g2, "traction_motor") - g2_home
	_say("a friend takes the bicycle, two bags of 52 kg", "host %.0f kg, g2 %.0f kg, shelf %d, at g2's home %d, told %s" % [hgs.bag_weight(), gs2.bag_weight(), hgs.count_item("traction_motor"), g2_home, told])
	_check(hgs.bag_weight() <= hgs.bag_capacity() and gs2.bag_weight() <= gs2.bag_capacity(), "friend's smaller vehicle: a bag is too heavy for it")
	_check(hgs.count_item("traction_motor") == 2 and g2_home == 2 and hgs.state["bag"].is_empty() and gs2.state["bag"].is_empty(), "friend's smaller vehicle: pieces lost, doubled or in the wrong home")
	_check(told.size() == 2 and told[0].ends_with("(zostaje w domu).") and told[1].ends_with("(czeka u ciebie w domu)."), "friend's smaller vehicle: told %s" % [told])
	# Two pick at the same moment (the messages cross): one vehicle for the whole room in the end, and no bag over its limit.
	for pair: Array in [[hgs, "uaz", gs1, "lada"], [gs1, "uaz", gs2, "bicycle"], [gs1, "bicycle", gs2, "uaz"], [hgs, "bicycle", gs2, "uaz"]]:
		await _fresh("picked at once", func():
			hgs.state["ownedVehicles"] = ["bicycle", "lada", "uaz"]
			hgs.state["vehicle"] = ["bicycle", "lada", "uaz"].filter(func(v: String) -> bool: return not v in pair)[0])  # both really change it
		for g: Node in [hgs, gs1, gs2]:
			g.state["bag"] = ["traction_motor", "traction_motor"]   # 52 kg each: only the UAZ takes it (#1303)
		var home := _at_home(g1, "traction_motor") + _at_home(g2, "traction_motor")
		for i: int in [0, 2]:
			Vehicles.select(pair[i], pair[i + 1])
		for i: int in [0, 2]:
			pair[i].save_game()
		await _settle("picked at once")
		var ride: Array = [hgs, gs1, gs2].map(func(g: Node) -> String: return String(g.state["vehicle"]))
		_say("%s and %s picked at once" % [pair[1], pair[3]], "host, g1, g2 ride %s" % [ride])
		_check(ride[0] == ride[1] and ride[1] == ride[2] and ride[0] in [pair[1], pair[3]], "picked at once: the room is split: %s" % [ride])
		for g: Node in [hgs, gs1, gs2]:
			_check(g.bag_weight() <= g.bag_capacity(), "picked at once: a bag over the limit")
		var bags: Array = [hgs, gs1, gs2].map(func(g: Node) -> int: return (g.state["bag"] as Array).size())
		home = _at_home(g1, "traction_motor") + _at_home(g2, "traction_motor") - home
		var shelf: int = hgs.count_item("traction_motor")
		_say("  six motors", "bags %s, host's shelf %d, guests' homes %d" % [bags, shelf, home])
		_check(shelf + home + int(bags[0]) + int(bags[1]) + int(bags[2]) == 6, "picked at once: %d + %d + %s motors, not 6" % [shelf, home, bags])
	for g: Node in [hgs, gs1, gs2]:
		g.state["bag"] = []
	# On a raid nobody's bag shrinks.
	Vehicles.select(gs1, "uaz")
	gs1.save_game()
	await _settle("switch during a raid")
	gs2.state["bag"] = ["traction_motor", "traction_motor"]
	g2.raid.raid_place = "depot"
	g2.raid.raid_states = {g2.my_id(): "inside"}
	Vehicles.select(gs1, "bicycle")
	gs1.save_game()
	await _settle("switch during a raid")
	_check(gs2.state["bag"].size() == 2, "a bag shrank in the middle of a raid")
	g2.raid.raid_place = ""
	g2.raid.raid_states = {}
	gs2.state["bag"] = []
	hgs.state["bag"] = []
	for n: Node in [host, g2]:
		n.state_sync.left_behind.disconnect(hear)

# ---- the bag against the room's vehicle when the vehicle changes at an awkward moment (#1303) ----

# Nobody drives anywhere in this process: the vote and the way home are the room's own, the trips are stubbed.
func _no_trips() -> void:
	for n: Node in [host, g1, g2]:
		n.raid.trip_fn = func(_place: Dictionary) -> void: pass
		n.raid.home_fn = func() -> void: pass

func _all_in() -> bool:
	return [host, g1, g2].all(func(n: Node) -> bool: return n.raid.in_raid())

func _all_out() -> bool:
	return [host, g1, g2].all(func(n: Node) -> bool: return not n.raid.in_raid() and not n.raid.raid_going())

func _come_home() -> void:
	for n: Node in [g2, g1, host]:
		n.raid.finish("clean", 100.0)
		await _quiet(150)
	_check(await _until(func(): return _all_out()), "the raid did not end")
	await _quiet(300)

func _uaz_full(name_of_case: String) -> void:
	for g: Node in [hgs, gs1, gs2]:
		g.state["bag"] = []
	await _fresh(name_of_case, func():
		hgs.state["ownedVehicles"] = ["bicycle", "uaz"]
		hgs.state["vehicle"] = "uaz")
	for g: Node in [hgs, gs2]:
		g.state["bag"] = ["traction_motor", "traction_motor"]   # 52 kg: the UAZ takes it, the bicycle does not

func _bags(name_of_case: String) -> void:
	_say(name_of_case, "host %.0f / %.0f kg, g2 %.0f / %.0f kg, rides %s" % [hgs.bag_weight(), hgs.bag_capacity(), gs2.bag_weight(), gs2.bag_capacity(), gs2.state["vehicle"]])
	for g: Node in [hgs, gs2]:
		_check(g.bag_weight() <= g.bag_capacity() + 1e-9, "%s: %s bag %.0f kg over the limit %.0f" % [name_of_case, "the host's" if g == hgs else "a guest's", g.bag_weight(), g.bag_capacity()])

func _case_vehicle_changes() -> void:
	_no_trips()
	# Somebody who is not driving picks a smaller vehicle while the others are out.
	await _uaz_full("switch while out")
	host.raid.propose("carpark")
	await _until(func(): return g1.raid.vote_open and g2.raid.vote_open)
	g1.raid.answer(true)
	g2.raid.answer(true)
	_check(await _until(func(): return _all_in()), "switch while out: the room did not set off")
	Vehicles.select(gs1, "bicycle")
	gs1.save_game()
	await _quiet(400)
	_check(gs2.state["bag"].size() == 2, "switch while out: a bag shrank in the middle of a raid")
	await _come_home()
	_bags("switch while out")

	# The vehicle changes right at the last "yes", while a message of the guest's is still on its way.
	await _uaz_full("switch at the last yes")
	g1.raid.propose("carpark")
	await _until(func(): return g2.raid.vote_open)
	g2.raid.answer(true)
	await _until(func(): return (host.raid.vote_yes as Array).size() == 2)
	await _quiet(200)
	_hold(g2)
	Vehicles.select(hgs, "bicycle")
	hgs.save_game()
	host.raid.answer(true)
	await _quiet(200)
	gs2.add_metal("steel", 1.0)
	gs2.save_game()
	await _quiet(200)
	_release()
	_check(await _until(func(): return _all_in()), "switch at the last yes: the room did not set off")
	await _quiet(500)
	_bags("switch at the last yes")
	await _come_home()
	for g: Node in [hgs, gs1, gs2]:
		g.state["bag"] = []

# Pieces waiting at the anvil for the host's "yes" are not put aside at home: the anvil takes them from bag or shelf
# later, so one at home as well would be there twice (#1303).
func _case_anvil_held() -> void:
	await _uaz_full("held at the anvil")
	gs2.state["bag"] = ["manhole_lid", "manhole_lid"]   # 36 kg
	var home := _at_home(g2, "manhole_lid")
	_hold(g2)
	Proc.scrap_batch(gs2, Proc.scrap_options(gs2), func(_got: Dictionary, _ok: bool) -> void: pass)
	Vehicles.select(gs2, "bicycle")
	gs2.save_game()
	_release()
	await _settle("held at the anvil")
	home = _at_home(g2, "manhole_lid") - home
	_say("2 lids at the anvil, then the bicycle", "bag %d, shelf %d, at g2's home %d, steel %.1f" % [gs2.state["bag"].size(), hgs.count_item("manhole_lid"), home, _kg("steel")])
	_check(gs2.state["bag"].is_empty() and hgs.count_item("manhole_lid") == 0 and home == 0, "held at the anvil: a piece was scrapped and kept")

# A bigger vehicle the host turns down, with the bag filled for it while the answer was on its way (#1303).
func _case_bigger_refused() -> void:
	var cost := int(Vehicles.vehicles()["lada"]["price"])
	for g: Node in [hgs, gs1, gs2]:
		g.state["bag"] = []
	await _fresh("bigger vehicle refused", func():
		hgs.state["money"] = cost
		hgs.state["ownedVehicles"] = ["bicycle"]
		hgs.state["vehicle"] = "bicycle")
	var home := _at_home(g2, "traction_motor")
	_hold(g2)
	hgs.state["money"] = 0
	host.state_sync.flush()
	Vehicles.buy(gs2, "lada")
	_check(gs2.bag_add("traction_motor"), "bigger vehicle refused: the Łada did not take a motor")
	_release()
	await _settle("bigger vehicle refused")
	home = _at_home(g2, "traction_motor") - home
	_say("Łada turned down, a motor already packed", "bag %.0f / %.0f kg, shelf %d, at g2's home %d" % [gs2.bag_weight(), gs2.bag_capacity(), hgs.count_item("traction_motor"), home])
	_check(gs2.state["vehicle"] == "bicycle" and gs2.state["bag"].is_empty() and hgs.count_item("traction_motor") == 0 and home == 1,
			"bigger vehicle refused: bag %s, shelf %d, at home %d" % [gs2.state["bag"], hgs.count_item("traction_motor"), home])

func _run() -> void:
	await process_frame
	host = _make("HostSide")
	g1 = _make("Guest1")
	g2 = _make("Guest2")
	hgs = host.get_meta("gs")
	gs1 = g1.get_meta("gs")
	gs2 = g2.get_meta("gs")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 17
	_check(host.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return gs1.net_guest and gs2.net_guest), "the room did not fill")

	await _case_sales()
	await _case_elevator()
	await _case_buying()
	await _case_slow()
	await _case_paid_first()
	await _case_vehicle_changes()
	await _case_anvil_held()
	await _case_bigger_refused()

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("NET SPEND OK")
		quit(0)
	else:
		print("NET SPEND FAIL: " + "; ".join(_fails))
		quit(1)
