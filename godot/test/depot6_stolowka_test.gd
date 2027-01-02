# Depot 6 canteen and baths (#1274): what a guard notices at the canteen's big windows, the canopy beside them, and that the baked
# walls and roofs are in the game.
#   godot --headless --path godot -s res://test/depot6_stolowka_test.gd --fixed-fps 60
# Prints "DEPOT6 STOLOWKA OK" (exit 0) or "DEPOT6 STOLOWKA FAIL: <reason>" (exit 1).
# The five big windows are see-through to a guard's eye (both ways): an unlit man behind the pane shows 0.2 of himself
# (data/stealth.json SEE_THROUGH), with his own torch on as in the open. Every other window of the game stays as it was: whole to the eye.
# All of them stay whole to bodies, and a sound through them is dulled like through a wall.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const HudTicks := preload("res://scripts/npc/hud_ticks.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")

const FACE := 17.5       # the canteen's west wall, outer face (x); the hall is east of it
const OUT_X := 14.5      # 3 m out in the yard
const IN_X := 20.5       # 3 m into the hall
const WALK := 0.5        # noise of a walking man
const CLEAR := 0.3       # m the canopy keeps off every window and sill
const DIM := 0.6         # visibility of a man with no torch standing in some lamp's light

class Posture extends RefCounted:
	var stance := "stand"
	var torch_on := true

class FakePlayer extends Node3D:
	var stealth := Posture.new()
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
	await _no_catch_through_glass()
	await _other_windows()
	await _body()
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

	# Each big window, both ways: his torch off he shows SEE_THROUGH.unlit of what he would in the open, on he shows all of it. The
	# guard's own torch is off for the numbers, then on: the pane lets its beam through like the eye.
	var unlit := float(GameData.load_data("stealth")["SEE_THROUGH"]["unlit"])
	_check(is_equal_approx(unlit, 0.2), "SEE_THROUGH.unlit is %s, the decision says 0.2" % unlit)
	var wins := _big()
	_check(wins.size() == 5, "five big windows wanted, %d" % wins.size())
	var panes := []
	for holder in get_nodes_in_group(SeeThrough.GROUP):
		panes.append_array(holder.get_meta(SeeThrough.PANES))
	_check(panes.size() == 5 and panes.all(func(p: Dictionary) -> bool: return p["axis"] == "z" and is_equal_approx(p["c"].x, FACE)),
			"see-through panes: %s" % str(panes))
	for beam_on: bool in [false, true]:
		_brain.guard.model.set_torch(beam_on)
		await _ticks(3)
		for w: Dictionary in wins:
			var z := float(w["at"])
			var out := _at(OUT_X, z)
			var inside := _at(IN_X, z)
			_check(_open(out + eye, _at(FACE - 0.1, z) + up) and _open(_at(FACE + 0.5, z) + up, inside + up), "window %s: something in the yard or hall stands before it" % z)
			for way: Array in [["from the yard", out, inside], ["from the hall", inside, out]]:
				var name_of := "window %s, %s, his torch %s" % [z, way[0], "on" if beam_on else "off"]
				var seen_by := {}
				for torch: bool in [false, true]:
					_player.stealth.torch_on = torch
					_player.stealth_visibility = 1.0 if torch else DIM
					_player.stealth_light = _player.stealth_visibility
					var r := await _look(way[1], way[2])
					seen_by[torch] = r
					var share := 1.0 if torch else unlit
					_check(r["los"] and int(r["walls"]) == 1, "%s, torch %s: los %s, walls %d" % [name_of, torch, r["los"], r["walls"]])
					var bare: Dictionary = (r["inputs"] as Dictionary).duplicate()
					_check(is_equal_approx(float(bare.get("glass", 1.0)), share) and float(bare["cover"]) == 1.0, "%s, torch %s: glass %s, cover %s" % [name_of, torch, bare.get("glass", 1.0), bare["cover"]])
					bare.erase("glass")
					var plain := float(Sense.perceive(bare)["sight"])
					_check(plain > 0.0 and is_equal_approx(float(r["sight"]), plain * share), "%s, torch %s: sight %.3f, without the glass %.3f" % [name_of, torch, r["sight"], plain])
					_check((float(r["inputs"]["beam"]) > 0.0) == beam_on, "%s: his beam %s" % [name_of, r["inputs"]["beam"]])
					# the tick on the bar turns red exactly when he sees you
					var tick: Variant = Sense.thresholds_for(r["inputs"])["vis"]
					var on_bar := INF if tick == null else HudTicks.vis_on_bar(float(tick), r["inputs"])
					_check((float(r["sight"]) >= 1.0) == (_player.stealth_visibility * 100.0 >= on_bar - 0.001), "%s, torch %s: sight %.2f, tick %s" % [name_of, torch, r["sight"], on_bar])
				if is_equal_approx(z, float(wins[0]["at"])):
					print("%s: sight unlit (vis %.1f) %.2f, torch on %.2f" % [name_of, DIM, seen_by[false]["sight"], seen_by[true]["sight"]])

	# The blank wall between two windows blocks, torch or not; so does a slanted line that goes in through a window and would have
	# to come out through the pier.
	_brain.guard.model.set_torch(true)
	await _ticks(3)
	var blind := []
	for i in [0, 1]:
		var z := (float(wins[i]["at"]) + float(wins[i + 1]["at"])) / 2.0
		blind.append(["wall between windows at %.2f" % z, _at(OUT_X, z), _at(IN_X, z)])
	var edge := float(wins[0]["at"]) + float(wins[0]["w"]) / 2.0   # its north jamb
	blind.append(["slanted into the jamb", _at(FACE - 1.0, edge - 0.1 - 0.75), _at(FACE + 2.0, edge - 0.1 + 1.5)])
	for s2: Array in blind:
		for way: Array in [["from the yard", s2[1], s2[2]], ["from the hall", s2[2], s2[1]]]:
			for torch: bool in [false, true]:
				_player.stealth.torch_on = torch
				_player.stealth_visibility = 1.0 if torch else DIM
				_player.stealth_light = _player.stealth_visibility
				var r := await _look(way[1], way[2])
				_check(not r["los"] and float(r["sight"]) == 0.0, "%s, %s, torch %s: seen through it (%.2f)" % [s2[0], way[0], torch, r["sight"]])
				_check(float(r["inputs"]["beam"]) == 0.0, "%s, %s: his torch lights the man through it" % [s2[0], way[0]])
	_player.stealth.torch_on = true
	_player.stealth_visibility = 1.0
	_player.stealth_light = 1.0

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

# Every other window of the new works buildings, the canteen's kitchen ones and the other halls', is whole to the eye as before:
# a line straight through its middle is stopped, and no pane lets it by. Two of them also through the guard himself.
func _other_windows() -> void:
	var others := 0
	for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
		for w: Dictionary in b["walls"]:
			var faces := Depot6Works.faces(w)
			for win: Dictionary in w.get("windows", []):
				if win.get("sight", false):
					continue
				others += 1
				var ends := []
				for across: float in [faces.x - 0.3, faces.y + 0.3]:
					var y := float(win["sill"]) + float(win["h"]) * 0.5
					ends.append(Vector3(across, y, float(win["at"])) if Depot6Works.axis_of(w) == "z" else Vector3(float(win["at"]), y, across))
				_check(not _brain.call("_through_glass", ends[0], ends[1], _player), "%s %s window at %s lets his eye through" % [b["id"], w["side"], win["at"]])
	_check(others > 20, "only %d other windows found" % others)
	_brain.guard.model.set_torch(true)
	await _ticks(3)
	var eye_h := _brain.guard.eye_position().y - _brain.guard.global_position.y
	var chest_h := float(_brain.cfg["standHeight"])
	# [what, building, side, window index, metres out from each face]
	for row: Array in [["kitchen", "stolowka", "W", 5, 0.8], ["baths", "laznia", "W", 0, 0.8], ["dispatcher's house", "dyspoz", "W", 0, 0.8]]:
		var w: Dictionary = (_building(row[1])["walls"] as Array).filter(func(q: Dictionary) -> bool: return q["side"] == row[2])[0]
		var win: Dictionary = w["windows"][row[3]]
		var faces := Depot6Works.faces(w)
		var y := float(win["sill"]) + float(win["h"]) * 0.5
		var out := Vector3(faces.x - float(row[4]), 0.0, float(win["at"]))
		var inside := Vector3(faces.y + float(row[4]), 0.0, float(win["at"]))
		var r := await _look(out + Vector3.UP * (y - eye_h), inside + Vector3.UP * (y - chest_h))
		_check(not _open(out + Vector3.UP * y, inside + Vector3.UP * y), "%s window: nothing there at all" % row[0])
		_check(not r["los"] and float(r["sight"]) == 0.0 and not (r["inputs"] as Dictionary).has("glass"), "%s window: seen through (%.2f)" % [row[0], r["sight"]])
	print("other windows that stay whole to the eye: %d" % others)

# The pane is still a wall to the man himself: neither walking nor from a metre up does he get through a big window.
func _body() -> void:
	var real := _b.get_node("Player") as CharacterBody3D
	# back among the bodies, standing where it is put (disabled it is out of the physics space)
	real.process_mode = Node.PROCESS_MODE_INHERIT
	real.set_physics_process(false)
	await _ticks(2)
	for w: Dictionary in _big():
		for lift: float in [0.05, 1.0]:
			for side: Array in [[FACE - 0.8, 1.6], [FACE + 1.2, -1.6]]:
				real.global_position = _at(side[0], float(w["at"])) + Vector3.UP * lift
				await _ticks(1)
				_check(real.test_move(real.global_transform, Vector3(side[1], 0.0, 0.0)), "window at %s: the body goes through from x %s at +%s m" % [w["at"], side[0], lift])
	real.global_position = Vector3(0, -50, 0)

# At arm's length with only a pane between (wall 0.4 m) a chasing guard sees him and does not catch him.
func _no_catch_through_glass() -> void:
	if _brain == null:
		return
	for d: SwingDoor in preload("res://scripts/wall_count.gd").doors(self):
		d.set_want(0, true, true)
	_player.stealth.torch_on = true
	_player.stealth_visibility = 1.0
	_player.stealth_light = 1.0
	_player.stealth_noise = 0.0
	for w: Dictionary in _big():
		var z := float(w["at"])
		var r := await _look(_at(FACE - 0.3, z), _at(FACE + 0.7, z))
		_check(r["los"], "window %s, arm's length: not seen, the test proves nothing" % z)
		_check(not bool(_brain.call("_can_reach", _player)), "window %s: his hands reach through the pane" % z)
		_brain.set("state", "chase")
		_brain.set("_target", _player)
		_brain.set("_chase_seen", true)
		_brain.call("_act_chase", 0.01)
		_check(String(_brain.get("state")) != "caught", "window %s: caught through the closed window" % z)
		_brain.set("state", "patrol")
	await _look(_at(OUT_X, 52.0), _at(OUT_X, 53.0))
	_check(bool(_brain.call("_can_reach", _player)), "in the open at 1 m he cannot reach the man")
