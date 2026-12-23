# The converter's car in a room (#1035): a host and two guests in ONE process, each with the real catalytic_car.gd.
# Two slide under it in the same instant = one holds it; two finish the cut in the same instant = one converter;
# the one under it disconnects = the car is free for the others. All three share this process's GameState (and so one
# bag), which is exactly what makes a doubled converter visible.
#   godot --headless --path godot -s res://test/net_car_test.gd
# Prints "NET CAR OK" (exit 0) or "NET CAR FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const CarScript := preload("res://scripts/catalytic_car.gd")
const GameData := preload("res://scripts/game_data.gd")
const PLACE := "carpark"
const ITEM := "catalytic_converter"

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make(label: String) -> Node:
	var side := Node3D.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _car(net: Node, id: String) -> Node3D:
	var sizes := GameData.load_data("carpark/cars")
	for c: Dictionary in GameData.load_data("carpark/site")["cars"]["list"]:
		if c["id"] == id:
			var car: Node3D = CarScript.new()
			car.setup(c, sizes[c["id"]])
			car.net_loot = net.loot
			net.get_parent().add_child(car)
			return car
	return null

func _held(cars: Array) -> String:
	return "host %s, g1 %s, g2 %s" % [cars[0]._taken.raised, cars[1]._taken.raised, cars[2]._taken.raised]

func _converters(gs: Node) -> int:
	return (gs.state["bag"] as Array).count(ITEM)

func _run() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.reset_state()
	var h := _make("H")
	var g1 := _make("G1")
	var g2 := _make("G2")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 23
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3), "room did not fill")
	for n in [h, g1, g2]:
		n.raid.raid_place = PLACE

	# 1. Both guests press E on the same car in the same instant.
	var a := [_car(h, "estate_3"), _car(g1, "estate_3"), _car(g2, "estate_3")]
	await _quiet()
	a[1]._net_set(a[1]._taken, true)
	a[2]._net_set(a[2]._taken, true)
	await _quiet()
	var first: int = 1 if g2.loot.last_message != "" else 2
	var second: int = 3 - first
	var nets := [h, g1, g2]
	print("  two slide under one car: flags %s; lines g1 '%s' g2 '%s'" % [_held(a), g1.loot.last_message, g2.loot.last_message])
	_check((g1.loot.last_message == "") != (g2.loot.last_message == ""), "both under one car: exactly one should hear 'too slow' (g1 '%s', g2 '%s')" % [g1.loot.last_message, g2.loot.last_message])
	# the one who was turned away slides out again: that must not free the winner's car
	a[second]._net_set(a[second]._taken, false)
	await _quiet()
	print("  the one turned away slides out: flags %s" % _held(a))
	_check(a[0]._taken.raised and a[1]._taken.raised and a[2]._taken.raised, "the loser's sliding out freed the car: %s" % _held(a))
	a[first]._net_set(a[first]._taken, false)
	await _quiet()
	_check(not a[0]._taken.raised and not a[1]._taken.raised and not a[2]._taken.raised, "the holder could not leave: %s" % _held(a))

	# 2. Both finish the cut of the same car in the same instant.
	var b := [_car(h, "lot_g"), _car(g1, "lot_g"), _car(g2, "lot_g")]
	await _quiet()
	gs.state["bag"] = []
	b[1]._finish()
	b[2]._finish()
	await _quiet()
	print("  two finish one cut: %d converters in the bags, cut flags %s %s %s" % [_converters(gs), b[0]._cut.raised, b[1]._cut.raised, b[2]._cut.raised])
	_check(_converters(gs) == 1, "one car gave %d converters" % _converters(gs))
	_check(b[0]._cut.raised and b[1]._cut.raised and b[2]._cut.raised, "the car is not cut everywhere")

	# 2b. The host and a guest at the same instant.
	var c := [_car(h, "lot_i"), _car(g1, "lot_i"), _car(g2, "lot_i")]
	await _quiet()
	gs.state["bag"] = []
	(gs.state["picked"] as Dictionary).erase(PLACE)
	c[1]._finish()
	c[0]._finish()
	await _quiet()
	print("  host and guest finish one cut: %d converters" % _converters(gs))
	_check(_converters(gs) == 1, "host and guest got %d converters from one car" % _converters(gs))

	# 3. The one under the car disconnects.
	var d := [_car(h, "lot_f"), _car(g1, "lot_f"), _car(g2, "lot_f")]
	await _quiet()
	d[2]._net_set(d[2]._taken, true)
	_check(await _until(func(): return d[0]._taken.raised and d[1]._taken.raised), "the others do not see the car as busy")
	g2.leave()
	await _quiet(600)
	print("  the one under it disconnects: flags host %s, g1 %s" % [d[0]._taken.raised, d[1]._taken.raised])
	_check(not d[0]._taken.raised and not d[1]._taken.raised, "the car stayed busy after he disconnected (host %s, g1 %s)" % [d[0]._taken.raised, d[1]._taken.raised])
	# ...and the next one may really take it
	g1.loot.last_message = ""
	d[1]._net_set(d[1]._taken, true)
	var got: bool = await _until(func(): return d[0]._taken.raised)
	await _quiet()
	_check(got and g1.loot.last_message == "", "the freed car could not be taken")

	if _fails.is_empty():
		print("NET CAR OK")
		quit(0)
	else:
		print("NET CAR FAIL: " + "; ".join(_fails))
		quit(1)
