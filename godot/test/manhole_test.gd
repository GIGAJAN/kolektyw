# Prising manhole lids on the real car park and PGR (#1128, scripts/manhole.gd): every lid lies flush on the drawn ground with no
# collider; holding E opens it in 4 s with a crowbar and 12 s with bare hands; letting go halfway resets and falls silent; your noise
# while prising and the clang; karma -10 once, lids +1, the lid beside the hole and into an empty bag; hole shown, lid hidden; shut
# again the next game day. Then who hears it (the car park's watchman and dog, the farm's dogs), by their own hearing.
#   godot --headless --path godot --fixed-fps 60 -s res://test/manhole_test.gd        prints "MANHOLE OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Art := preload("res://scripts/manhole_art.gd")
const Karma := preload("res://scripts/karma_logic.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const PLACES := {"carpark": "res://scenes/places/carpark.tscn", "kolkhoz": "res://scenes/places/pgr.tscn"}

var _bad := 0
var _cfg: Dictionary
var _gs: Node
var _place: Node3D
var _player: CharacterBody3D
var _tris := {}

# A friend's stand-in for the ears: only what they read.
class Ears extends Node3D:
	var stealth_noise := 0.0
	var stealth_visibility := 0.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_gs = root.get_node("GameState")
	_cfg = GameData.load_data("manhole_spots")
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await physics_frame
		await process_frame

func _load(id: String) -> void:
	if _place != null:
		_place.queue_free()
		await _wait(0.2)
	_gs.reset_state()
	root.get_node("Places").current = id
	_place = (load(PLACES[id]) as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_no_clock()
	await _wait(1.0)
	_player = _place.get_node("Player")

# The raid's clock stands still: a new day set by hand would send us home in the middle of the next case.
func _no_clock() -> void:
	for n: Node in _place.get_children():
		if n.get_script() == RaidRun:
			n.process_mode = Node.PROCESS_MODE_DISABLED

func _lids() -> Array:
	return _place.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Manhole_"))

# Height of the drawn ground under (x, z): the highest mesh below 0.5 m that is not the manhole's own.
func _ground(x: float, z: float) -> float:
	var best := -INF
	for m: MeshInstance3D in _place.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.visible or String(m.get_path()).contains("/Manhole_") or String(m.get_path()).contains("/Nav"):
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if x < box.position.x or x > box.end.x or z < box.position.z or z > box.end.z or box.position.y > 0.5 or box.end.y < -0.3:
			continue
		if not _tris.has(m.mesh):
			_tris[m.mesh] = m.mesh.generate_triangle_mesh()
		if _tris[m.mesh] == null:
			continue
		var inv := m.global_transform.affine_inverse()
		var hit: Dictionary = _tris[m.mesh].intersect_ray(inv * Vector3(x, 0.5, z), inv.basis * Vector3.DOWN)
		if not hit.is_empty():
			best = maxf(best, (m.global_transform * (hit["position"] as Vector3)).y)
	return best

# The collar neither floats (its outer edge is 4 mm under the origin) nor sinks, and the ground never shows through the hole.
func _check_ground(m: Node3D) -> void:
	var at := m.global_position
	var lo := INF
	var hi := -INF
	for r: float in [0.0, 0.3, 0.4, 0.48]:
		for k in 24:
			var y := _ground(at.x + cos(TAU * k / 24.0) * r, at.z + sin(TAU * k / 24.0) * r)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	var shaft := float(Art._cfg()["shaft"]["y"])
	print("  %-22s y %.3f, drawn ground %.4f .. %.4f" % [m.name, at.y, lo, hi])
	_check(at.y - 0.004 <= lo + 0.001, "%s floats: edge %.4f over ground %.4f" % [m.name, at.y - 0.004, lo])
	_check(at.y + 0.011 >= hi, "%s is sunk: collar %.4f under ground %.4f" % [m.name, at.y + 0.011, hi])
	_check(at.y + shaft > hi, "%s: ground shows through the hole (%.4f, ground %.4f)" % [m.name, at.y + shaft, hi])
	var q := PhysicsShapeQueryParameters3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 0.5
	disc.height = 1.0
	q.shape = disc
	q.transform.origin = at + Vector3.UP * 0.6
	var near := _place.get_world_3d().direct_space_state.intersect_shape(q, 4)
	_check(near.is_empty(), "%s overlaps %s" % [m.name, near.map(func(d: Dictionary) -> String: return String(d["collider"].name))])
	_check(m.find_children("*", "PhysicsBody3D", true, false).is_empty(), "%s brought a collider" % m.name)

# Stands `off` metres south of a spot, looking down at it.
func _look_at(aim: Vector3, off := 0.9, side := Vector3.BACK) -> void:
	var spot := aim + side * off
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(spot.x, aim.y + 0.03, spot.z)
	_player.rotation = Vector3(0, atan2(spot.x - aim.x, spot.z - aim.z), 0)
	_player.reset_physics_interpolation()
	await _wait(0.6)
	var head := _player.get_node("Head") as Node3D
	var eye: Vector3 = (_player.get_node("Head/Camera3D") as Node3D).global_position
	head.rotation.x = atan2(aim.y - eye.y, Vector2(aim.x - eye.x, aim.z - eye.z).length())
	_player.get_node("Head/Camera3D").rotation.x = 0.0
	_player.set("_pitch", head.rotation.x)
	await _wait(0.3)

func _aimed() -> String:
	var a: Variant = _player.get_node("Interactor").get("aimed")
	return "" if a == null else String(a.prompt_text)

func _progress() -> float:
	return float(_player.get_node("Interactor").get("progress"))

func _value() -> float:
	return Karma.value_of(_gs)

# Holds E until the lid is off; returns the seconds it took (-1 = never) and the noise half way.
func _prise(m: Node3D, most: float) -> Array:
	var frames := 0
	var noise := 0.0
	var heard_scrape := false
	Input.action_press("interact")
	while not m.open and frames < int(most * 60.0):
		await physics_frame
		await process_frame
		frames += 1
		if frames == 60:
			noise = _player.stealth.noise
			heard_scrape = m._scrape != null and m._scrape.stream != null
	Input.action_release("interact")
	_check(heard_scrape, "no scraping sound while prising %s" % m.name)
	return [frames / 60.0 if m.open else -1.0, noise]

func _pieces(id: String) -> Array:
	return _gs.dropped_in(id).filter(func(e: Dictionary) -> bool: return e["item"] == "manhole_lid")

func _case(id: String) -> void:
	await _load(id)
	var guards := _place.get_node_or_null("Guards")
	if guards != null:
		guards.process_mode = Node.PROCESS_MODE_DISABLED   # nobody walks into this part
	var lids := _lids()
	_check(lids.size() == (_cfg["places"][id] as Array).size(), "%s: %d lids" % [id, lids.size()])
	print(id)
	for m: Node3D in lids:
		_check_ground(m)
		_check(m.lid.visible and m.hole == null and is_equal_approx(m.lid.position.y, Art.lid_closed_y()), "%s does not start shut" % m.name)
		for off: float in [0.6, 1.4]:  # easy to aim at, close by and at arm's length, from two sides
			for side: Vector3 in [Vector3.BACK, Vector3.RIGHT]:
				await _look_at(m.global_position + Vector3.UP * 0.04, off, side)
				_check(_aimed() == _cfg["words"]["hands"], "%s from %.1f m: '%s'" % [m.name, off, _aimed()])

	# bare hands, let go half way
	var first: Node3D = lids[0]
	await _look_at(first.global_position + Vector3.UP * 0.04)
	var still: float = _player.stealth.noise
	Input.action_press("interact")
	await _wait(6.0)
	var half := _progress()
	var loud: float = _player.stealth.noise
	Input.action_release("interact")
	await _wait(0.5)
	print("  hands, let go at 6 s: ring %.2f, noise %.2f -> %.2f after letting go (standing still %.2f)" % [half, loud, _player.stealth.noise, still])
	_check(absf(half - 0.5) < 0.03 and _progress() == 0.0, "letting go did not reset (%.2f, %.2f)" % [half, _progress()])
	_check(is_equal_approx(loud, 0.6) and _player.stealth.noise < 0.05 and first._scrape == null, "hands noise %.2f, after %.2f" % [loud, _player.stealth.noise])
	_check(not first.open and _value() == 0.0 and _pieces(id).is_empty(), "half a pull did something")

	# bare hands, all the way
	var got: Array = await _prise(first, 14.0)
	await _wait(0.05)
	var clang: float = _player.stealth.noise
	print("  hands: open after %.2f s, noise %.2f, clang %.2f; karma %.0f, lids %d" % [got[0], got[1], clang, _value(), int(_gs.state["karma"]["lids"])])
	_check(absf(got[0] - 12.0) < 0.1, "hands took %.2f s" % got[0])
	_check(is_equal_approx(got[1], 0.6) and is_equal_approx(clang, 1.1), "noise %.2f, clang %.2f" % [got[1], clang])
	_check(_value() == -10.0 and int(_gs.state["karma"]["lids"]) == 1, "karma %.0f" % _value())
	_check(not first.lid.visible and first.hole != null and first.hole.visible, "no hole / the lid still in it")
	_check(root.get_node("Places").last_note == _cfg["words"]["done"], "no note")
	var pieces := _pieces(id)
	_check(pieces.size() == 1 and _gs.is_picked(id, first.spot_id), "%d pieces dropped" % pieces.size())
	await _wait(1.0)
	_check(_player.stealth.noise < 0.05, "still loud a second after")

	# pressing on at the open hole does nothing
	await _look_at(first.global_position + Vector3.UP * 0.04)
	Input.action_press("interact")
	await _wait(1.0)
	Input.action_release("interact")
	_check(_aimed() == "" and _value() == -10.0 and _pieces(id).size() == 1, "the open hole can be prised again")

	# the piece lies 0.85 m away, on the ground, and goes into the empty bag
	var p: Array = pieces[0]["pos"]
	var at := Vector3(p[0], p[1], p[2])
	print("  the lid lies %.2f m from the middle at y %.3f" % [Vector2(at.x - first.global_position.x, at.z - first.global_position.z).length(), at.y])
	_check(absf(at.distance_to(first.global_position) - float(_cfg["dropM"])) < 0.01, "dropped at %s" % at)
	await _look_at(at + Vector3.UP * 0.05, 0.9, (at - first.global_position).normalized())
	_check(_aimed() == "Podnieś: Właz studzienki", "cannot take it: '%s'" % _aimed())
	Input.action_press("interact")
	await _wait(0.1)
	Input.action_release("interact")
	await _wait(0.2)
	_check(_gs.state["bag"] == ["manhole_lid"] and _pieces(id).is_empty(), "bag %s" % [_gs.state["bag"]])
	print("  into an empty bag: %s, %.0f of %.0f kg" % [_gs.state["bag"], _gs.bag_weight(), _gs.bag_capacity()])

	# a crowbar, every other lid
	(_gs.state["tools"] as Array).append("crowbar")
	var stolen := 1
	for m: Node3D in lids.slice(1):
		await _look_at(m.global_position + Vector3.UP * 0.04)
		_check(_aimed() == _cfg["words"]["crowbar"], "prompt with a crowbar: '%s'" % _aimed())
		got = await _prise(m, 6.0)
		await _wait(0.05)
		stolen += 1
		print("  crowbar %s: open after %.2f s, noise %.2f, clang %.2f, karma %.0f" % [m.name, got[0], got[1], _player.stealth.noise, _value()])
		_check(absf(got[0] - 4.0) < 0.1 and is_equal_approx(got[1], 0.9), "crowbar: %.2f s, noise %.2f" % [got[0], got[1]])
		_check(_value() == -10.0 * stolen and int(_gs.state["karma"]["lids"]) == stolen, "karma %.0f after %d" % [_value(), stolen])

	# the same day, coming back: still open; past midnight in the same raid too; coming back the next day: shut again
	await _come_back(id)
	_check(_lids().all(func(m: Node3D) -> bool: return m.open and m.hole != null and not m.lid.visible), "the holes closed on coming back")
	_gs.state["day"] = int(_gs.state["day"]) + 1
	await _wait(0.2)
	_check(_lids().all(func(m: Node3D) -> bool: return m.open and m.hole != null), "a lid came back at midnight before his eyes")
	await _come_back(id)
	_check(_lids().all(func(m: Node3D) -> bool: return not m.open and m.hole == null and m.lid.visible), "not shut again the next day")

func _come_back(id: String) -> void:
	var kept: Dictionary = _gs.state.duplicate(true)
	_place.queue_free()
	_place = null
	await _wait(0.2)
	_place = (load(PLACES[id]) as PackedScene).instantiate()
	_gs.state = kept
	root.add_child(_place)
	current_scene = _place
	_no_clock()
	await _wait(0.5)

# Who hears each lid, by their own hearing (walls and cars counted): "yes" for crowbar / hands / clang.
func _hearing(id: String) -> void:
	await _load(id)
	await _wait(2.0)
	var guards := _place.get_node("Guards")
	guards.process_mode = Node.PROCESS_MODE_DISABLED
	var who: Array = []
	if id == "carpark":
		who.append(["watchman in the booth", guards.brains[0]])
		who.append(["dog at the booth", guards.dogs[0]])
	else:
		for i in guards.dogs.size():
			who.append(["dog " + String(guards.cfg["dogs"]["lairs"][i]["id"]), guards.dogs[i]])
	var ears := Ears.new()
	_place.add_child(ears)
	var heard := {}
	for m: Node3D in _lids():
		ears.global_position = m.global_position + Vector3(0, 0, 0.9)
		for w: Array in who:
			var told: Array = []
			var dist := 0.0
			for level: float in [0.9, 0.6, 1.1]:
				ears.stealth_noise = level
				if w[1] is GuardBrain:
					var r: Dictionary = w[1]._perceive_player(ears)
					dist = r["dist"]
					told.append(float(r["hear"]))
				else:
					var r: Dictionary = w[1].perceive(ears)
					dist = r["dist"]
					told.append(float(r["margin"]))
			if told[2] >= 1.0:
				heard[w[0]] = true
			print("  %-20s %-22s %4.1f m: crowbar x%.2f  hands x%.2f  clang x%.2f  (1 or more = heard)" % [m.name, w[0], dist, told[0], told[1], told[2]])
	# (the farm's lairs and office are all too far; its watchman hears on his round, _wakes)
	_check(id == "kolkhoz" or not heard.is_empty(), "%s: nobody at all hears a lid" % id)

# The real thing at the car park's nearest lid, everybody awake: the watchman in his booth takes notice while the iron scrapes.
func _wakes() -> void:
	await _load("carpark")
	await _wait(8.0)   # past his arrival grace
	var guards := _place.get_node("Guards")
	(_gs.state["tools"] as Array).append("crowbar")
	var m: Node3D = _lids()[0]
	await _look_at(m.global_position + Vector3.UP * 0.04, 0.9, Vector3.RIGHT)
	var brain: GuardBrain = guards.brains[0]
	var was := brain.state
	Input.action_press("interact")
	var states: Array = []
	var top := 0.0
	for i in 210:
		await physics_frame
		await process_frame
		top = maxf(top, brain.hear)
		if not states.has(brain.state):
			states.append(brain.state)
	Input.action_release("interact")
	print("  crowbar 3.5 s at %s: watchman %s -> %s (hearing filled to %.2f), dog %s" % [m.name, was, states, top, guards.dogs[0].state])
	_check(states.any(func(s: String) -> bool: return s != "patrol"), "the watchman took no notice")

	# the farm: its watchman, walking in from the road past the south lid
	await _load("kolkhoz")
	guards = _place.get_node("Guards")
	guards.arrive_in = 0.0
	(_gs.state["tools"] as Array).append("crowbar")
	m = _lids()[0]
	await _look_at(m.global_position + Vector3.UP * 0.04, 0.9, Vector3.RIGHT)
	var far := func() -> float: return Vector2(guards.watchman.global_position.x - m.global_position.x, guards.watchman.global_position.z - m.global_position.z).length()
	var waited := 0.0
	while (not guards.arrived or far.call() > 18.0) and waited < 60.0:
		await _wait(0.5)
		waited += 0.5
	_check(guards.arrived and not guards.brains.is_empty(), "the farm's watchman did not arrive")
	brain = guards.brains[0]
	var from: float = far.call()
	was = brain.state
	Input.action_press("interact")
	states = []
	top = 0.0
	for i in 210:
		await physics_frame
		await process_frame
		top = maxf(top, brain.hear)
		if not states.has(brain.state):
			states.append(brain.state)
	Input.action_release("interact")
	print("  crowbar 3.5 s at %s: farm watchman %.1f m off, %s -> %s (hearing filled to %.2f)" % [m.name, from, was, states, top])
	_check(top > 0.0, "the farm's watchman heard nothing")

func _run() -> void:
	for id: String in PLACES:
		await _case(id)
	for id: String in PLACES:
		await _hearing(id)
	await _wakes()
	print("MANHOLE OK" if _bad == 0 else "MANHOLE FAIL: %d checks" % _bad)
	quit(0 if _bad == 0 else 1)
