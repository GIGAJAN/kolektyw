# Headless test of throwing a stone to lure a guard (#323: scripts/throwing.gd, thrown_stone.gd, stone_sound.gd, depot6_surface.gd,
# GuardBrain.hear_point, data/throwing.json, data/depot6/stones.json).
#   godot --headless --path godot -s res://test/throwing_test.gd
# Cases: (0) the numbers: launch speed lands where asked, loudness order of floors, the three impact sounds, the key, the item and
# the stones on the map; (1) a held key winds up (stone in hand), letting go throws one stone from the bag; a tap flies a few metres,
# a full hold about 15 m, never more; (2) a stone on a metal plate is loud, on grass quiet; (3) a guard 16 m from a metal landing
# turns, walks to the spot and goes back (check -> return); the same guard ignores a stone on grass, one 40 m away, one behind a wall,
# and a chase; (4) depot 6: the floor map says rails are metal and the field is grass.
# (5) a third entry in ITEMS, added here only, is thrown with no code of its own (#753).
# Prints "THROWING OK" (exit 0) or "THROWING FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Controls := preload("res://scripts/controls.gd")
const StoneSound := preload("res://scripts/stone_sound.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

var _fails: Array[String] = []
var _root: Node3D
var _player: CharacterBody3D
var _throwing: Throwing
var _wall: StaticBody3D
var _gs: Node
var _dt := 1.0 / 60.0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("THROWING OK")
		quit(0)
	else:
		for f in _fails:
			printerr("THROWING FAIL: " + f)
		quit(1)

func _run() -> void:
	_gs = root.get_node("GameState")
	_pure()
	await _build_world()
	await _case_hold_and_throw()
	await _case_surfaces()
	await _case_guards()
	await _case_depot6_floor()
	await _case_new_entry()
	_finish()

# ---- 0. numbers ---------------------------------------------------------------------------------------------------

func _pure() -> void:
	var c: Dictionary = GameData.load_data("throwing")["THROW"]
	var g := float(c["gravity"])
	for e in [8.0, 25.0, 45.0, 55.0]:
		for r in [3.0, 9.0, 15.0]:
			var v := Throwing.speed_for(r, deg_to_rad(e), 1.5, g)
			var vy := v * sin(deg_to_rad(e))
			var x := v * cos(deg_to_rad(e)) / g * (vy + sqrt(vy * vy + 2.0 * g * 1.5))
			_check(absf(x - r) < 0.02, "launch speed for %.0f m at %.0f deg lands at %.2f m" % [r, e, x])
	_check(float(c["maxRange"]) == 15.0 and float(c["minRange"]) < float(c["maxRange"]), "range should be 15 m at most")
	var lv := func(s: String) -> float: return float(Throwing.impact_row(s)["level"])
	_check(lv.call("metal") > lv.call("concrete") and lv.call("concrete") > lv.call("dirt") and lv.call("dirt") >= lv.call("grass") and lv.call("grass") > 0.0, "floors should be loud in the order metal > concrete > dirt >= grass")
	_check(lv.call("nonsense") == lv.call("concrete"), "an unknown floor counts as concrete")
	var lens := {}
	for k in StoneSound.KINDS:
		var s := StoneSound.stream(k)
		_check(s != null and s.data.size() > 2000, "the %s impact sound was not made" % k)
		lens[k] = s.data.size()
	_check(lens["metal"] > lens["hard"] and lens["hard"] > lens["soft"], "a metal ring should be longer than a knock, a knock than a thud")
	_check(StoneSound.stream("metal") == StoneSound.stream("metal"), "the sound is made once and kept")
	for k in c["impact"].keys():
		if not String(k).begins_with("_"):
			_check(StoneSound.KINDS.has(String(c["impact"][k]["sound"])), "impact sound of %s is unknown" % k)
			_check(GameData.load_data("stealth")["SURFACES"].has(k), "%s is not a stealth.json floor" % k)
	var key := Controls.default_key("throw")
	_check(key != 0, "the throw key is not in controls.json")
	for d in Controls.defs():
		if String(d["id"]) != "throw":
			_check(Controls.default_key(String(d["id"])) != key, "the throw key is also used by %s" % d["id"])
	var item: Dictionary = GameData.load_data("items")["ITEMS"]["stone"]
	_check(float(item["weightKg"]) <= 0.5, "a stone should weigh little")
	var stones: Array = GameData.load_data("depot6/stones")["depot"]
	_check(stones.size() >= 5, "only %d stones on depot 6" % stones.size())
	for s in stones:
		_check(s["item"] == "stone", "stones.json lists %s" % s["item"])

# ---- the world --------------------------------------------------------------------------------------------------

func _box(pos: Vector3, size: Vector3, surface := "") -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	if surface != "":
		b.set_meta("surface", surface)
	_root.add_child(b)
	return b

func _build_world() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))                      # the floor: no tag = concrete
	_box(Vector3(0, 0.0, 26), Vector3(6, 0.1, 6), "metal")              # a steel plate 14 m in front of the thrower at (0, 40)
	_box(Vector3(-30, 0.0, 26), Vector3(6, 0.1, 6), "grass")            # a lawn
	_wall = _box(Vector3(100, 2, 18), Vector3(14, 4, 0.4))               # parked away; moved between guard and plate in case 3
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-55, 0, -55), Vector3(55, 0, -55), Vector3(55, 0, 55), Vector3(-55, 0, 55)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	_player = CharacterBody3D.new()
	_player.position = Vector3(0, 0, 40)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 1.6, 0)
	_player.add_child(cam)
	_root.add_child(_player)
	_throwing = Throwing.new()
	_player.add_child(_throwing)
	_throwing.setup(_player, cam)
	for i in 5:
		await physics_frame

func _bag_stones() -> int:
	var n := 0
	for id in _gs.state["bag"]:
		if id == "stone":
			n += 1
	return n

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Throws with `charge` seconds of holding from `pos` facing `yaw`; waits for it to land (null if it never did).
func _throw(pos: Vector3, yaw: float, charge: float, pitch := 0.0) -> ThrownStone:
	_player.global_position = pos
	_player.rotation.y = yaw
	(_player.get_node("Camera3D") as Camera3D).rotation.x = deg_to_rad(pitch)
	_gs.state["bag"].append("stone")
	_check(_throwing.begin(), "begin() refused with a stone in the bag")
	_throwing.charge = charge
	var s := _throwing.release() as ThrownStone
	if s == null:
		_check(false, "release() threw nothing")
		return null
	for i in 400:
		await physics_frame
		if s.has_landed:
			return s
	_check(false, "the stone never landed")
	return null

# ---- 1. hold, wind up, throw ---------------------------------------------------------------------------------------

func _case_hold_and_throw() -> void:
	_gs.state["bag"].clear()
	_check(not _throwing.begin(), "with no stone in the bag there is nothing to wind up")
	_check(not _throwing._hand_of("stone").visible, "no stone should show in the hand with none in the bag")
	_gs.bag_add("stone")
	_gs.bag_add("stone")
	_check(_throwing.begin() and _throwing.holding, "could not start winding up")
	_check(_throwing._hand_of("stone").visible, "the stone should be visible in the hand while holding")
	_throwing.charge = 0.5
	var mid := _throwing.power()
	_throwing.charge = 9.0
	_check(mid > 0.0 and mid < 1.0 and _throwing.power() == 1.0, "power should grow with the hold and stop at 1")
	_throwing.cancel()
	_check(not _throwing.holding and _bag_stones() == 2, "cancel should keep the stone")
	_throwing._wait_release = false
	# through the real key: press, hold 0.4 s, let go
	Controls.register()
	_check(InputMap.has_action("throw"), "the throw action is not registered")
	Input.action_press("throw")
	for i in 24:
		await physics_frame
		await process_frame
	_check(_throwing.holding and _throwing._hand_of("stone").visible, "holding the key should wind up with the stone in the hand")
	var thrown: Array = []
	_throwing.thrown.connect(func(s): thrown.append(s))
	Input.action_release("throw")
	for i in 3:
		await process_frame
	_check(not _throwing.holding and thrown.size() == 1, "letting go should throw (%d thrown)" % thrown.size())
	_check(_bag_stones() == 1, "one stone should leave the bag, %d left of 2" % _bag_stones())
	_check(not _throwing._hand_of("stone").visible, "the hand should be empty after the throw")
	if thrown.size() == 1:
		var s := thrown[0] as ThrownStone
		for i in 400:
			await physics_frame
			if s.has_landed:
				break
		_check(s.has_landed, "the key throw never landed")
	_gs.state["bag"].clear()
	# range: tap < full hold <= 15 m + a little for the height of the hand
	var tap := await _throw(Vector3(0, 0, 40), 0.0, 0.0)
	var full := await _throw(Vector3(0, 0, 40), 0.0, 5.0)
	if tap != null and full != null:
		var d_tap := _flat(tap.land_pos, _player.global_position)
		var d_full := _flat(full.land_pos, _player.global_position)
		_check(d_tap > 2.0 and d_tap < 5.0, "a tap flew %.1f m (want 3 +- 1)" % d_tap)
		_check(d_full > 13.5 and d_full <= 16.0, "a full hold flew %.1f m (want about 15, never over 16)" % d_full)
		_check(full.land_pos.z < tap.land_pos.z, "a longer hold should land farther")
		_check(absf(full.land_pos.x) < 0.5, "it should fly where you look (x off by %.2f)" % full.land_pos.x)
	var down := await _throw(Vector3(0, 0, 40), 0.0, 5.0, -80.0)   # looking at your feet still throws forward
	if down != null:
		_check(_flat(down.land_pos, _player.global_position) > 10.0, "looking down threw only %.1f m" % _flat(down.land_pos, _player.global_position))
	var up := await _throw(Vector3(0, 0, 40), 0.0, 5.0, 80.0)      # looking at the sky does not drop it on your head
	if up != null:
		_check(_flat(up.land_pos, _player.global_position) > 8.0, "looking up threw only %.1f m" % _flat(up.land_pos, _player.global_position))
	_check(_bag_stones() == 0, "the test threw four stones it had put in itself")

# ---- 2. what it lands on ------------------------------------------------------------------------------------------

func _case_surfaces() -> void:
	var metal := await _throw(Vector3(0, 0, 40), 0.0, 5.0)
	var grass := await _throw(Vector3(-30, 0, 40), 0.0, 5.0)
	var floor_ := await _throw(Vector3(50, 0, 40), 0.0, 5.0)
	if metal != null:
		_check(metal.land_surface == "metal" and metal.land_level == 1.0, "plate: %s %.2f" % [metal.land_surface, metal.land_level])
	if grass != null:
		_check(grass.land_surface == "grass" and grass.land_level < 0.2, "lawn: %s %.2f" % [grass.land_surface, grass.land_level])
	if floor_ != null:
		_check(floor_.land_surface == "concrete" and floor_.land_level == 0.6, "bare floor: %s %.2f" % [floor_.land_surface, floor_.land_level])
	# a stone thrown off the edge of the world makes no noise and goes away
	_player.global_position = Vector3(0, 0, 55)
	_gs.state["bag"].append("stone")
	_throwing.begin()
	_throwing.charge = 5.0
	var lost := _throwing.release() as ThrownStone
	for i in 400:
		await physics_frame
		if lost == null or not is_instance_valid(lost) or lost.has_landed:
			break
	_check(lost == null or not is_instance_valid(lost) or lost.is_queued_for_deletion() or lost.has_landed, "a stone flew on forever")

# ---- 3. the guard's ears ---------------------------------------------------------------------------------------------

class Rig:
	var guard: GuardPatrol
	var brain: GuardBrain
	var seen: Array[String] = []

func _guard_at(pos: Vector3) -> Rig:
	var cfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var r := Rig.new()
	r.guard = GuardPatrol.create(def, cfg["tuning"], true)
	_root.add_child(r.guard)
	r.guard.drive_enabled = false
	r.brain = GuardBrain.attach(r.guard)
	r.brain.set_physics_process(false)
	r.brain.cfg["arrivalGrace"] = 0.0
	r.brain.state_changed.connect(func(_a, b): r.seen.append(b))
	return r

func _stepper(r: Rig, secs: float, done := Callable()) -> float:
	var t := 0.0
	while t < secs:
		r.guard.step(_dt)
		r.guard.model.advance(_dt)
		r.brain.tick(_dt, [])
		t += _dt
		if done.is_valid() and done.call():
			return t
	return -1.0

func _case_guards() -> void:
	for i in 3:
		await physics_frame
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while NavigationServer3D.map_get_iteration_id(map) == 0 and n < 120:
		await physics_frame
		n += 1
	var near := _guard_at(Vector3(0, 0, 10))     # 16 m from the plate
	var lawn_guard := _guard_at(Vector3(-30, 0, 5))   # 21 m from the lawn
	var far := _guard_at(Vector3(40, 0, -30))      # 60 m away from everything
	for i in 3:
		await physics_frame
	_stepper(near, 0.5)
	_stepper(lawn_guard, 0.5)
	_stepper(far, 0.5)
	_check(near.brain.state == "patrol", "the test guard should be on patrol, is %s" % near.brain.state)
	# a wall between him and the plate: a stone behind a wall at 16 m is dulled below what he hears
	_wall.position = Vector3(0, 2, 18)
	var behind := await _throw(Vector3(0, 0, 40), 0.0, 5.0)
	_check(behind != null and near.brain.state == "patrol", "a stone behind a wall should not turn him (is %s)" % near.brain.state)
	_wall.position = Vector3(100, 2, 18)
	# a stone on grass 21 m away, and a loud one 60 m away: nothing
	var on_grass := await _throw(Vector3(-30, 0, 40), 0.0, 5.0)
	_check(on_grass != null and lawn_guard.brain.state == "patrol", "a stone on grass should not turn a guard 21 m away (is %s)" % lawn_guard.brain.state)
	_check(near.brain.state == "patrol", "the guard at the plate heard the lawn stone 30 m off (%s)" % near.brain.state)
	# the plate: he hears it, goes there, looks, goes back
	var hit := await _throw(Vector3(0, 0, 40), 0.0, 5.0)
	_check(hit != null and near.brain.state == "check", "a stone on metal 16 m away should send him to check (is %s)" % near.brain.state)
	_check(far.brain.state == "patrol", "a guard 60 m away heard a stone (%s)" % far.brain.state)
	if hit != null:
		var reached := _stepper(near, 30.0, func(): return _flat(near.guard.global_position, hit.land_pos) < 2.5)
		_check(reached > 0.0, "he never walked to where the stone landed (at %s, stone %s)" % [near.guard.global_position, hit.land_pos])
		var back := _stepper(near, 40.0, func(): return near.brain.state == "return" or near.brain.state == "patrol")
		_check(back > 0.0 and near.seen.has("check"), "after looking he should head back to his beat (saw %s)" % str(near.seen))
	# busy chasing: he does not turn; cuffed: no
	far.brain.set_state("chase")
	_check(not far.brain.hear_point(Vector3(40, 0, -29), 1.0) and far.brain.state == "chase", "a chasing guard should ignore a noise")
	far.brain.set_state("caught")
	_check(not far.brain.hear_point(Vector3(40, 0, -29), 1.0) and far.brain.state == "caught", "a guard cuffing someone should ignore a noise")
	# a second stone while he is checking: he goes to the newer one
	var two := _guard_at(Vector3(20, 0, 0))
	for i in 3:
		await physics_frame
	_stepper(two, 0.5)
	_check(two.brain.hear_point(Vector3(20, 0, 12), 1.0) and two.brain.state == "check", "a near loud noise should send him to check")
	_stepper(two, 1.0)
	_check(two.brain.hear_point(Vector3(30, 0, -5), 1.0) and two.brain.state == "check", "a newer noise while checking should turn him to it")
	_check(Vector2(two.brain._check_pos.x - 30.0, two.brain._check_pos.z + 5.0).length() < 0.1, "he should be heading for the newer noise")

# ---- 4. depot 6 floors ----------------------------------------------------------------------------------------------

func _case_depot6_floor() -> void:
	var s := Depot6Surface.new()
	_root.add_child(s)
	await process_frame
	var trk: Array = GameData.load_data("depot6/tracks")["TRACKS"]
	var main: Dictionary
	for t in trk:
		if t["id"] == "main":
			main = t
	var half := float(GameData.load_data("depot6/shells")["tracks"]["gauge"]) * 0.5
	var mid: Dictionary = main["pts"][75]
	_check(s.surface_at(Vector3(mid["x"], 0.0, float(mid["z"]) + half)) == "metal", "a rail of the main track should be metal")
	_check(s.surface_at(Vector3(mid["x"], 0.0, float(mid["z"]))) == "gravel", "between the rails of an open track is ballast (gravel)")
	_check(s.surface_at(Vector3(60.0, 0.0, 5.0)) == "grass", "the open field is grass, was %s" % s.surface_at(Vector3(60.0, 0.0, 5.0)))
	_check(s.surface_at(Vector3(60.0, 2.0, 5.0)) == "concrete", "high above the ground it is an indoor floor")
	_check(s.surface_at(Vector3(-12.0, 0.0, 60.0)) == "dirt", "the works yard is dirt, was %s" % s.surface_at(Vector3(-12.0, 0.0, 60.0)))
	_check(s.surface_at(Vector3(15.0, 0.0, 40.0)) == "concrete", "the ring road is concrete, was %s" % s.surface_at(Vector3(15.0, 0.0, 40.0)))
	_check(s.surface_at(Vector3(21.0, 0.0, 40.0)) == "concrete", "the gatehouse is concrete")
	s.queue_free()
	await _case_depot6_stones()

# The stones of the real depot 6: all there, on open ground, in the bag when picked up, and the floor map and tags are wired in.
func _case_depot6_stones() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	for i in 3:
		await physics_frame
	var spots: Array = GameData.load_data("depot6/stones")["depot"]
	var node := b.get_node_or_null("Stones")
	_check(node != null and node.get_child_count() == spots.size(), "depot 6 should have %d stones on the ground" % spots.size())
	var rects := []
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		var r: Dictionary = it["rect"]
		rects.append(Rect2(float(r["x0"]) - 0.6, float(r["z0"]) - 0.6, float(r["x1"]) - float(r["x0"]) + 1.2, float(r["z1"]) - float(r["z0"]) + 1.2))
	var space := b.get_world_3d().direct_space_state
	if node != null:
		for st in node.get_children():
			_check(st is PickupScript and st.item_id == "stone", "a stone spot is not a stone pickup")
			var p: Vector3 = st.position
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p + Vector3(0, -2, 0), 1)
			var hit := space.intersect_ray(q)
			_check(not hit.is_empty() and float((hit["position"] as Vector3).y) < 0.2, "stone %s does not lie on open ground (hit %s)" % [st.spot_id, str(hit.get("position"))])
			for r in rects:
				_check(not (r as Rect2).has_point(Vector2(p.x, p.z)), "stone %s lies inside a building" % st.spot_id)
		var first := node.get_child(0)
		_gs.state["bag"].clear()
		first.call("_on_used")
		_check(_bag_stones() == 1, "picking up a stone should put it in the bag")
	_check(b.get_node_or_null("Surface") != null and not get_nodes_in_group("surface_map").is_empty(), "the depot 6 floor map is not in the scene")
	var tagged := 0
	for zn in ["rolling", "tracks", "fences"]:
		var body = b.zone_nodes[zn].get_node_or_null("Colliders") if b.zone_nodes.has(zn) else null
		if body != null and String(body.get_meta("surface", "")) == "metal":
			tagged += 1
	_check(tagged >= 2, "wagons and track fittings should be tagged metal (%d zones are)" % tagged)
	b.queue_free()

# ---- 5. a new throwable is only data -------------------------------------------------------------------------------

func _case_new_entry() -> void:
	var items: Dictionary = GameData.load_data("throwing")["ITEMS"]
	items["dummy"] = {"order": 3, "loudness": {"factor": 0.5, "min": 0.4}, "sound": "soft", "volume": 0.5, "size": [0.05, 0.03, 0.05],
		"handScale": 0.5, "reacts": ["guard"], "maxRange": 8}
	_gs.state["bag"] = ["dummy"]
	_player.global_position = Vector3(50, 0, 40)
	_check(_throwing.begin("dummy") and _throwing._hand_of("dummy").visible, "a new ITEMS entry should be in the hand")
	_throwing.charge = 5.0
	var s := _throwing.release() as ThrownStone
	_check(s != null and _gs.state["bag"].is_empty(), "the new thing should leave the bag and fly")
	if s != null:
		for i in 400:
			await physics_frame
			if s.has_landed:
				break
		_check(s.has_landed and s.land_level == 0.4, "its loudness is floor x factor, never under min (%.2f)" % s.land_level)
		var d := _flat(s.land_pos, _player.global_position)
		_check(d > 7.0 and d < 9.0, "its own maxRange (8 m) should apply, flew %.1f m" % d)
	items.erase("dummy")
