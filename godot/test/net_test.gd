# Multiplayer M1 connection (#546): a host and three guests in ONE process on 127.0.0.1, each Net with its own
# MultiplayerAPI (SceneTree.set_multiplayer on separate root paths). Checks: a guest appears in the host's list
# and in every guest's list with a different colour, the 4th visitor is refused politely, poses travel and are
# relayed, a leaving guest disappears from everybody, the host closing the room sends the guests out.
#   godot --headless --path godot -s res://test/net_test.gd
# Prints "NET OK" (exit 0) or "NET FAIL: <reason>" (exit 1). No UPnP, no real network: runs anywhere.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")

var _fails: Array[String] = []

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
	n.name = "Net"   # the same path on both sides ("Net"), as RPC needs
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false   # only the test sends poses (a real player may exist in this process)
	var gs: Node = GameStateScript.new()   # every side has its own save, as on separate computers
	if label != "HostSide":   # a guest writes his own things to his own file (#1038)
		gs.save_path = "user://save_%s.json" % label
	gs.state["money"] = {"HostSide": 1000, "Guest1": 11, "Guest2": 22, "Guest3": 33}[label]
	gs.state["place"] = label   # a marker: the place stays each player's own
	n.state_sync.bind(gs)
	n.state_sync.autosave = false   # never write the real save.json of whoever runs the test
	n.state_sync.clock_every = 0.2
	n.state_sync.flush_every = 0.2
	n.set_meta("gs", gs)
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

# M2: the shared cellar. g2 and g3 are guests in the host's room; nobody saves to disk (autosave off, guests never write).
func _state_part(host: Node, g2: Node, g3: Node, hgs: Node, g2gs: Node, g3gs: Node) -> void:
	var ok := await _until(func(): return g2gs.net_guest and g3gs.net_guest)
	_check(ok, "guests did not get a welcome")
	_check(int(g2gs.state["money"]) == 1000 and is_equal_approx(float(g2gs.state["metals"].get("copper_bright", 0.0)), 5.0) and g2gs.count_item("extension_cord") == 1 and int(g2gs.state["elevator"]["stage"]) == 2, "guest 2 does not see the host's cellar")
	_check(g2gs.state["bag"] == ["medal"] and g2gs.state["place"] == "Guest2", "guest 2 lost his bag/place on joining")
	ok = await _until(func(): return is_equal_approx(float(g2gs.state["minutes"]), 600.0))
	_check(ok, "the host's clock did not reach guest 2 (%s)" % str(g2gs.state["minutes"]))

	# A guest's save_game() sends his changes; it does not write a file.
	g2gs.add_metal("copper_bright", 2.0)
	g2gs.add_item("extension_cord", 2)
	g2gs.save_game()
	_check(not FileAccess.file_exists("user://save.json"), "a guest wrote a save file")
	ok = await _until(func(): return is_equal_approx(float(hgs.state["metals"].get("copper_bright", 0.0)), 7.0) and is_equal_approx(float(g3gs.state["metals"].get("copper_bright", 0.0)), 7.0))
	_check(ok, "guest 2's copper did not reach the host and guest 3 (%s / %s)" % [str(hgs.state["metals"]), str(g3gs.state["metals"])])
	_check(hgs.count_item("extension_cord") == 3 and g3gs.count_item("extension_cord") == 3, "pieces did not add up (%d / %d)" % [hgs.count_item("extension_cord"), g3gs.count_item("extension_cord")])

	# Two players at once: both results add up, nothing is overwritten.
	g2gs.add_metal("copper_bright", 1.5)
	g3gs.add_metal("copper_bright", 2.5)
	g2gs.save_game()
	g3gs.save_game()
	ok = await _until(func(): return is_equal_approx(float(hgs.state["metals"].get("copper_bright", 0.0)), 11.0) and is_equal_approx(float(g2gs.state["metals"].get("copper_bright", 0.0)), 11.0) and is_equal_approx(float(g3gs.state["metals"].get("copper_bright", 0.0)), 11.0))
	_check(ok, "two guests' copper did not add up to 11 on all three (%s / %s / %s)" % [str(hgs.state["metals"]), str(g2gs.state["metals"]), str(g3gs.state["metals"])])

	# Spending: the host's money drops, the other guest sees it. A max-value (elevator stage) never goes down.
	g2gs.state["money"] = int(g2gs.state["money"]) - 300
	g3gs.state["elevator"]["stage"] = 1
	g2gs.save_game()
	ok = await _until(func(): return int(hgs.state["money"]) == 700 and int(g3gs.state["money"]) == 700)
	_check(ok, "spent money did not reach the host / guest 3 (%d / %d)" % [int(hgs.state["money"]), int(g3gs.state["money"])])
	g3gs.save_game()
	await _until(func(): return false, 400)
	_check(int(hgs.state["elevator"]["stage"]) == 2, "an old elevator stage lowered the host's")

	# The host's own changes reach the guests (his save_game() would write the file: flush() is what it calls).
	_check(hgs.on_commit.is_valid(), "host's save_game is not hooked")
	hgs.state["money"] = int(hgs.state["money"]) + 50
	hgs.remove_metal("copper_bright", 1.0)
	host.state_sync.flush()
	ok = await _until(func(): return int(g2gs.state["money"]) == 750 and is_equal_approx(float(g3gs.state["metals"].get("copper_bright", 0.0)), 10.0))
	_check(ok, "the host's changes did not reach the guests (%d, %s)" % [int(g2gs.state["money"]), str(g3gs.state["metals"])])

	# Not shared: the raid bag and the place.
	g2gs.state["bag"].append("old_coins")
	g2gs.save_game()
	await _until(func(): return false, 400)
	_check(hgs.state["bag"].is_empty() and g3gs.state["bag"].is_empty() and hgs.state["place"] == "HostSide", "bag or place leaked to the others")

	# Leaving: the guest's own save is back (money 33, no copper); coming back he sees the host's cellar again.
	g3.leave()
	_check(not g3gs.net_guest and int(g3gs.state["money"]) == 33 and not g3gs.state["metals"].has("copper_bright") and g3gs.state["place"] == "Guest3", "guest 3's own save did not come back (money %d)" % int(g3gs.state["money"]))
	await _until(func(): return false, 300)
	_check(int(hgs.state["money"]) == 750, "the host's money changed when a guest left (%d)" % int(hgs.state["money"]))
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"])
	g3.join("127.0.0.1:%d" % port, "Ktos")
	ok = await _until(func(): return g3gs.net_guest and int(g3gs.state["money"]) == 750)
	_check(ok, "guest 3 could not come back into the room and see the host's cellar")
	_check(g2gs.net_guest and g2gs.state["bag"] == ["medal", "old_coins"], "guest 2's bag changed")

# Hardening (#567 audit): a guest's wrong ops are dropped, two buyers don't overwrite each other, the host starting over
# reaches the guests, the New game button is dead for a guest, a guest closing the window gets his own save written.
func _hardening_part(host: Node, g2: Node, g3: Node, hgs: Node, g2gs: Node, g3gs: Node) -> void:
	# 2: wrong ops never touch the host (called straight, and through the real RPC from guest 2)
	var bad := [
		[["money"], "s", "lots"], [["money"], "a", "x"], [["nope"], "s", 1], [["place"], "s", "x"], [["bag"], "a", 1],
		[[], "a", 1], [["metals"], "s", 5], [["elevator", "stage"], "d", null], [["day"], "d", null], [["money"], "m", "x"],
		[["money"], "s", -5], [["inventory"], "s", {}], [["inventory", "x"], "s", 3], [[1], "a", 1], [["money"], "zap", 1],
		[["money"], "a"], "junk", [["money"], "a", INF], [["upgrades", "stove"], "s", "big"], [["tools"], "la", 5],
		[["tools", "x"], "la", "y"], [["worldSeed", "x"], "a", 1], [["lightFilter"], "s", 7],
	]
	_check(host.state_sync.clean_ops(bad).is_empty(), "wrong ops were not all dropped: %s" % str(host.state_sync.clean_ops(bad)))
	var good := [[["money"], "a", 5], [["metals", "copper_bright"], "a", 1.5], [["tools"], "la", "x"], [["upgrades", "stove"], "m", 2], [["metals", "gold"], "a", 1]]
	_check(host.state_sync.clean_ops(good).size() == 5, "good ops were dropped (%d of 5 kept)" % host.state_sync.clean_ops(good).size())
	var before := JSON.stringify(hgs.state, "", true)
	for one in bad:   # one message each, so a crash on one wrong op cannot hide the others
		g2.state_sync._ops_up.rpc_id(1, [one])
	await _until(func(): return false, 500)
	_check(JSON.stringify(hgs.state, "", true) == before, "the host's state changed after a guest sent wrong ops")

	# 3: the host buys a tool (not sent yet) while guest 2 buys another: both stay, everywhere. Money added at once too.
	hgs.state["tools"].append("hammer")
	hgs.state["money"] = int(hgs.state["money"]) + 5
	g2gs.state["tools"].append("saw")
	g2gs.state["ownedVehicles"].append("van")
	g2gs.add_metal("copper_bright", 1.0)
	g2gs.save_game()
	var all_there := func(g: Node) -> bool:
		return "hammer" in g.state["tools"] and "saw" in g.state["tools"] and "van" in g.state["ownedVehicles"] and "bicycle" in g.state["ownedVehicles"]
	var ok := await _until(func(): return all_there.call(hgs) and all_there.call(g2gs) and all_there.call(g3gs) and int(g2gs.state["money"]) == int(hgs.state["money"]))
	_check(ok, "a tool or the money was lost when the host and a guest changed at once (%s / %s / %s, money %d / %d)" % [str(hgs.state["tools"]), str(g2gs.state["tools"]), str(g3gs.state["tools"]), int(hgs.state["money"]), int(g2gs.state["money"])])
	# a tool removed on one side leaves the others' tools alone
	g3gs.state["tools"].erase("saw")
	g3gs.save_game()
	ok = await _until(func(): return not ("saw" in hgs.state["tools"]) and not ("saw" in g2gs.state["tools"]))
	_check(ok and "hammer" in hgs.state["tools"], "removing one tool went wrong (%s)" % str(hgs.state["tools"]))

	# 4: the host starts a new game: the guests get it whole, even the things that only ever go up. Their bag stays theirs.
	hgs.state["elevator"]["stage"] = 3
	host.state_sync.flush()
	await _until(func(): return int(g2gs.state["elevator"]["stage"]) == 3)
	hgs.reset_state()
	ok = await _until(func(): return int(g2gs.state["elevator"]["stage"]) == 0 and int(g3gs.state["elevator"]["stage"]) == 0)
	_check(ok, "the guests did not get the host's new game (stage %d)" % int(g2gs.state["elevator"]["stage"]))
	_check(int(g2gs.state["day"]) == 1 and int(g2gs.state["money"]) == 0 and g2gs.state["tools"].is_empty(), "the new game did not arrive whole")
	_check(g2gs.net_guest and g2gs.state["bag"] == ["medal", "old_coins"] and g2gs.state["place"] == "Guest2", "a guest's bag/place changed when the host started over (%s, %s)" % [str(g2gs.state["bag"]), str(g2gs.state["place"])])
	# ...and a normal change afterwards still travels
	hgs.state["money"] = 40
	host.state_sync.flush()
	ok = await _until(func(): return int(g2gs.state["money"]) == 40)
	_check(ok, "ops stopped working after the host started over")

	# a guest cannot spend money that is not there (#1035): refused whole, nothing is taken
	g2.state_sync._ops_up.rpc_id(1, [[["money"], "a", -100000]])
	await _until(func(): return false, 500)
	_check(int(hgs.state["money"]) == 40, "a guest spent money that was not there (%d left of 40)" % int(hgs.state["money"]))

	# 1: New game does nothing for a guest (the real Menu autoload and the real GameState; a marker file stands in for the save)
	var menu := root.get_node_or_null("Menu")
	var real_gs := root.get_node_or_null("GameState")
	_check(menu != null and real_gs != null, "no Menu autoload in the test")
	if menu != null and real_gs != null:
		var f := FileAccess.open("user://save.json", FileAccess.WRITE)
		f.store_string("{\"marker\":1}")
		f.close()
		real_gs.net_guest = true
		real_gs.state["money"] = 77
		await menu._start_new()
		real_gs.net_guest = false
		_check(FileAccess.file_exists("user://save.json") and int(real_gs.state["money"]) == 77, "New game ran for a guest (marker file or money gone)")
		DirAccess.remove_absolute("user://save.json")
		real_gs.reset_state()

	# 5: a guest closes the window: his own cellar and bag are written to the save file
	g3gs.state["bag"] = ["pipe"]
	g3.state_sync.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(not g3gs.net_guest and int(g3gs.state["money"]) == 33, "the closing guest did not get his own cellar back")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(g3gs.save_path)) if FileAccess.file_exists(g3gs.save_path) else null
	_check(saved is Dictionary and int(saved["money"]) == 33 and saved["bag"] == ["pipe"], "the closing guest's own save was not written with his bag")
	DirAccess.remove_absolute(g3gs.save_path)

	# 5b: the host closes the room with a guest's work still waiting for the timer: written at once
	host.state_sync.autosave = true
	g2gs.add_metal("copper_bright", 2.0)
	g2gs.save_game()
	ok = await _until(func(): return float(hgs.state["metals"].get("copper_bright", 0.0)) >= 2.0)
	_check(ok and not FileAccess.file_exists("user://save.json"), "the host saved before the timer ran out (or the guest's copper did not arrive)")
	host.state_sync.autosave = false
	host.state_sync._save_in = 3.0   # as _ops_up leaves it (the real timer is 3 s)
	host.state_sync._on_left()   # what the room closing does to the host (the real leave() comes at the end)
	_check(FileAccess.file_exists("user://save.json"), "the host's pending save was not written when he closed the room")
	DirAccess.remove_absolute("user://save.json")

func _run() -> void:
	await process_frame
	var host := _make("HostSide")
	var g1 := _make("Guest1")
	var g2 := _make("Guest2")
	var g3 := _make("Guest3")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))
	var port := int(data["NET"]["port"])
	_check(not host.online and not g1.online, "Net is online before anyone hosts or joins")
	DirAccess.remove_absolute("user://save.json")
	var hgs: Node = host.get_meta("gs")
	var g1gs: Node = g1.get_meta("gs")
	var g2gs: Node = g2.get_meta("gs")
	var g3gs: Node = g3.get_meta("gs")
	hgs.add_metal("copper_bright", 5.0)
	hgs.add_item("extension_cord", 1)
	hgs.state["elevator"]["stage"] = 2
	hgs.state["minutes"] = 600.0
	g2gs.state["bag"] = ["medal"]   # the raid bag is the player's own

	var joined_ids: Array = []
	host.player_joined.connect(func(id, _i): joined_ids.append(id))
	var left_ids: Array = []
	host.player_left.connect(func(id): left_ids.append(id))
	var poses_host: Array = []
	host.pose_received.connect(func(id, place, pos, yaw, crouch): poses_host.append([id, place, pos, yaw, crouch]))
	var poses_g2: Array = []
	g2.pose_received.connect(func(id, place, pos, yaw, crouch): poses_g2.append([id, place, pos, yaw, crouch]))

	_check(host.host("Janek") == OK, "host() failed (is port %d taken?)" % port)
	_check(host.online and host.is_host and host.players.size() == 1, "host is not online alone in the room")
	_check(host.host("again") != OK, "hosting twice was allowed")

	_check(g1.join("127.0.0.1:%d" % port, "Ola") == OK, "join() call failed")
	var ok := await _until(func(): return g1.online and host.players.size() == 2)
	_check(ok, "guest 1 did not appear in the host's list (host %d, guest online %s)" % [host.players.size(), g1.online])
	_check(g1.players.size() == 2 and g1.status == "joined", "guest 1 list/status wrong: %d, %s" % [g1.players.size(), g1.status])
	_check(g1.my_id() != 1 and host.players.has(g1.my_id()), "guest 1 id is not in the host's list")
	if host.players.has(g1.my_id()):
		_check(String(host.players[g1.my_id()]["name"]) == "Ola", "guest 1 name lost")

	g2.join("127.0.0.1", "Kuba")   # no port: the default one
	ok = await _until(func(): return g2.online and host.players.size() == 3 and g1.players.size() == 3)
	_check(ok, "guest 2 did not join or guest 1 was not told (host %d, g1 %d)" % [host.players.size(), g1.players.size()])
	var colours := []
	for id in host.players:
		colours.append(int(host.players[id]["colour_idx"]))
	colours.sort()
	_check(colours == [0, 1, 2], "colours are not 0,1,2: %s" % str(colours))
	_check(joined_ids.size() == 3, "host got %d player_joined signals instead of 3 (incl. himself)" % joined_ids.size())

	# The 4th visitor is told the room is full and ends up offline; nobody else notices.
	g3.join("127.0.0.1:%d" % port, "Ktoś")
	ok = await _until(func(): return g3.status == "full" and not g3.online)
	_check(ok, "4th visitor was not refused with 'full' (status '%s', online %s)" % [g3.status, g3.online])
	await _until(func(): return false, 300)
	_check(host.players.size() == 3, "host list changed after the refusal: %d" % host.players.size())
	_check(g1.players.size() == 3, "guest 1 list changed after the refusal")

	# Poses: guest 1 -> host, relayed to guest 2 with guest 1's id (host cannot be fooled about who sent it).
	var from: int = g1.my_id()
	for i in 10:
		g1.send_pose("depot6", Vector3(1.0, 2.0, 3.0), 1.5, true)
		await process_frame
	ok = await _until(func(): return not poses_host.is_empty() and not poses_g2.is_empty())
	_check(ok, "pose did not reach the host and the other guest (%d, %d)" % [poses_host.size(), poses_g2.size()])
	if not poses_host.is_empty() and not poses_g2.is_empty():
		var p: Array = poses_host[0]
		_check(p[0] == from and p[1] == "depot6" and (p[2] as Vector3).is_equal_approx(Vector3(1, 2, 3)) and absf(p[3] - 1.5) < 0.001 and p[4] == true, "pose changed on the way to the host: %s" % str(p))
		var q: Array = poses_g2[0]
		_check(q[0] == from and q[1] == "depot6" and q[4] == true, "pose relayed to guest 2 is wrong: %s" % str(q))
	# The host's own pose reaches the guests.
	var seen_host := []
	g1.pose_received.connect(func(id, place, _pos, _yaw, _c): seen_host.append([id, place]))
	for i in 10:
		host.send_pose("cellar", Vector3.ZERO, 0.0, false)
		await process_frame
	ok = await _until(func(): return not seen_host.is_empty())
	_check(ok and seen_host[0][0] == 1 and seen_host[0][1] == "cellar", "host pose did not reach guest 1 as id 1")

	# The friends' figures: the host has one per guest.
	var view := host.get_node("NetView")
	_check(view.avatars.size() == 2, "host has %d friend figures instead of 2" % view.avatars.size())

	# A guest leaves: gone from the host's and the other guest's list.
	var g1_id: int = g1.my_id()
	var g1_money_in_room := int(g1gs.state["money"])
	g1.leave()
	_check(not g1.online and g1.players.is_empty(), "guest 1 is still online after leave()")
	_check(g1_money_in_room == 1000, "guest 1 did not get the host's money on joining (had %d)" % g1_money_in_room)
	_check(int(g1gs.state["money"]) == 11 and not g1gs.net_guest and not g1gs.state["metals"].has("copper_bright"), "guest 1's own save did not come back (money %d)" % int(g1gs.state["money"]))
	ok = await _until(func(): return host.players.size() == 2 and g2.players.size() == 2)
	_check(ok, "list not cleaned after a guest left (host %d, g2 %d)" % [host.players.size(), g2.players.size()])
	_check(left_ids.has(g1_id), "host got no player_left for the guest")
	await process_frame
	await process_frame
	_check(view.avatars.size() == 1, "guest's figure was not removed (%d left)" % view.avatars.size())

	# A slot is free again, and the freed colour is reused.
	g3.join("127.0.0.1:%d" % port, "Ktoś")
	ok = await _until(func(): return g3.online and host.players.size() == 3)
	_check(ok, "freed slot could not be taken (status '%s')" % g3.status)

	await _state_part(host, g2, g3, hgs, g2gs, g3gs)
	await _hardening_part(host, g2, g3, hgs, g2gs, g3gs)

	# The host closes the room: the guests are sent out with a reason.
	var reasons: Array = []
	g2.left_room.connect(func(r): reasons.append(r))
	host.leave()
	_check(not host.online, "host still online after leave()")
	ok = await _until(func(): return not g2.online and not g3.online)
	_check(ok, "guests were not sent out when the host left")
	_check(reasons == ["hostGone"], "left_room reason was %s" % str(reasons))
	_check(view.avatars.is_empty(), "figures left after the room closed")

	if _fails.is_empty():
		print("NET OK")
		quit(0)
	else:
		print("NET FAIL: " + "; ".join(_fails))
		quit(1)
