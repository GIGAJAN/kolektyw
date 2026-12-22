# The stash's last piece in a shared cellar (#905): a host and two guests in ONE process (as net_loot_test.gd). Guest 1
# plays on the real GameState with the real cellar and its wardrobe. Checks: one sausage and two takes in the same frame =
# one piece in the bags together and none on any shelf (host against guest, guest against guest); the loser's open
# wardrobe shows the empty shelf; a guest or the host alone gets it; a bag that filled up meanwhile puts it back;
# offline the take is immediate.
#   godot --headless --path godot -s res://test/net_stash_test.gd
# Prints "NET STASH OK" (exit 0) or "NET STASH FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const GameData := preload("res://scripts/game_data.gd")
const ID := "sausage"

var _fails: Array[String] = []
var _h: Node
var _g1: Node
var _g2: Node
var _hgs: Node
var _g1gs: Node   # the real GameState autoload: the wardrobe reads it
var _g2gs: Node

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	_run()

func _make(label: String, gs: Node) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	n.state_sync.flush_every = 0.2
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 400) -> void:
	await _until(func(): return false, ms)

func _pieces() -> int:
	return _hgs.state["bag"].count(ID) + _g1gs.state["bag"].count(ID) + _g2gs.state["bag"].count(ID)

func _shelves() -> Array:
	return [_hgs.count_item(ID), _g1gs.count_item(ID), _g2gs.count_item(ID)]

# Empty bags, `n` sausages on the host's shelf, everybody has heard of it.
func _set_up(n: int) -> void:
	for gs: Node in [_hgs, _g1gs, _g2gs]:
		gs.state["bag"] = []
	_hgs.remove_item(ID, _hgs.count_item(ID))
	if n > 0:
		_hgs.add_item(ID, n)
	_h.state_sync.flush()
	_check(await _until(func(): return _shelves() == [n, n, n]), "set up: shelves %s, wanted %d" % [_shelves(), n])

func _run() -> void:
	await process_frame
	_g1gs = root.get_node("GameState")
	_g1gs.reset_state()
	_hgs = GameStateScript.new()
	_g2gs = GameStateScript.new()
	_h = _make("H", _hgs)
	_g1 = _make("G1", _g1gs)
	_g2 = _make("G2", _g2gs)
	_g1.state_sync.bind(_g1gs)   # every new Net grabs the real GameState for itself first: hand it back to guest 1
	var port := int(GameData.load_data("net")["NET"]["port"]) + 31
	_check(_h.host("Janek", port) == OK, "host() failed")
	_g1.join("127.0.0.1:%d" % port, "Ola")
	_g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return _h.players.size() == 3 and _g1gs.net_guest and _g2gs.net_guest), "room did not fill")
	# The wardrobe listens to /root/Net; this process's guest 1 is another Net, so pass its signal on.
	_g1.state_sync.changed.connect(func(): root.get_node("Net").state_sync.changed.emit())

	var cellar: Node = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(cellar)
	current_scene = cellar
	await process_frame
	await process_frame
	var stash: Node = cellar.get_node("Stash")

	# 1. Host and guest, the same frame, the guest looking into the wardrobe: the host is there first.
	await _set_up(1)
	stash.open()
	stash.view.walk._finish(1.0)
	stash.view.choose(ID)
	_check(stash.cupboard.heaps.has(ID), "the guest's wardrobe does not show the sausage")
	stash.use(ID)
	_check(_g1gs.state["bag"].is_empty(), "the guest had the piece before the host answered")
	_hgs.stash_to_bag(ID)
	await _quiet()
	_check(_pieces() == 1 and _hgs.state["bag"] == [ID] and _shelves() == [0, 0, 0], "host vs guest: %d pieces, shelves %s" % [_pieces(), _shelves()])
	_check(not stash.cupboard.heaps.has(ID), "the loser's wardrobe still shows the sausage")
	print("host vs guest: pieces %d, shelves %s" % [_pieces(), _shelves()])
	stash.close()

	# 2. Two guests, the same frame: exactly one.
	await _set_up(1)
	_g1gs.stash_to_bag(ID)
	_g2gs.stash_to_bag(ID)
	await _quiet()
	_check(_pieces() == 1 and _hgs.state["bag"].is_empty() and _shelves() == [0, 0, 0], "guest vs guest: %d pieces, shelves %s" % [_pieces(), _shelves()])
	print("guest vs guest: pieces %d, shelves %s" % [_pieces(), _shelves()])

	# 3. A guest alone gets it, and the open wardrobe shows one less; the host alone gets it at once.
	await _set_up(2)
	stash.open()
	stash.view.walk._finish(1.0)
	stash.view.choose(ID)
	stash.use(ID)
	_check(await _until(func(): return _g1gs.state["bag"] == [ID]), "a guest alone did not get the piece")
	await _quiet()
	_check(_shelves() == [1, 1, 1], "guest alone: shelves %s" % str(_shelves()))
	_check(stash.cupboard.heaps.has(ID) and stash.cupboard.heaps[ID]["drawn"] == 1 and stash.view.walk.focused == ID, "guest alone: the wardrobe did not follow (%s)" % stash.view.walk.focused)
	_check(_hgs.stash_to_bag(ID) and _hgs.state["bag"] == [ID], "the host alone did not get it at once")
	_check(await _until(func(): return _shelves() == [0, 0, 0] and not stash.cupboard.heaps.has(ID)), "the host's take did not empty the guest's shelf")
	stash.close()

	# 4. The bag filled up while the guest waited: the piece goes back onto the shelf.
	await _set_up(1)
	_g1gs.stash_to_bag(ID)
	while _g1gs.bag_fits(ID):
		_g1gs.state["bag"].append("stone" if _g1gs.bag_fits("stone") else ID)
	var full: Array = _g1gs.state["bag"].duplicate()
	await _quiet()
	_check(_g1gs.state["bag"] == full and _shelves() == [1, 1, 1], "full bag: shelves %s" % str(_shelves()))

	# 5. Offline: at once, as before.
	for n: Node in [_g2, _g1, _h]:
		n.leave()
	_g1gs.reset_state()
	_check(_g1gs.stash_to_bag(ID) and _g1gs.state["bag"] == [ID] and _g1gs.count_item(ID) == 1, "offline: the take is not immediate")

	DirAccess.remove_absolute("user://save.json")
	_hgs.free()
	_g2gs.free()
	if _fails.is_empty():
		print("NET STASH OK")
		quit(0)
	else:
		print("NET STASH FAIL: " + "; ".join(_fails))
		quit(1)
