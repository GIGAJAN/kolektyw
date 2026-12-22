# Headless test of #822: a save made in a place that has left the game (the old test building) loads in the cellar and
# what lay there is forgotten; what lies in places that are still there stays. Does not register the test fixture.
#   godot --headless --path godot -s res://test/removed_place_test.gd
# Prints "REMOVED PLACE OK" (exit 0) or "REMOVED PLACE FAIL: <reason>" (exit 1).
extends SceneTree

const GONE := "testBuilding"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("GameState")
	root.get_node("Places").autostart = false
	gs.reset_state()
	gs.state["place"] = GONE
	gs.state["picked"] = {GONE: ["it1"], "depot": ["a"]}
	gs.state["dropped"] = {GONE: [{"uid": "d1", "item": "medal", "pos": [0, 0, 0]}], "cellar": [{"uid": "d1", "item": "medal", "pos": [0, 0, 0]}]}
	gs.state["confiscated"] = {GONE: ["medal"], "depot6": ["medal"]}
	if not gs.save_game():
		return _fail("save_game failed")
	gs.reset_state()
	if not gs.load_game():
		return _fail("load_game failed")
	if gs.state["place"] != "cellar":
		return _fail("place %s, expected cellar" % gs.state["place"])
	var got := [(gs.state["picked"] as Dictionary).keys(), (gs.state["dropped"] as Dictionary).keys(), (gs.state["confiscated"] as Dictionary).keys()]
	if got != [["depot"], ["cellar"], ["depot6"]]:
		return _fail("keys left: %s" % str(got))
	DirAccess.remove_absolute("user://save.json")
	print("REMOVED PLACE OK (%s -> cellar, its picked / dropped / confiscated gone, the others kept)" % GONE)
	quit(0)

func _fail(reason: String) -> void:
	print("REMOVED PLACE FAIL: " + reason)
	quit(1)
