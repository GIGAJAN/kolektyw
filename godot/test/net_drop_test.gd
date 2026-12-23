# Two guests gone in the same frame (#1061): a host and two guests in ONE process. The host sends no roster to a peer that
# is already gone (the engine used to log "max channels: 0"); it keeps one player.
#   godot --headless --path godot -s res://test/net_drop_test.gd
# Prints "NET DROP OK" (exit 0) or "NET DROP FAIL: <reason>" (exit 1). Any engine error fails it too (ci_tests.txt "all").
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
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://save_drop_%s.json" % label
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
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
	root.get_node("Places").autostart = false
	var host := _make("HostSide")
	var g1 := _make("Guest1")
	var g2 := _make("Guest2")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 47
	_check(host.host("Janek", port) == OK, "host() failed")
	for round in 3:
		g1.join("127.0.0.1:%d" % port, "Ola")
		g2.join("127.0.0.1:%d" % port, "Kuba")
		_check(await _until(func(): return host.players.size() == 3 and g1.online and g2.online), "the room did not fill")
		g1.leave()
		g2.leave()
		OS.delay_msec(200)   # both goodbyes are waiting when the host next reads its mail
		_check(await _until(func(): return host.players.size() == 1), "the host still lists %d" % host.players.size())
		await _until(func(): return false, 200)
	# and one leaving alone still tells the other
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return g1.players.size() == 3 and g2.players.size() == 3), "the room did not fill again")
	g1.leave()
	_check(await _until(func(): return g2.players.size() == 2), "the other guest still lists %d" % g2.players.size())
	g2.leave()
	host.leave()
	if _fails.is_empty():
		print("NET DROP OK")
		quit(0)
	else:
		print("NET DROP FAIL: " + "; ".join(_fails))
		quit(1)
