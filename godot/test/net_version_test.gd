# Same game on both ends (#1038, net_version.gd): a host and guests in ONE process. The same version gets in; another
# version number, protocol, save format or other files (same number) are turned away with a line naming both, on both
# sides; so is a guest too old to say what he is.
#   godot --headless --path godot -s res://test/net_version_test.gd
# Prints "NET VERSION OK" (exit 0) or "NET VERSION FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Version := preload("res://scripts/net_version.gd")

# A game from before the check: it never says what it is.
class Mute extends "res://scripts/net_version.gd":
	func greet() -> void:
		pass

# A host from before the check: lets anybody in.
class Lax extends "res://scripts/net_version.gd":
	func accepts(_id: int) -> bool:
		return true

var _fails: Array[String] = []
var host: Node
var port := 0
var _sides := 0

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make() -> Node:
	_sides += 1
	var side := Node.new()
	side.name = "Side%d" % _sides
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + String(side.name)))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://save_version_%d.json" % _sides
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

# A guest whose game differs by `change` tries to get in.
func _try(what: String, change: Dictionary, welcome: bool) -> void:
	var g := _make()
	g.versions.mine.merge(change, true)
	host.version_line = ""
	g.join("127.0.0.1:%d" % port, "Ola")
	await _until(func(): return g.online or g.status != "joining")
	if welcome:
		_check(g.online and host.players.size() == 2, "%s: refused (%s)" % [what, g.status])
		g.leave()
	else:
		var line: String = g.text(g.status)
		print("  %s\n    guest reads: %s\n    host reads:  %s" % [what, line, host.version_line])
		_check(not g.online and g.status == "wrongVersion", "%s: status %s, online %s" % [what, g.status, g.online])
		var me := "%s (%s)" % [g.versions.mine["version"], g.versions.mine["print"]]
		var them := "%s (%s)" % [host.versions.mine["version"], host.versions.mine["print"]]
		_check(line == "Inna wersja gry: ty %s, gospodarz %s. Pobierzcie tę samą paczkę." % [me, them], "%s: the guest reads '%s'" % [what, line])
		_check(host.version_line == "Inna wersja gry: ty %s, kolega %s. Pobierzcie tę samą paczkę." % [them, me], "%s: the host reads '%s'" % [what, host.version_line])
		_check(host.players.size() == 1, "%s: he is on the host's list" % what)
	_check(await _until(func(): return host.players.size() == 1 and host._pending.is_empty()), what + ": the seat stayed taken")
	g.get_parent().free()

func _run() -> void:
	await process_frame
	await process_frame
	root.get_node("Places").autostart = false
	port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 31
	var one := Version.build_print()
	_check(one.length() == 6 and one == Version.build_print(), "the print of the files is not steady: " + one)
	host = _make()
	_check(host.host("Janek", port) == OK, "host() failed")
	print("  this build: ", host.versions.label(host.versions.mine))
	await _try("the same game", {}, true)
	await _try("older number", {"version": "0.0.9"}, false)
	await _try("other protocol", {"protocol": 0}, false)
	await _try("other save format", {"save": 1}, false)
	await _try("same number, other files", {"print": "abcdef"}, false)
	await _try("run from the sources against an exported one", {"source": not host.versions.mine["source"], "print": "abcdef"}, true)

	# Too old to say anything: closed out, the host reads it.
	var old := _make()
	var mute := Mute.new()
	mute.mine = old.versions.mine
	old.versions = mute
	host.version_line = ""
	old.join("127.0.0.1:%d" % port, "Stary")
	await _until(func(): return old.status != "joining" and not old.online and host.version_line != "")
	print("  too old to say: host reads: %s | he reads: %s" % [host.version_line, old.text(old.status)])
	_check(not old.online and host.players.size() == 1 and host.version_line.contains("kolega starsza"), "an old game got in, or the host was not told: '%s'" % host.version_line)
	# He cannot be told through the check, so through a message his game already knows (#1061).
	_check(old.raid.last_message == "Inna wersja gry: pobierzcie tę samą paczkę.", "an old guest was told '%s'" % old.raid.last_message)
	mute.free()

	# A new guest at an old host, which lets him in and says nothing about itself.
	var real: Node = host.versions
	var lax := Lax.new()
	lax.mine = real.mine
	lax._net = host
	host.versions = lax
	var young := _make()
	var silent := Mute.new()
	silent.mine = young.versions.mine
	silent._net = young
	young.versions = silent
	young.join("127.0.0.1:%d" % port, "Nowy")
	await _until(func(): return young.status != "joining" and not young.online)
	print("  old host: the new guest reads: %s" % young.text(young.status))
	_check(not young.online and young.status == "wrongVersion" and young.text(young.status).contains("gospodarz starsza"), "a new guest stayed with an old host: %s" % young.status)
	host.versions = real
	lax.free()
	silent.free()

	host.leave()
	if _fails.is_empty():
		print("NET VERSION OK")
		quit(0)
	else:
		print("NET VERSION FAIL: " + "; ".join(_fails))
		quit(1)
