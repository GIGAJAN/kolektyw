# Headless test of the voltage tester (#1288, fuse_box.gd) on box b1 of depot 6, with and without the tester and with and
# without insulated gloves: the E prompt outside; the name, hint and footer of a live and a dead part (blind they read the
# same but for the item's name); a seeded snatch on the live part; the switch down takes the warnings away; a tester
# arriving mid-raid changes the prompt and the caption you are looking at; a box with nothing live never warns.
#   godot --headless --fixed-fps 60 --path godot -s res://test/voltage_tester_test.gd
# Prints "VOLTAGE TESTER OK" (exit 0) or "VOLTAGE TESTER FAIL: <reason>" (exit 1).
extends SceneTree

const LootRoll := preload("res://scripts/loot_roll.gd")
const GameData := preload("res://scripts/game_data.gd")
const B1 := ["relay_silver", "relay_silver", "circuit_board", "telephone_cable"]
const DEAD := "b1_k1@1"
const LIVE := "b1_k2@1"

var _place: Node3D
var _player: CharacterBody3D
var _box: Node3D
var _gs: Node
var _words: Dictionary

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	DirAccess.remove_absolute("user://save.json")
	Depot6Doors.start_open = true
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "depot"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_gs.state["worldSeed"] = _seed_of_b1()
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _seed_of_b1() -> int:
	var data := LootRoll.data()
	for world_seed in 20000:
		var got := {}
		for e: Dictionary in LootRoll.roll(data, world_seed, 1):
			got[e["id"]] = e["item"]
		if range(4).all(func(i: int) -> bool: return got["b1_k%d@1" % (i + 1)] == B1[i]):
			return world_seed
	return -1

func _fail(why: String) -> void:
	print("VOLTAGE TESTER FAIL: ", why)
	quit(1)

func _wait(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		await physics_frame
		await process_frame

func _open() -> bool:
	Input.action_press("interact")
	await _wait(1.5)
	Input.action_release("interact")
	await _wait(0.8)
	return _box.is_open()

func _point(id: String) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * _box._view.screen.on_picture(id)
	Input.parse_input_event(e)
	await _wait(0.05)

func _button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = root.get_final_transform() * _box._view.screen.on_picture(_box._view.screen.focused)
	Input.parse_input_event(e)

# The caption wraps lines and drops double spaces, so compare word by word.
func _flat(t: String) -> String:
	return " ".join(t.replace("\n", " ").split(" ", false))

# [name, hint, footer] as shown under the box.
func _shown() -> Array:
	return _box._view.caption.lines.slice(0, 3).map(func(l: Label) -> String: return _flat(l.text))

# A full box, healthy arms, switch up.
func _reset(tools: Array) -> void:
	_gs.state["tools"] = tools
	_gs.state["picked"] = {}
	_gs.state["bag"] = []
	_gs.state["health"] = {"arms": 40.0, "legs": 60.0}
	for i in 4:
		_box.respawn_spot("b1_k%d@1" % (i + 1))
	_box.set_live(true)

# The seed whose first roll shocks.
func _shock_seed() -> int:
	var r := RandomNumberGenerator.new()
	for i in 1000:
		r.seed = i
		if r.randf() < float(_box._cfg["power"]["shockChance"]):
			return i
	return 0

func _run() -> void:
	await _wait(0.5)
	_player = _place.get_node("Player") as CharacterBody3D
	_box = _place.get_node("FuseBox_b1") as Node3D
	_words = _box._cfg["words"]
	for g in _place.guards.brains:
		g.set_physics_process(false)
	var front := _box.global_position + _box.global_basis.z * 1.1
	_player.position = Vector3(front.x, 0.02, front.z)
	_player.rotation.y = atan2(_box.global_basis.z.x, _box.global_basis.z.z)
	(_player.get_node("Head") as Node3D).rotation.x = -0.2
	_place.update_cells()
	await _wait(0.6)
	for tester: bool in [true, false]:
		for gloves: bool in [false, true]:
			if not await _case(tester, gloves):
				return
	if not await _arrives():
		return
	if not await _dead_boxes():
		return
	print("VOLTAGE TESTER OK")
	quit(0)

func _no(why: String) -> bool:
	_fail(why)
	return false

func _case(tester: bool, gloves: bool) -> bool:
	var what := "tester %s, gloves %s" % [tester, gloves]
	var tools: Array = []
	if tester:
		tools.append("voltage_tester")
	if gloves:
		tools.append("insulated_gloves")
	_reset(tools)
	await _wait(1.5)
	var prompt: String = _player.interactor.aimed.prompt_text if _player.interactor.aimed != null else ""
	print("%s: prompt outside %s" % [what, var_to_str(prompt)])
	if prompt != _words["promptLive" if tester else "prompt"]:
		return _no("%s: prompt '%s'" % [what, prompt])
	if not await _open():
		return _no("%s: did not open" % what)

	var item: Dictionary = GameData.load_data("items")["ITEMS"]
	var got := {}
	for id: String in [DEAD, LIVE]:
		await _point(id)
		got[id] = _shown()
		print("%s: %s shows %s" % [what, "live" if id == LIVE else "dead", got[id]])
	var name_dead := String(item[_box.parts[DEAD].item_id]["name"])
	var name_live := String(item[_box.parts[LIVE].item_id]["name"])
	var blind := not tester and not gloves
	var hint := String(_words["needTester" if blind else "needScrewdriver"])
	var want_dead := [name_dead, hint, _words["footLive" if blind else "foot"]]
	var want_live := [name_live, hint, _words["footLive" if blind else "foot"]]
	if tester:
		want_live[0] = String(_words["liveTag"]) % name_live
		if not gloves:
			want_live = [want_live[0], _words["needGloves"], _words["footLive"]]
	want_dead = want_dead.map(_flat)
	want_live = want_live.map(_flat)
	if got[DEAD] != want_dead or got[LIVE] != want_live:
		return _no("%s: wanted %s and %s" % [what, want_dead, want_live])

	# a snatch at the live part: bare hands are shocked, gloved ones take it
	await _wait(1.2)
	_box.rng.seed = _shock_seed()
	await _point(LIVE)
	_button(true)
	await _wait(0.1)
	_button(false)
	await _wait(2.0)
	var taken: bool = not _box.parts.has(LIVE)
	var arms: float = _player.health.hp("arms")
	print("%s: snatch on the live part: arms %.0f of 40, taken %s" % [what, arms, taken])
	if taken != gloves or (arms == 40.0) != gloves:
		return _no("%s: snatch gave arms %.0f, taken %s" % [what, arms, taken])

	# switch down: nothing warns
	_box.set_live(false)
	await _point(DEAD)
	var down := _shown()
	print("%s: switch down, dead part shows %s, prompt %s" % [what, down, var_to_str(_box._it.prompt_text)])
	if down != [name_dead, _words["needScrewdriver"], _words["foot"]].map(_flat) or _box._it.prompt_text != _words["prompt"]:
		return _no("%s: still warns with the switch down" % what)
	_box.close(true)
	await _wait(0.3)
	return true

# A friend brings the tester (or throws the switch) while you look.
func _arrives() -> bool:
	_reset([])
	await _wait(1.5)
	var before: String = _box._it.prompt_text
	_gs.state["tools"] = ["voltage_tester"]
	await _wait(0.2)
	print("tester arrives outside: %s -> %s" % [var_to_str(before), var_to_str(_box._it.prompt_text)])
	if before != _words["prompt"] or _player.interactor.aimed.prompt_text != _words["promptLive"]:
		return _no("the prompt did not follow the tester")
	_box.set_live(false)
	await _wait(0.2)
	if _box._it.prompt_text != _words["prompt"]:
		return _no("the prompt did not follow the switch")
	_reset([])
	await _wait(0.5)
	if not await _open():
		return _no("open for the arriving tester")
	await _point(LIVE)
	var blind := _shown()
	_gs.state["tools"] = ["voltage_tester"]
	await _wait(0.2)
	print("tester arrives while looking: %s -> %s" % [blind, _shown()])
	if blind[1] != _words["needTester"] or _shown()[1] != _words["needGloves"]:
		return _no("the caption did not follow the tester")
	_box.close(true)
	return true

# A box with nothing live in it stays quiet under the tester, whatever its switch says.
func _dead_boxes() -> bool:
	_gs.state["tools"] = ["voltage_tester"]
	var seen := 0
	for b: Node3D in _place.find_children("FuseBox_*", "Node3D", false, false):
		if b._listed(b._spec["items"]).any(func(e: Dictionary) -> bool: return bool(e.get("live", false))):
			continue
		seen += 1
		for up: bool in [false, true]:
			b.set_live(up)
			await _wait(0.1)
			if b._it.prompt_text != _words["prompt"]:
				return _no("dead box %s warns with its switch %s" % [b.name, "up" if up else "down"])
	print("dead boxes that stay quiet: %d" % seen)
	return seen > 0 or _no("no dead box in the depot to try")
