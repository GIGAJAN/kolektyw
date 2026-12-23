# A batch at the anvil in a room (#1061): a host and a guest in ONE process (as net_spend_test.gd). Refused by the host =
# the guest's bag, the wardrobe and the metal stock as before; accepted = both used up; alone = at once.
#   godot --headless --path godot -s res://test/net_scrap_test.gd
# Prints "NET SCRAP OK" (exit 0) or "NET SCRAP FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Proc := preload("res://scripts/cellar_processing.gd")

var _fails: Array[String] = []
var _sides: Array[Node] = []
var _held: Node = null   # the side whose mail is not being read (a slow connection)
var _answers: Array = []  # [ok] per batch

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
	gs.save_path = "user://save_scrap_%s.json" % label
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

func _stock(gs: Node) -> String:
	return JSON.stringify([gs.state["inventory"], gs.state["metals"], snappedf(float(gs.state["heat"]), 0.001)])

func _on_answer(_got: Dictionary, ok: bool) -> void:
	_answers.append(ok)

func _run() -> void:
	await process_frame
	root.get_node("Places").autostart = false
	var host := _make("HostSide")
	var guest := _make("Guest")
	var hgs: Node = host.get_meta("gs")
	var gs: Node = guest.get_meta("gs")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 43
	_check(host.host("Janek", port) == OK, "host() failed")
	guest.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return gs.net_guest), "the guest did not get in")

	for refused: bool in [true, false]:
		var what := "refused" if refused else "accepted"
		hgs.reset_state()
		hgs.state["inventory"] = [{"item": "scrap_rod", "count": 1}]
		hgs.state["metals"] = {}
		host.state_sync.flush()
		_check(await _until(func(): return _stock(gs) == _stock(hgs)), what + ": the guest did not get the cellar")
		await _quiet(150)
		gs.state["bag"] = ["scrap_radiator", "scrap_rod"]
		var before := _stock(gs)
		_answers.clear()
		_held = guest.get_parent()
		multiplayer_poll = false
		if refused:   # the host takes the wardrobe's rod first; the guest does not know yet
			hgs.state["inventory"] = []
			host.state_sync.flush()
		Proc.scrap_batch(gs, Proc.scrap_options(gs), _on_answer)
		_check(gs.state["bag"].size() == 2 and _answers.is_empty(), "%s: the bag changed before the host answered (%s)" % [what, str(gs.state["bag"])])
		_check(Proc.scrap_options(gs).is_empty(), "%s: the same pieces are offered twice: %s" % [what, str(Proc.scrap_options(gs))])
		_held = null
		multiplayer_poll = true
		_check(await _until(func(): return not _answers.is_empty()), what + ": no answer")
		await _quiet(400)
		print("  %s: bag %s | store %s | heard '%s'" % [what, str(gs.state["bag"]), _stock(hgs), guest.state_sync.last_message])
		_check(_stock(gs) == _stock(hgs), what + ": the cellars differ")
		if refused:
			_check(_answers == [false] and gs.state["bag"] == ["scrap_radiator", "scrap_rod"], "refused: bag %s" % str(gs.state["bag"]))
			_check(hgs.state["inventory"].is_empty() and hgs.state["metals"].is_empty() and float(hgs.state["heat"]) == 0.0, "refused: the store changed: " + _stock(hgs))
			_check(guest.state_sync.last_message == "Ktoś był szybszy.", "refused: heard '%s'" % guest.state_sync.last_message)
			_check(Proc.scrap_options(gs).size() == 2, "refused: the bag pieces are not offered again")
			var kept: Array = JSON.parse_string(FileAccess.get_file_as_string(gs.save_path))["bag"]
			_check(kept.size() == 2, "refused: his own file holds %s" % str(kept))
		else:
			_check(_answers == [true] and gs.state["bag"].is_empty() and hgs.state["inventory"].is_empty(), "accepted: bag %s" % str(gs.state["bag"]))
			# rod 4 kg twice + radiator 12 kg, x 0.85
			_check(is_equal_approx(float(hgs.state["metals"].get("steel", 0.0)), 17.0), "accepted: steel %s" % str(hgs.state["metals"]))

	guest.leave()
	host.leave()

	# Alone: everything at once, as before.
	var solo: Node = GameStateScript.new()
	solo.save_path = "user://save_scrap_solo.json"
	solo.reset_state()
	solo.state["inventory"] = [{"item": "scrap_rod", "count": 1}]
	solo.state["bag"] = ["scrap_radiator"]
	_answers.clear()
	var got := Proc.scrap_batch(solo, Proc.scrap_options(solo), _on_answer)
	_check(_answers == [true] and solo.state["bag"].is_empty() and solo.state["inventory"].is_empty() and float(got["kg"]) > 0.0,
		"alone: bag %s" % str(solo.state["bag"]))
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(solo.save_path))
	_check((saved["bag"] as Array).is_empty(), "alone: the save still has %s" % str(saved["bag"]))
	solo.free()

	if _fails.is_empty():
		print("NET SCRAP OK")
		quit(0)
	else:
		print("NET SCRAP FAIL: " + "; ".join(_fails))
		quit(1)
