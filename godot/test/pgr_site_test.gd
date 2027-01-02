# The collective farm raid place (#855): the map entry and its night rules, the scene and its parts, block-outs with colliders that match
# the data's footprints, a free walk from the vehicle to the cowshed door and the far fence, no way off the site, and the way home.
#   godot --headless --path godot --fixed-fps 60 -s res://test/pgr_site_test.gd        prints "PGR SITE OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Travel := preload("res://scripts/travel.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const PlacesScript := preload("res://scripts/places.gd")

var _bad := 0
var _cfg: Dictionary
var _player: CharacterBody3D
var _places: Node
var _gs: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = GameData.load_data("pgr/site")
	var entry: Dictionary = root.get_node("Net").raid.place_info("kolkhoz")
	_check(entry.get("scene") == "pgr" and entry.get("raid", false) and entry.get("name") == "PGR", "map entry: %s" % entry)
	_check(NightGate.has_rule("kolkhoz") and NightGate.wait_text("kolkhoz", _gs, Travel.minutes_for(entry, _gs)) != "", "no night rule / waiting")
	_check(RaidRunScript.duration_for("kolkhoz") == RaidRunScript.duration_for("depot"), "raid length differs from the depot")

	# the map's own way there
	await _places.go(PlacesScript.home_id)
	var day_before := NightGate.abs_now(_gs)
	Travel.go(current_scene, entry, 0.05, 0.05)
	for i in 600:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("pgr.tscn"):
			break
	if current_scene == null or not current_scene.scene_file_path.ends_with("pgr.tscn"):
		_check(false, "the trip did not arrive")
		return _end()
	var place := current_scene as Node3D
	await _ticks(40)
	_check(_places.current == "kolkhoz", "current place is %s" % _places.current)
	_check(NightGate.abs_now(_gs) - day_before > Travel.minutes_for(entry, _gs), "no waiting until night")
	for p: String in ["Ground", "Road", "Cowshed/Look/Wall", "Cowshed/LampPost/Light", "Lamp1", "Lamp2", "Lamp3", "DarkEdge/Wood", "RaidRun/Vehicle", "BikeDoor", "ExitMarkers", "Loot", "RetroPass"]:
		_check(place.has_node(p), "missing part " + p)
	_player = place.get_node("Player")
	_check(absf(_player.global_position.y - float(_cfg["floor"])) < 0.03, "player at y %.3f" % _player.global_position.y)
	_footprints(place)
	_walks(place)

	# home through the vehicle
	_gs.state["bag"] = ["medal"]
	var run := place.get_node("RaidRun")
	_check(bool(run.get("running")) and float(run.get("remaining")) > 1700.0, "the raid clock does not run")
	var door := place.get_node("BikeDoor")
	door.call("use")
	for i in 900:
		await physics_frame
		if _places.current == PlacesScript.home_id and not _places.fading:
			break
	_check(_places.current == PlacesScript.home_id and _gs.state["place"] == PlacesScript.home_id, "home is not where we ended: %s" % _places.current)
	_check(_gs.state["bag"] == ["medal"], "the bag did not come home: %s" % [_gs.state["bag"]])
	_check(String(_places.last_note).begins_with("Przywiozłeś: 1"), "no end-of-raid note: %s" % _places.last_note)
	_end()

func _end() -> void:
	print("PGR SITE OK" if _bad == 0 else "PGR SITE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# Every building has colliders, and together they fill exactly the footprint and height the data lists.
func _footprints(place: Node3D) -> void:
	for b: Dictionary in _cfg["buildings"]:
		var body := place.get_node_or_null("B_" + String(b["id"]))
		if body == null or body.get_child_count() == 0:
			_check(false, "no collider for " + String(b["id"]))
			continue
		var box := AABB()
		var first := true
		for c: CollisionShape3D in body.get_children():
			var a := c.global_transform * c.shape.get_debug_mesh().get_aabb()
			box = a if first else box.merge(a)
			first = false
		var f: Array = b["foot"]
		var got := [box.position.x, box.end.x, -box.end.z, -box.position.z, box.end.y]
		var want := [f[0], f[1], f[2], f[3], b["h"]]
		for i in 5:
			_check(absf(float(got[i]) - float(want[i])) < 0.05, "%s: colliders %s, table %s" % [b["id"], got, want])
		print("  %-30s %5.1f x %4.1f x %4.1f m" % [b["name"], f[1] - f[0], f[3] - f[2], b["h"]])

# The body swept along a path in plan metres: true = nothing in the way.
func _free(path: Array) -> bool:
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var t := Transform3D(Basis.IDENTITY, Vector3(a.x, 0.17, -a.y))  # above the cowshed's 0.15 pad
		var hit := KinematicCollision3D.new()
		if _player.test_move(t, Vector3(b.x - a.x, 0, a.y - b.y), hit):
			print("  blocked %s -> %s by %s at %s" % [a, b, hit.get_collider().name, hit.get_position()])
			return false
	return true

func _walks(place: Node3D) -> void:
	var marker := (place.get_node("Spawn") as Node3D).position
	var spawn := Vector2(marker.x, -marker.z)
	var door_x := float(_cfg["cowshed"]["at"][0]) + 2.4  # the open half of the sample's gate
	_check(_free([spawn, Vector2(20, 12), Vector2(20, 41), Vector2(door_x, 41), Vector2(door_x, 44), Vector2(door_x, 48.5)]), "vehicle -> gate -> cowshed door")
	_check(_free([spawn, Vector2(20, 12), Vector2(20, 41), Vector2(33, 41), Vector2(33, 79.4)]), "vehicle -> far fence")
	# off the site: from inside, straight out on every side, at several places (jump height too)
	var out := [[Vector2(2, 14), Vector2(-6, 0)], [Vector2(2, 44), Vector2(-6, 0)], [Vector2(108, 45), Vector2(6, 0)], [Vector2(108, 75), Vector2(6, 0)],
		[Vector2(33, 78), Vector2(0, 6)], [Vector2(100, 76), Vector2(0, 6)], [Vector2(5, 12), Vector2(0, -6)], [Vector2(70, 12), Vector2(0, -6)],
		[Vector2(10, 5), Vector2(-6, 0)], [Vector2(30, 5), Vector2(6, 0)], [Vector2(20, 2), Vector2(0, -6)], [Vector2(28, 2), Vector2(0, -6)]]
	for o: Array in out:
		var a: Vector2 = o[0]
		var d: Vector2 = o[1]
		for y: float in [0.1, 1.5, 4.0]:
			_check(_player.test_move(Transform3D(Basis.IDENTITY, Vector3(a.x, y, -a.y)), Vector3(d.x, 0, -d.y)), "left the site from %s going %s at height %.1f" % [a, d, y])
	# and nowhere along the whole edge is there a hole: sweep the line just outside
	var w := float(_cfg["size"][0])
	var top := float(_cfg["size"][1])
	var s := float(_cfg["fence"]["south"])
	var g: Array = _cfg["fence"]["gate"]
	var fo: Dictionary = _cfg["forecourt"]
	var ring := [Vector2(g[0], s), Vector2(0, s), Vector2(0, top), Vector2(w, top), Vector2(w, s), Vector2(g[1], s), Vector2(fo["x"][1], s),
		Vector2(fo["x"][1], fo["south"]), Vector2(fo["x"][0], fo["south"]), Vector2(fo["x"][0], s)]
	var space := place.get_world_3d().direct_space_state
	var holes := 0
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		if (i == 5) or (i == 9):  # the two pieces of the south line inside the walls (the gate's way through)
			continue
		var n := ceili(a.distance_to(b) / 0.4)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var q := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 0.25
			q.shape = ball
			q.transform.origin = Vector3(p.x, 1.0, -p.y)
			if space.intersect_shape(q, 1).is_empty():
				holes += 1
	_check(holes == 0, "%d holes in the edge of the site" % holes)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
