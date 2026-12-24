# How many walls are between two points, the one rule of the guards' ears (guard_brain.gd) and the player's (muffle.gd,
# #980), so the two can never disagree: rays on physics layer 1, at most 2 walls count, each next ray starts 0.2 m past
# the last hit. A shut door is solid on layer 1, an open one is not. Who is not a wall is the caller's `exclude`.
# Round a corner (#1024): blocked, but one open doorway or gate lets the sound round: round_corner(), the same test for
# both sides (numbers: data/acoustics.json "GODOT"."muffle", openings there and every open SwingDoor).
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const MAX_WALLS := 2
const CORNER := 3  # a class beside 0..2 walls: blocked, but one open doorway or gate lets the sound round
const ACOUSTICS := "res://scripts/acoustics.gd"  # by path: it preloads muffle.gd, which preloads this

static var _doors: Array = []       # every SwingDoor seen in the world
static var _echo: Node              # the loaded place's Acoustics node, with the echo on or off: its place_id
static var _watched := false
static var _place_openings := {}    # place id -> openings()

static func count(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID], mask := 1) -> int:
	var origin := from
	var dir := (to - from).normalized()
	var n := 0
	for i in MAX_WALLS:
		var q := PhysicsRayQueryParameters3D.create(origin, to, mask)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		n += 1
		origin = (hit["position"] as Vector3) + dir * 0.2
	return n

# Data rows {at: [x, y, z], n: [x, z]} as [the middle of the doorway or gate, the flat direction through it].
static func openings(rows: Array) -> Array:
	var out: Array = []
	for o: Dictionary in rows:
		var at := o["at"] as Array
		var n := o["n"] as Array
		out.append([Vector3(at[0], at[1], at[2]), Vector3(n[0], 0.0, n[1])])
	return out

# The leafless doorways and gates of the loaded place, for a side with no Muffle of its own (the guards).
static func openings_here(tree: SceneTree) -> Array:
	doors(tree)  # looks for the place's node too
	if not is_instance_valid(_echo):
		return []
	var id := String(_echo.get("place_id"))
	if not _place_openings.has(id):
		var cfg: Dictionary = GameData.load_data("acoustics")["GODOT"]
		_place_openings[id] = openings((cfg["openings"] as Dictionary).get(id, []) + (cfg["openingsExtra"] as Dictionary).get(id, []))
	return _place_openings[id]

# Every door in the world: looked up once, then followed as nodes are added.
static func doors(tree: SceneTree) -> Array:
	if not _watched:
		_watched = true
		tree.node_added.connect(_seen)
		for n in tree.root.find_children("*", "Node", true, false):
			_seen(n)
	for i in range(_doors.size() - 1, -1, -1):
		if not is_instance_valid(_doors[i]):
			_doors.remove_at(i)
	return _doors

static func _seen(n: Node) -> void:
	if n is SwingDoor:
		if not _doors.has(n):
			_doors.append(n)
		return
	var s := n.get_script() as Script
	if s != null and s.resource_path == ACOUSTICS:
		_echo = n

# Is there a way round from `source` to `ear` through ONE open doorway or gate (no chains through two rooms)? Ask only
# when the straight line is blocked. Each opening is tried as two points just off the wall, one on each side: a whole
# room sees the point by its own doorway, which a point inside the doorway it would not. `fixed` = openings() of the
# place; the open doors are added here. At most 3 rays per opening, maxOpenings openings; tally[0] counts them.
static func round_corner(space: PhysicsDirectSpaceState3D, ear: Vector3, source: Vector3, exclude: Array[RID],
		fixed: Array, tally: Array = [0]) -> bool:
	var cfg: Dictionary = GameData.load_data("acoustics")["GODOT"]["muffle"]
	var reach := float(cfg["openingReachM"])
	var found: Array = []  # [distance to the listener, mouth on his side, mouth on the sound's side]
	var all := fixed.duplicate()
	for d: SwingDoor in doors(Engine.get_main_loop() as SceneTree):
		if d.is_inside_tree() and d.is_open():
			all.append([d.middle() + Vector3.UP * minf(1.2, d.height * 0.6), d.global_basis.z])
	for o: Array in all:
		var at: Vector3 = o[0]
		var through: Vector3 = o[1]
		var mine := signf((ear - at).dot(through))
		var dist := ear.distance_to(at)
		# the wall of the opening must lie between the two
		if dist > reach or source.distance_to(at) > reach or mine * (source - at).dot(through) >= 0.0:
			continue
		var off := through * mine * float(cfg["openingDepthM"])
		found.append([dist, at + off, at - off])
	found.sort_custom(func(l: Array, r: Array) -> bool: return float(l[0]) < float(r[0]))
	for f: Array in found.slice(0, int(cfg["maxOpenings"])):
		# the sound to its mouth, through the gap (a shut door stops it here), and on to the ear
		if _clear(space, source, f[2], exclude, tally) and _clear(space, f[2], f[1], exclude, tally) \
				and _clear(space, ear, f[1], exclude, tally):
			return true
	return false

static func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID], tally: Array) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	ray.exclude = exclude
	tally[0] += 1
	return space.intersect_ray(ray).is_empty()
