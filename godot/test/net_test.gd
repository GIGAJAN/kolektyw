# Multiplayer M1 connection (#546): a host and three guests in ONE process on 127.0.0.1, each Net with its own
# MultiplayerAPI (SceneTree.set_multiplayer on separate root paths). Checks: a guest appears in the host's list
# and in every guest's list with a different colour, the 4th visitor is refused politely, poses travel and are
# relayed, a leaving guest disappears from everybody, the host closing the room sends the guests out.
#   godot --headless --path godot -s res://test/net_test.gd
# Prints "NET OK" (exit 0) or "NET FAIL: <reason>" (exit 1). No UPnP, no real network: runs anywhere.
extends SceneTree

const NetScript := preload("res://scripts/net.gd")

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
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _run() -> void:
	await process_frame
	var host := _make("HostSide")
	var g1 := _make("Guest1")
	var g2 := _make("Guest2")
	var g3 := _make("Guest3")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))
	var port := int(data["NET"]["port"])
	_check(not host.online and not g1.online, "Net is online before anyone hosts or joins")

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
	g1.leave()
	_check(not g1.online and g1.players.is_empty(), "guest 1 is still online after leave()")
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

	# The host closes the room: the guests are sent out with a reason.
	var reasons: Array = []
	g2.left_room.connect(func(r): reasons.append(r))
	host.leave()
	_check(not host.online, "host still online after leave()")
	ok = await _until(func(): return not g2.online and not g3.online)
	_check(ok, "guests were not sent out when the host left")
	_check(reasons == ["hostGone"], "left_room reason was %s" % str(reasons))
	_check(view.avatars.is_empty(), "figures left after the room closed")

	await _dedicated(port + 1)

	if _fails.is_empty():
		print("NET OK")
		quit(0)
	else:
		print("NET FAIL: " + "; ".join(_fails))
		quit(1)

# Mode B: a dedicated server (id 1 is nobody's figure) with three guests; the 4th is refused; a pose goes
# guest 2 -> server -> guest 3.
func _dedicated(port: int) -> void:
	var srv := _make("DedServer")
	var c: Array = [_make("DedC1"), _make("DedC2"), _make("DedC3"), _make("DedC4")]
	_check(srv.host_dedicated(port) == OK, "host_dedicated() failed")
	_check(srv.dedicated and srv.online and srv.is_host and not srv.is_player_host(), "server flags wrong")
	_check(srv.players.is_empty(), "the server is in its own player list")
	for i in 3:
		c[i].join("127.0.0.1:%d" % port, "Gracz%d" % i)
		await _until(func(): return c[i].online)
	var ok := await _until(func(): return srv.players.size() == 3 and c[0].players.size() == 3)
	_check(ok, "3 guests did not all join the dedicated server (%d)" % srv.players.size())
	_check(not srv.players.has(1) and not c[0].players.has(1), "id 1 appears as a player")
	_check(srv.get_node("NetView").avatars.is_empty(), "the dedicated server made figures")
	var colours := []
	for id in srv.players:
		colours.append(int(srv.players[id]["colour_idx"]))
	colours.sort()
	_check(colours == [0, 1, 2], "dedicated colours are %s" % str(colours))
	c[3].join("127.0.0.1:%d" % port, "Czwarty")
	ok = await _until(func(): return c[3].status == "full" and not c[3].online)
	_check(ok, "4th guest was not refused by the dedicated server (status '%s')" % c[3].status)
	_check(srv.players.size() == 3, "server list changed after the refusal")
	var got: Array = []
	c[2].pose_received.connect(func(id, place, _p, _y, crouch): got.append([id, place, crouch]))
	var from: int = c[1].my_id()
	for i in 10:
		c[1].send_pose("yard", Vector3(4, 0, 5), 0.5, true)
		await process_frame
	ok = await _until(func(): return not got.is_empty())
	_check(ok and got[0][0] == from and got[0][1] == "yard" and got[0][2] == true, "pose guest 2 -> server -> guest 3 failed: %s" % str(got))
	_check(c[2].get_node("NetView").avatars.size() == 2, "guest 3 sees %d figures instead of 2" % c[2].get_node("NetView").avatars.size())
	srv.send_pose("x", Vector3.ZERO, 0.0, false)   # must do nothing, not crash
	srv.leave()
	ok = await _until(func(): return not c[0].online and not c[1].online and not c[2].online)
	_check(ok, "guests stayed after the dedicated server stopped")
