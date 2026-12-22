# The wood beyond the fence of depot 6 (#746): it is there, it is only a picture (no colliders, no lights, no shadows), nobody can look
# through it, it stays cheap, and the player still cannot walk out into it.
#   godot --headless --path godot -s res://test/depot6_surroundings_test.gd
# Prints "DEPOT6_SURROUNDINGS OK" (exit 0) or "DEPOT6_SURROUNDINGS FAIL: <reason>" (exit 1).
extends SceneTree

const MAX_MESHES := 60  # agreed budget: at most 60 more draw calls and 15 000 more triangles
const MAX_TRIS := 15000
const CLOSED_H := 12.0  # higher than any eye on the map (tank walkway 10 m + 1.7 m)
const CLOSED_CARDS := 9  # so many cards one behind the other, everywhere along every side
const ROUND_CARDS := 4  # and so many in every direction from the high places inside, corners included
const EYES := [Vector2(15.5, 144), Vector2(2, 77), Vector2(-60, 96), Vector2(0, 50), Vector2(30, 5), Vector2(98, 154), Vector2(-98, 154), Vector2(-98, -38), Vector2(98, -38)]
const SPOTS := 10  # places per side where the player is pushed at the edge of the map

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	for i in 5:
		await physics_frame
	var node := map.get_node_or_null("Surroundings")
	_check(node != null, "no Surroundings node")
	if node != null:
		_check(node.find_children("*", "CollisionObject3D", true, false).is_empty() and node.find_children("*", "CollisionShape3D", true, false).is_empty(), "the surroundings must have no colliders")
		_check(node.find_children("*", "Light3D", true, false).is_empty(), "the surroundings must have no lights")
		_cost(node)
		var cards := _tall_cards(node)
		for side in Depot6Surroundings.sides(preload("res://scripts/game_data.gd").load_data("depot6/surroundings")):
			_closed(cards, side)
		_round(cards, _ground_rects(node, map))
	_sheet()
	var player := map.get_node("Player") as CharacterBody3D
	for side in Depot6Surroundings.sides(preload("res://scripts/game_data.gd").load_data("depot6/surroundings")):
		_stopped(player, side)
	if _fails.is_empty():
		print("DEPOT6_SURROUNDINGS OK")
	else:
		print("DEPOT6_SURROUNDINGS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _cost(node: Node) -> void:
	var tris := 0
	for mi: MeshInstance3D in node.get_children():
		_check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts a shadow" % mi.name)
		if mi.mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES:
			tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	print("surroundings: %d meshes, %d triangles" % [node.get_child_count(), tris])
	_check(node.get_child_count() <= MAX_MESHES, "%d meshes" % node.get_child_count())
	_check(tris <= MAX_TRIS, "%d triangles" % tris)

# The feet of every card of the wood that is taller than any eye: [Vector2, Vector2].
func _tall_cards(node: Node) -> Array:
	var out := []
	for mi: MeshInstance3D in node.get_children():
		if not String(mi.name).begins_with("Wood_") or String(mi.name).begins_with("Wood_9999"):  # 9999 = towers, pylons, horizon
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 6):  # a card: foot, foot, top, foot, top, top
			if v[i + 2].y >= CLOSED_H:
				out.append([Vector2(v[i].x, v[i].z), Vector2(v[i + 1].x, v[i + 1].z)])
	return out

# Looking straight out from any place along a side, many tall cards must stand one behind the other (in a gap: at its far end).
func _closed(cards: Array, side: Depot6Surroundings.MapSide) -> void:
	var spans: Array[Vector2] = []
	for c in cards:
		if minf(c[0].dot(side.out), c[1].dot(side.out)) > side.edge - 8.0:
			var s0: float = c[0].dot(side.along)
			var s1: float = c[1].dot(side.along)
			spans.append(Vector2(minf(s0, s1), maxf(s0, s1)))
	var least := 999
	var where := 0.0
	var from := -47.0 if side.out.x != 0.0 else -107.0  # corner to corner
	var to := 163.0 if side.out.x != 0.0 else 107.0
	var s := from
	while s <= to:
		var n := 0
		for q in spans:
			if q.x <= s and q.y >= s:
				n += 1
		if n < least:
			least = n
			where = s
		s += 0.5
	print("%s side: thinnest place of the wood: %d tall cards at %.1f" % [side.id, least, where])
	_check(least >= CLOSED_CARDS, "the %s wood is open at %.1f (%d cards)" % [side.id, where, least])

# Every flat piece of ground as Rect2: the plane of the map and what the surroundings add to it.
func _ground_rects(node: Node, map: Node) -> Array[Rect2]:
	var m: Dictionary = map.get("info")["map"]
	var g := float((map.get("cfg") as Dictionary)["ground"]["margin"])
	var out: Array[Rect2] = [Rect2(m["minX"] - g, m["minZ"] - g, m["maxX"] - m["minX"] + 2.0 * g, m["maxZ"] - m["minZ"] + 2.0 * g)]
	for mi: MeshInstance3D in node.get_children():
		if String(mi.name).begins_with("Ground"):
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 6):
				out.append(Rect2(v[i].x, v[i].z, 0, 0).expand(Vector2(v[i + 4].x, v[i + 4].z)))
	return out

# All round, one degree at a time, from the high places and the corners: the ground goes on until the wood has closed the view.
func _round(cards: Array, ground: Array[Rect2]) -> void:
	var least := 999
	for eye: Vector2 in EYES:
		for deg in 360:
			var far := eye + Vector2.from_angle(deg_to_rad(deg)) * 500.0
			var hits: Array[float] = []
			for c in cards:
				var p: Variant = Geometry2D.segment_intersects_segment(eye, far, c[0], c[1])
				if p != null:
					hits.append(eye.distance_to(p))
			hits.sort()
			least = mini(least, hits.size())
			_check(hits.size() >= ROUND_CARDS, "from %s at %d degrees only %d cards" % [eye, deg, hits.size()])
			if hits.size() < ROUND_CARDS:
				continue
			var d := 0.0
			while d < hits[ROUND_CARDS - 1]:
				var q := eye + (far - eye).normalized() * d
				if not ground.any(func(r: Rect2) -> bool: return r.grow(0.01).has_point(q)):
					_check(false, "from %s at %d degrees the ground ends at %s, before the wood" % [eye, deg, q])
					break
				d += 1.0
	print("all round from %d places: at least %d tall cards in every direction" % [EYES.size(), least])

func _stopped(player: CharacterBody3D, side: Depot6Surroundings.MapSide) -> void:
	var spots: Array[float] = []
	for g in side.n["gaps"]:  # at the clearings as well as at the trees
		spots.append((float(g["from"]) + float(g["to"])) * 0.5)
	for q in side.n["paths"]:
		spots.append(float(q["at"]))
	var from := -36.0 if side.out.x != 0.0 else -96.0
	var to := 152.0 if side.out.x != 0.0 else 96.0
	for i in 24:
		spots.append(lerpf(from, to, i / 23.0))
	var done := 0
	for s in spots:
		var p := side.at(s, side.edge - 7.55)  # the invisible wall stands 7 m before the trees
		var at := Transform3D(Basis.IDENTITY, Vector3(p.x, 0.3, p.y))
		if player.test_move(at, Vector3.ZERO):
			continue  # something of the map stands here
		done += 1
		_check(player.test_move(at, Vector3(side.out.x, 0, side.out.y) * 5.0), "the player can walk out of the map on the %s side at %.1f" % [side.id, s])
	print("%s side: the player is stopped at %d places" % [side.id, done])
	_check(done >= SPOTS, "only %d free places to try on the %s side" % [done, side.id])

func _sheet() -> void:
	var img := (load(Depot6Surroundings.SHEET) as Texture2D).get_image()
	var allowed := {}
	for c in ((Palette.new().get_script() as GDScript).get_script_constant_map() as Dictionary).values():
		if c is Color:
			allowed[(c as Color).to_rgba32()] = true
	var seen := {}
	for y in 512:
		for x in 512:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				seen[c.to_rgba32()] = true
	_check(img.get_size() == Vector2i(512, 512) and img.has_mipmaps(), "the sheet should be 512 x 512 with mipmaps")
	_check(seen.size() <= 24, "%d colours on the sheet" % seen.size())
	for c: int in seen:
		_check(allowed.has(c), "colour %08x is not in the palette" % c)
