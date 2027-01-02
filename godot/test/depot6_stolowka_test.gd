# Depot 6 canteen and baths (#1274): what a guard notices at the canteen's big windows, the canopy beside them, and that the baked
# walls and roofs are in the game.
#   godot --headless --path godot -s res://test/depot6_stolowka_test.gd --fixed-fps 60
# Prints "DEPOT6 STOLOWKA OK" (exit 0) or "DEPOT6 STOLOWKA FAIL: <reason>" (exit 1).
# The glass rule is the one of every baked and steel hall window: see-through to look at, whole in the collider, so a guard sees no
# light and no man through it and a sound through it is dulled like through a wall.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")

const FACE := 17.5       # the canteen's west wall, outer face (x); the hall is east of it
const OUT_X := 14.5      # 3 m out in the yard
const IN_X := 20.5       # 3 m into the hall
const WALK := 0.5        # noise of a walking man
const CLEAR := 0.3       # m the canopy keeps off every window and sill

class FakePlayer extends Node3D:
	var stealth: Variant = null
	var stealth_visibility := 1.0   # lit full: his own torch is on
	var stealth_light := 1.0
	var stealth_noise := 0.0

var _fails: Array[String] = []
var _b: Node3D
var _brain: GuardBrain
var _player: FakePlayer

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_b)
	current_scene = _b
	await _ticks(5)
	_canopy()
	_shapes()
	await _sight()
	if _fails.is_empty():
		print("DEPOT6 STOLOWKA OK")
		quit(0)
		return
	for f in _fails:
		print("DEPOT6 STOLOWKA FAIL: %s" % f)
	quit(1)

func _building(id: String) -> Dictionary:
	return (Depot6Works.data()["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] == id)[0]

func _west() -> Dictionary:
	return (_building("stolowka")["walls"] as Array).filter(func(w: Dictionary) -> bool: return w["side"] == "W")[0]

func _big() -> Array:
	return (_west()["windows"] as Array).filter(func(w: Dictionary) -> bool: return float(w["w"]) > 2.0)

# ---- the canopy over the door ----------------------------------------------------------------------------------

func _canopy() -> void:
	var a: Array = _building("stolowka")["canopies"][0]["a"]
	var look: Dictionary = GameData.load_data("depot6/stolowka_look")["walls"]["stolowka"]["W"]
	var wins: Array = _west()["windows"]
	var least := INF
	for i in wins.size():
		var left := float(wins[i]["at"]) - float(wins[i]["w"]) / 2.0
		# the sills are given from the window's left edge; a window with no entry has a whole one, 7 cm past each side
		var sills: Array = (look["sills"] as Array).filter(func(s: Array) -> bool: return int(s[0]) == i + 1)
		if sills.is_empty():
			sills = [[i + 1, -0.07, float(wins[i]["w"]) + 0.07]]
		var spans := [Vector2(left, left + float(wins[i]["w"]))]
		for s: Array in sills:
			spans.append(Vector2(left + float(s[1]), left + float(s[2])))
		for q: Vector2 in spans:
			var gap := maxf(float(a[0]) - q.y, q.x - float(a[1]))
			least = minf(least, gap)
			_check(gap >= CLEAR - 0.001, "the canopy is %.3f m from window %d or its sill" % [gap, i + 1])
	print("canopy: nearest window or sill %.3f m off" % least)

# ---- the baked walls and roofs ---------------------------------------------------------------------------------

func _count(name_of: String) -> int:
	var n := 0
	for z: Depot6Zone in _b.zones.values():
		n += z.shapes.filter(func(p: Dictionary) -> bool: return p["set"] == name_of).size()
	return n

func _shapes() -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var roofs: Dictionary = GameData.load_data("depot6/works_roofs")
	for row: Array in [["stolowka", ["W", "E", "S", "N"]], ["laznia", ["W", "E", "N"]]]:
		var id := String(row[0])
		var walls: Array = _building(id)["walls"]
		for side: String in row[1]:
			var fit := walls.filter(func(w: Dictionary) -> bool: return w["side"] == side)
			_check(fit.size() == 1 and Depot6Skins.drawn(id, cfg, side, float(fit[0]["c"])), "%s %s is not drawn by its shape" % [id, side])
			var name_of := "works_%s_%s" % [id, side.to_lower()]
			_check(_count(name_of) == 1, "%s: %d shapes stand there" % [name_of, _count(name_of)])
		var shapes: Array = roofs.get(id, {}).get("shapes", [])
		_check(not shapes.is_empty(), "%s has no baked roof" % id)
		for s: Array in shapes:
			var want := shapes.filter(func(q: Array) -> bool: return q[0] == s[0]).size()
			_check(_count(String(s[0])) == want, "%s: %d of %d roof shapes stand there" % [s[0], _count(String(s[0])), want])

# ---- what the guard notices ------------------------------------------------------------------------------------

func _at(x: float, z: float) -> Vector3:
	return Vector3(x, Depot6Relief.at(x, z), z)

# The guard at `from` looks straight at the man at `to`.
func _look(from: Vector3, to: Vector3) -> Dictionary:
	_brain.guard.global_position = from
	_brain.guard.rotation.y = atan2(-(to.x - from.x), -(to.z - from.z))
	_player.global_position = to
	await _ticks(2)
	return _brain.call("_perceive_player", _player)

func _open(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return _b.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _sight() -> void:
	for n in _b.find_children("*", "", true, false):
		if n is GuardBrain or n is DogBrain:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			if n is GuardBrain and _brain == null:
				_brain = n
	_check(_brain != null, "no guard in depot 6")
	if _brain == null:
		return
	var real := _b.get_node("Player") as CharacterBody3D
	real.process_mode = Node.PROCESS_MODE_DISABLED
	real.global_position = Vector3(0, -50, 0)   # out of every ray's way
	_player = FakePlayer.new()
	_player.add_to_group("player")
	_b.add_child(_player)
	for d: SwingDoor in preload("res://scripts/wall_count.gd").doors(self):
		d.set_want(0, true, true)
	var up := Vector3.UP * float(_brain.cfg["standHeight"])
	var eye := Vector3.UP * 1.6

	# The controls first, with his torch on: in the yard and in the hall he sees a lit man 6 m off, and his beam lies on him.
	_brain.guard.model.set_torch(true)
	await _ticks(3)
	for spot: Array in [["yard", OUT_X, 52.0, 58.0], ["hall", IN_X, 52.6, 58.6]]:
		var r := await _look(_at(spot[1], spot[2]), _at(spot[1], spot[3]))
		_check(r["los"] and float(r["sight"]) >= 1.0, "%s: a lit man 6 m off is not seen (%.2f), the test proves nothing" % [spot[0], r["sight"]])
		_check(float(r["inputs"]["beam"]) > 0.0, "%s: his torch beam does not reach the man, the test proves nothing" % spot[0])
		print("control, %s, 6 m: sight %.2f, beam %.2f" % [spot[0], r["sight"], r["inputs"]["beam"]])

	# Each big window, both ways, then the blank wall between the first two and the next two.
	var wins := _big()
	_check(wins.size() == 5, "five big windows wanted, %d" % wins.size())
	var spots := []
	for w: Dictionary in wins:
		spots.append(["window at %s" % w["at"], float(w["at"])])
	for i in [0, 1]:
		var z := (float(wins[i]["at"]) + float(wins[i + 1]["at"])) / 2.0
		spots.append(["wall between windows at %.2f" % z, z])
	for s: Array in spots:
		var z: float = s[1]
		var out := _at(OUT_X, z)
		var inside := _at(IN_X, z)
		# Nothing else stands in the way: only the wall itself can stop the look.
		_check(_open(out + eye, _at(FACE - 0.1, z) + up) and _open(_at(FACE + 0.5, z) + up, inside + up), "%s: something in the yard or hall stands before it" % s[0])
		for way: Array in [["from the yard", out, inside], ["from the hall", inside, out]]:
			var r := await _look(way[1], way[2])
			_check(not r["los"] and float(r["sight"]) == 0.0, "%s, %s: seen through it (%.2f)" % [s[0], way[0], r["sight"]])
			_check(float(r["inputs"]["beam"]) == 0.0, "%s, %s: his torch lights the man through it" % [s[0], way[0]])

	# Through the open door in the same wall he does see in, so the crossing itself is not what blinds him.
	var door: Dictionary = (_west()["openings"] as Array)[0]
	for d: SwingDoor in preload("res://scripts/wall_count.gd").doors(self):
		d.set_want(1, true, true)
	await _ticks(3)
	var seen := await _look(_at(OUT_X, float(door["at"])), _at(IN_X, float(door["at"])))
	_check(seen["los"] and float(seen["sight"]) >= 1.0, "through the open door: a lit man is not seen (%.2f)" % seen["sight"])

	# Ears, without the torch: a step through a window is dulled like through one wall.
	for d: SwingDoor in preload("res://scripts/wall_count.gd").doors(self):
		d.set_want(0, true, true)
	_brain.guard.model.set_torch(false)
	_player.stealth_visibility = 0.0
	_player.stealth_light = 0.0
	_player.stealth_noise = WALK
	await _ticks(3)
	var step := await _look(_at(OUT_X, float(wins[0]["at"])), _at(IN_X, float(wins[0]["at"])))
	_check(is_equal_approx(float(step["inputs"]["muffle"]), Sense.wall_muffle(1)), "a step behind the window: muffle %s" % step["inputs"]["muffle"])
	var free := await _look(_at(OUT_X, 52.0), _at(OUT_X, 58.0))
	print("walking step, 6 m: heard %.2f in the open, %.2f through a window (1 = heard)" % [free["hear"], step["hear"]])
