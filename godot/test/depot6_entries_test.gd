# Depot 6 random starts (#1157, scripts/depot6/depot6_entries.gd, data/depot6/entries.json).
#   godot --headless --path godot -s res://test/depot6_entries_test.gd --fixed-fps 60
# Checks: (1) the draw: every spot about as often; a trip draws one, a trip elsewhere clears it; (2) every spot has, at every
# guard place, a route point far enough from it; (3) the real scene at every spot: player, bike, door and cart there and free,
# a way to the east gate, no guard near, bike and cart off the tracks; (4) without a trip still the east gate. Prints "DEPOT6 ENTRIES OK" (exit 0) or
# "DEPOT6 ENTRIES FAIL: <reason>" (exit 1). The room sharing one start is in net_loot_roll_test.gd.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")
const Places := preload("res://scripts/depot6/depot6_guard_places.gd")
const Travel := preload("res://scripts/travel.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const IDS := ["bar", "busStop", "road", "tracksWest", "tracksEast", "garages"]
const GATE := Vector3(31.5, 0.0, 33.0)
const PICKS := 600
const OFF_TRACK_M := 3.0  # bike and cart centres, from the centre line of every track
const TIMEOUT_MS := 60000

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _xz(at: Dictionary) -> Vector2:
	return Vector2(float(at["x"]), float(at["z"]))

func _v(at: Dictionary, y := 0.0) -> Vector3:
	return Vector3(float(at["x"]), y, float(at["z"]))

func _run() -> void:
	await process_frame
	_draw()
	_guard_points()
	Depot6Guards.dog_chance_override = 0.0
	var gs := root.get_node("GameState")
	gs.state["cart_repaired"] = true
	for id: String in IDS:
		await _entry(id)
		gs.state["cart"] = {}
	await _gate()
	if _fails.is_empty():
		print("DEPOT6 ENTRIES OK")
		quit(0)
	else:
		for f in _fails:
			print("DEPOT6 ENTRIES FAIL: ", f)
		quit(1)

# Flat metres from `at` to the nearest track centre line (the segments of data/depot6/tracks.json, not only its points).
func _to_track(at: Vector3) -> Dictionary:
	var p := Vector2(at.x, at.z)
	var best := {"m": INF, "id": ""}
	for t: Dictionary in GameData.load_data("depot6/tracks")["TRACKS"]:
		var pts: Array = t["pts"]
		for i in pts.size() - 1:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, _xz(pts[i]), _xz(pts[i + 1])))
			if d < float(best.m):
				best = {"m": d, "id": t["id"]}
	return best

func _draw() -> void:
	var count := {}
	for i in PICKS:
		var id := Entries.pick()
		count[id] = int(count.get(id, 0)) + 1
	print("DEPOT6 ENTRIES %d picks: %s" % [PICKS, count])
	_check(count.size() == IDS.size(), "picked %s" % [count.keys()])
	for id: String in IDS:
		_check(int(count.get(id, 0)) > 60 and int(count.get(id, 0)) < 140, "%s picked %d of %d" % [id, int(count.get(id, 0)), PICKS])
	# The trip itself (travel.gd): the owner is freed at once, so no scene is loaded.
	var owner := Node.new()
	root.add_child(owner)
	Entries.next = ""
	Travel.go(owner, NetRaid.place_info("depot"))
	_check(IDS.has(Entries.next), "a trip to the depot drew '%s'" % Entries.next)
	Entries.next = "bar"
	Travel.go(owner, NetRaid.place_info("depot"))
	_check(Entries.next == "bar", "travel drew over the host's choice: %s" % Entries.next)
	Travel.go(owner, NetRaid.place_info("kolkhoz"))
	_check(Entries.next == "", "a trip elsewhere left '%s' behind" % Entries.next)
	owner.free()

# The guards' draw must never need its "farthest point" fallback: every spot x every guard place, alone and with a follower.
func _guard_points() -> void:
	var cfg := GameData.load_data("depot6/guards")
	var far := float(cfg["places"]["minStartDistance"])
	var behind := float(cfg["places"]["followerBehind"])
	_check(far == 25.0, "minStartDistance is %s" % far)
	for id: String in IDS:
		var entry := _xz(Entries.find(id)["player"])
		var least := 1000
		var at := ""
		for poi: Dictionary in cfg["pois"]:
			var route: Array = poi["route"]
			var n := 0
			for i in route.size():
				if _xz(route[i]).distance_to(entry) >= far and Places.point_behind(route, i, behind).distance_to(entry) >= far:
					n += 1
			if n < least:
				least = n
				at = poi["id"]
			_check(n > 0, "%s: no start at %s is %.0f m away" % [id, poi["id"], far])
		print("DEPOT6 ENTRIES %-10s fewest starts >= %.0f m: %d (%s)" % [id, far, least, at])

func _build() -> Node3D:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	return b

func _free(b: Node3D) -> void:
	b.queue_free()
	for i in 3:
		await physics_frame

func _wait_guards(b: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	while not b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	_check(b.guards.done, "the guards never came")

# What `body`'s own box or capsule overlaps, lifted a little off the floor.
func _hits(body: CollisionObject3D) -> Array:
	var shape: CollisionShape3D = body.find_children("*", "CollisionShape3D", false, false)[0]
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = shape.global_transform.translated(Vector3(0, 0.05, 0))
	q.collision_mask = WorldLayers.BODY
	q.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(q, 4).map(func(h: Dictionary) -> String: return str((h["collider"] as Node).get_path()))

func _faces(node: Node3D, yaw_deg: float) -> bool:
	return absf(angle_difference(node.global_rotation.y, deg_to_rad(yaw_deg))) < 0.01

func _entry(id: String) -> void:
	var e := Entries.find(id)
	var t0 := Time.get_ticks_msec()
	Entries.next = id
	var b := _build()
	_check(Entries.next == "", "%s: next not used up" % id)
	var player := b.get_node("Player") as CharacterBody3D
	var start := player.global_position
	_check(_flat(start, _v(e["player"])) < 0.01 and _faces(player, e["player"]["yawDeg"]), "%s: player at %s" % [id, start])
	await _wait_guards(b)
	var nearest := INF
	for g: GuardPatrol in b.guards.guards:
		nearest = minf(nearest, _flat(g.global_position, _v(e["player"])))
	_check(b.guards.guards.size() == 4 and nearest >= 24.5, "%s: %d guards, one %.1f m away" % [id, b.guards.guards.size(), nearest])
	for i in 60:
		await physics_frame
	var moved := player.global_position.distance_to(start)
	_check(moved < 0.1, "%s: player moved %.2f m, now %s" % [id, moved, player.global_position])
	_check(_hits(player).is_empty(), "%s: player inside %s" % [id, _hits(player)])
	var bike := b.get_node("RaidRun/Vehicle") as StaticBody3D
	_check(_flat(bike.global_position, _v(e["bike"])) < 0.01 and _faces(bike, e["bike"]["yawDeg"]), "%s: bike at %s" % [id, bike.global_position])
	_check(_hits(bike).is_empty(), "%s: bike inside %s" % [id, _hits(bike)])
	var door := b.get_node("BikeDoor") as Node3D
	_check(door.global_position.distance_to(_v(e["bike"], 1.0)) < 0.01, "%s: the door at %s" % [id, door.global_position])
	_check(door.global_position.distance_to(player.global_position) < 6.0, "%s: the door %.1f m away" % [id, door.global_position.distance_to(player.global_position)])
	var cart := Cart.of(b) as CollisionObject3D
	_check(cart != null, "%s: no cart" % id)
	var cart_m := 0.0
	if cart != null:
		_check(_flat(cart.global_position, _v(e["cart"])) < 0.05 and _faces(cart, e["cart"]["yawDeg"]), "%s: cart at %s" % [id, cart.global_position])
		_check(_hits(cart).is_empty(), "%s: cart inside %s" % [id, _hits(cart)])
		cart_m = _flat(cart.global_position, bike.global_position)
		_check(cart_m <= float(cart.cfg["exitRadiusM"]), "%s: the cart starts %.1f m from the bike, too far to count at the exit" % [id, cart_m])
	var bike_rail := _to_track(bike.global_position)
	var cart_rail := _to_track(cart.global_position) if cart != null else {"m": 0.0, "id": "no cart"}
	_check(float(bike_rail.m) >= OFF_TRACK_M, "%s: bike %.2f m from track %s" % [id, bike_rail.m, bike_rail.id])
	_check(float(cart_rail.m) >= OFF_TRACK_M, "%s: cart %.2f m from track %s" % [id, cart_rail.m, cart_rail.id])
	print("DEPOT6 ENTRIES %-10s nearest track: bike %.1f m (%s), cart %.1f m (%s)" % [id, bike_rail.m, bike_rail.id, cart_rail.m, cart_rail.id])
	var path: PackedVector3Array = b.nav.path(player.global_position, GATE)
	_check(path.size() > 1 and _flat(path[0], player.global_position) < 1.0 and _flat(path[path.size() - 1], GATE) < 1.0,
			"%s: no way to the east gate (%d points, ends %s)" % [id, path.size(), path[path.size() - 1] if path.size() > 0 else Vector3.ZERO])
	var walk := 0.0
	for i in range(1, path.size()):
		walk += path[i - 1].distance_to(path[i])
	print("DEPOT6 ENTRIES %-10s nearest guard %.1f m, moved %.3f m, cart %.1f m from the bike, %.0f m walk to the gate, %d ms" % [
			id, nearest, moved, cart_m, walk, Time.get_ticks_msec() - t0])
	await _free(b)

# No trip (tests, tools/shot.gd, F6): the east gate, as before, and the cart where data/cart.json has it.
func _gate() -> void:
	Entries.next = ""
	var b := _build()
	var player := b.get_node("Player") as Node3D
	_check(_flat(player.global_position, GATE) < 0.01 and _faces(player, 90.0), "default: player at %s" % player.global_position)
	var bike := b.get_node("RaidRun/Vehicle") as Node3D
	_check(_flat(bike.global_position, Vector3(35, 0, 35.5)) < 0.01, "default: bike at %s" % bike.global_position)
	var cart := Cart.of(b) as Node3D
	_check(cart != null and _flat(cart.global_position, Vector3(33.2, 0, 38.2)) < 0.05, "default: cart not at its old place")
	await _wait_guards(b)
	await _free(b)
