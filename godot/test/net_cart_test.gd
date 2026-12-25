# The scrap cart as something you work for, and in a joint game (#852): the wreck on the allotments (too little, paid once,
# saved, an old save keeps its cart), no cart on a raid before the repair, and two peers over localhost: one pushes, the other
# sees it in the same place, cannot take the handles, loads and unloads; a piece is taken once; a disconnect frees the handles;
# the load ends up in the shared stash.
#   godot --headless --path godot -s res://test/net_cart_test.gd        prints "NET CART OK" (exit 0) or "NET CART FAIL: ..."
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const PlotsCart := preload("res://scripts/plots/plots_cart.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const GameData := preload("res://scripts/game_data.gd")
const PLACE := "depot"
const TOLERANCE := 0.5  # m between where the pusher has the cart and where the friend sees it

var _fails: Array = []
var _gs: Node
var _cfg: Dictionary

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("NET CART FAIL: ", why)

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_run()

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	await process_frame
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_cfg = GameData.load_data("cart")["WRECK"]
	await _home()
	await _raid_start()
	await _two_peers()
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("NET CART OK")
		quit(0)
	else:
		quit(1)

# ---- the wreck at home ----

func _home() -> void:
	_gs.reset_state()
	_check(not _gs.state["cart_repaired"], "a new game has a repaired cart")
	root.get_node("Places").set("current", "plots")
	var place := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _ticks(20)
	var home := place.get_node("CartWreck")
	_check(home.has_node("Wreck") and home.has_node("Wreck/Note/Words") and Cart.of(place) == null, "no wreck with its price, or a working cart, in a new game")
	var words := " ".join(PackedStringArray(_cfg["note"]["lines"]))  # painted on the planks; station_looks_test.gd compares the picture with them
	_check(words.contains("%d rub" % _cfg["price"]["money"]) and words.contains("%d kg" % _cfg["price"]["steel"]), "the note says '%s'" % words)
	# The player on the path looks at the wreck and presses E: too poor, then enough.
	var player := place.get_node("Player") as CharacterBody3D
	var at := Vector3(_cfg["at"][0], 0.4, _cfg["at"][1])
	player.position = Vector3(at.x - 0.6, 0.05, at.z + 2.2)
	await _ticks(30)
	_gs.state["money"] = 200
	_gs.state["metals"] = {"steel": 5.0}
	await _press_at(player, at)
	var said := String(home.get("_hud").get("_text"))
	_check(said == "Brakuje: 50 rub., 3 kg stali" and int(_gs.state["money"]) == 200 and _gs.state["metals"]["steel"] == 5.0 and not _gs.state["cart_repaired"], "too little: '%s', money %s" % [said, _gs.state["money"]])
	_gs.state["money"] = 300
	_gs.state["metals"] = {"steel": 10.0}
	await _press_at(player, at)
	_check(_gs.state["cart_repaired"] and int(_gs.state["money"]) == 50 and absf(float(_gs.state["metals"]["steel"]) - 2.0) < 1e-6, "paid: money %s, steel %s" % [_gs.state["money"], _gs.state["metals"]])
	await _ticks(40)
	_check(home.has_node("Cart") and not home.has_node("Wreck"), "the wreck did not turn into the cart")
	_check(not PlotsCart.pay(_gs, _cfg) and int(_gs.state["money"]) == 50, "paid twice")
	_gs.reset_state()
	await _ticks(5)
	_check(home.has_node("Wreck"), "a new game does not bring the wreck back")
	print("OK: the wreck: said '%s'; repaired for %s" % [said, _cfg["price"]])
	place.free()

	# saved and loaded; a save from before the wreck keeps its cart
	_gs.reset_state()
	_gs.save_game()
	_gs.load_game()
	_check(not _gs.state["cart_repaired"], "a new game's save loads with a repaired cart")
	_gs.state["money"] = 250
	_gs.state["metals"] = {"steel": 8.0}
	_check(PlotsCart.pay(_gs, _cfg) and int(_gs.state["money"]) == 0 and not (_gs.state["metals"] as Dictionary).has("steel"), "exactly the price: %s %s" % [_gs.state["money"], _gs.state["metals"]])
	_gs.reset_state()
	_gs.load_game()
	_check(_gs.state["cart_repaired"] and int(_gs.state["money"]) == 0, "the repair was not saved")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	data.erase("cart_repaired")
	FileAccess.open("user://save.json", FileAccess.WRITE).store_string(JSON.stringify(data))
	_gs.reset_state()
	_gs.load_game()
	_check(_gs.state["cart_repaired"], "an old save lost its cart")
	print("OK: saved and loaded; an old save (no flag) has the cart, a new game has not")

func _press_at(player: CharacterBody3D, at: Vector3) -> void:
	var head := player.get_node("Head") as Node3D
	for i in 20:
		var to := at - head.global_position
		player.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await physics_frame
	for on: bool in [true, false]:
		_key(KEY_E, on)
		await _ticks(3)

# ---- the raid's start ----

func _raid_start() -> void:
	_gs.reset_state()  # with the repair done it is cart_test.gd's part 8: the cart stands by the bike
	var place := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _ticks(5)
	_check(Cart.of(place) == null, "a cart on a raid before the wreck is repaired")
	print("OK: depot, a new game: no cart on the raid")
	place.free()
	await _ticks(2)

# ---- two peers ----

func _make(label: String) -> Dictionary:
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
	var world := SubViewport.new()  # each side its own physics space
	world.own_world_3d = true
	side.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	return {"net": n, "gs": gs, "world": world}

func _cart_in(s: Dictionary) -> CharacterBody3D:
	var cart := Cart.placed("plots") as CharacterBody3D
	cart.set("net_loot", s["net"].loot)
	cart.set("gs_node", s["gs"])
	s["world"].add_child(cart)
	return cart

func _count(gs: Node, id: String) -> int:
	return (gs.state["bag"] as Array).count(id)

func _two_peers() -> void:
	var h := _make("H")
	var g := _make("G")
	var host: Node = h["net"]
	var guest: Node = g["net"]
	var hgs: Node = h["gs"]
	var ggs: Node = g["gs"]
	hgs.state["money"] = 1000
	hgs.state["metals"] = {"steel": 20.0}
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 40 + OS.get_process_id() % 400
	_check(host.host("Janek", port) == OK, "host() failed")
	guest.join("127.0.0.1:%d" % port, "Ola")
	if not await _until(func(): return host.players.size() == 2 and guest.players.size() == 2 and int(ggs.state["money"]) == 1000):
		_check(false, "room did not fill")
		return

	# Both repair at once: paid once, and both have the flag.
	PlotsCart.pay(ggs, _cfg)
	PlotsCart.pay(hgs, _cfg)
	await _quiet(600)
	_check(hgs.state["cart_repaired"] and ggs.state["cart_repaired"] and int(hgs.state["money"]) == 750 and int(ggs.state["money"]) == 750 \
			and absf(float(hgs.state["metals"]["steel"]) - 12.0) < 1e-6, "double repair: host %s / %s, guest %s" % [hgs.state["money"], hgs.state["metals"], ggs.state["money"]])
	print("OK: both repaired at once: paid once (money %s, steel %s on both)" % [hgs.state["money"], hgs.state["metals"]["steel"]])

	var hc := _cart_in(h)
	var gc := _cart_in(g)
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = Vector3(0, 0.02, 2.0)
	g["world"].add_child(player)
	await _ticks(30)

	# The guest takes the handles and pushes; the host sees it where the guest has it.
	gc.call("_on_handle")
	_check(await _until(func(): return gc.pusher == player and hc.holder == guest.my_id()), "the guest did not get the handles (holder %d)" % hc.holder)
	var worst := 0.0
	var worst_body := 0.0
	_key(KEY_W, true)
	for i in 150:
		await physics_frame
		await process_frame
		worst = maxf(worst, (hc.get("_look") as Node3D).global_position.distance_to(gc.global_position))
		worst_body = maxf(worst_body, hc.global_position.distance_to(gc.global_position))
	var went: float = -gc.global_position.z
	_check(went > 3.0 and worst < TOLERANCE and worst_body < TOLERANCE, "pushed %.1f m, host sees it up to %.2f m off (body %.2f)" % [went, worst, worst_body])
	_check(hc.sound.squeaks > 0, "the host hears nothing of the friend's cart")
	print("OK: guest pushed %.1f m; host's picture at most %.2f m behind (body %.2f), %d squeaks heard by the host" % [went, worst, worst_body, hc.sound.squeaks])

	# The second one cannot take the handles.
	hc.last_note = ""
	hc.call("_on_handle")
	_check(hc.pusher == null and hc.holder == guest.my_id() and hc.last_note == "Ktoś już pcha", "host took a pushed cart: '%s'" % hc.last_note)
	_key(KEY_W, false)
	gc.release()
	_check(await _until(func(): return hc.holder == 0), "release did not reach the host")
	await _quiet(300)
	_check(gc.pusher == null and hc.global_position.distance_to(gc.global_position) < 0.05, "after letting go they differ by %.2f m, guest pushing again: %s" % [hc.global_position.distance_to(gc.global_position), gc.pusher != null])
	hc.holder = 1
	gc.holder = 0  # the guest has not heard yet
	gc.last_note = ""
	gc.call("_on_handle")
	_check(await _until(func(): return gc.last_note == "Ktoś już pcha"), "no word to the guest who came second: '%s'" % gc.last_note)
	_check(gc.pusher == null, "both push")
	hc.holder = 0
	print("OK: the second E says 'Ktoś już pcha', both ways")

	# Put on by one, seen by the other, taken once.
	_check(gc.add_item("medal"), "guest could not load")
	_check(await _until(func(): return hc.load_ids == ["medal"]), "host does not see the guest's piece: %s" % [hc.load_ids])
	_check(hc.add_item("scrap_rod") and await _until(func(): return gc.load_ids == ["medal", "scrap_rod"]), "guest does not see the host's: %s" % [gc.load_ids])
	_check(hc.take_top() and await _until(func(): return gc.load_ids == ["medal"]), "host's take not seen")
	ggs.state["bag"] = []
	hgs.state["bag"] = []
	gc.take_top()
	hc.take_top()
	await _quiet(500)
	_check(_count(hgs, "medal") + _count(ggs, "medal") == 1 and hc.load_ids.is_empty() and gc.load_ids.is_empty(), "two took one piece: host %d, guest %d" % [_count(hgs, "medal"), _count(ggs, "medal")])
	print("OK: loads seen both ways; two takes of one piece gave %d" % (_count(hgs, "medal") + _count(ggs, "medal")))

	# Home at raid end: the load goes into the stash, which is everybody's.
	gc.add_item("medal")
	await _until(func(): return hc.load_ids == ["medal"])
	var before := int(hgs.count_item("medal"))
	var brought: Array = hc.finish_raid(hc.global_position, true)
	_check(brought == ["medal"] and int(hgs.count_item("medal")) == before + 1 and await _until(func(): return int(ggs.count_item("medal")) == before + 1), "stash: host %d, guest %d" % [hgs.count_item("medal"), ggs.count_item("medal")])
	print("OK: raid end: the load is in the shared stash on both (%d medal)" % ggs.count_item("medal"))

	# The host walks out first: the friend still pushes the cart home, and only then it pays out.
	hc.finished = false
	hc.holder = 0
	gc.holder = 0
	gc.add_item("medal")
	await _until(func(): return hc.load_ids == ["medal"])
	var gid: int = guest.my_id()
	host.raid._raid = {"place": PLACE, "states": {1: "inside", gid: "inside"}}
	host.raid._raid_sync.rpc(PLACE, host.raid._raid["states"])
	await _quiet()
	gc.call("_on_handle")
	_check(await _until(func(): return gc.pusher == player and hc.holder == gid), "no handles for the one left behind")
	var exit_at: Vector3 = hc.global_position + Vector3(0, 0, -8.0)
	before = int(hgs.count_item("medal"))
	root.get_node("Places").set("pending_note", "")
	hc.lose_load()  # the host is caught elsewhere, as raid_run.gd does it
	hc.finish_raid(exit_at, false)
	host.raid._server_finished(1, "clean")
	await _quiet()
	_check(not hc.finished and hc.load_ids == ["medal"] and gc.pusher == player and int(hgs.count_item("medal")) == before, "the host leaving ended the cart: finished %s, load %s" % [hc.finished, hc.load_ids])
	_key(KEY_W, true)
	await _ticks(150)
	_key(KEY_W, false)
	await _quiet()
	gc.finish_raid(exit_at, true)
	guest.raid.finish("clean", 0.0)
	_check(await _until(func(): return int(ggs.count_item("medal")) == before + 1) and int(hgs.count_item("medal")) == before + 1 and hc.finished, "the friend's cart did not pay out: host %d, guest %d, %.1f m from the exit" % [hgs.count_item("medal"), ggs.count_item("medal"), hc.global_position.distance_to(exit_at)])
	await _quiet()
	var note := String(root.get_node("Places").get("pending_note")) + String(root.get_node("Places").get("last_note"))
	_check(note.contains("Na wózku przyjechało: Medal"), "no word of the cart's load: '%s'" % note)
	print("OK: host out first: the friend pushed it to %.1f m from the exit, stash +1 on both, note '%s'" % [hc.global_position.distance_to(exit_at), note.replace("\n", " / ")])

	# The pusher disconnects: the handles are free.
	hc.finished = false
	gc.finished = false
	hc.holder = 0
	gc.holder = 0
	gc.call("_on_handle")
	_check(await _until(func(): return hc.holder == guest.my_id()), "second grab refused")
	guest.leave()
	_check(await _until(func(): return hc.holder == 0), "a gone pusher still holds it")
	print("OK: the pusher disconnected, the handles are free")
	host.leave()
