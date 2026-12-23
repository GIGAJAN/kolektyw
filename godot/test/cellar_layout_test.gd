# Headless test of the cellar layout (#659, data/cellar/layout.json -> tools/build_cellar.gd -> the baked scene):
#  - every station and helper node is in the baked scene, and no station sits inside a wall;
#  - a body the size of the player fits on the spawn (stair landing) and on every stair step, and no step is too high;
#  - walking from the foot of the stairs (a flood fill with the player's capsule, 0.25 m grid) reaches every room of the
#    layout and a spot within arm's reach of every station, with at least "minClearance" of headroom on the way;
#  - nobody walks out of the building or into the flooded dead end; no pipe hangs lower than the clearance.
#  - lights: at most MAX_SHADOWS throw shadows (more do not fit in the shadow atlas and every shadow is redrawn each frame:
#    corridor 129 -> 670 draw calls), only the stove is orange, one bulb flickers: mostly on, never a strobe.
#   godot --headless --path godot -s res://test/cellar_layout_test.gd
# Prints "CELLAR_LAYOUT OK ..." (exit 0) or "CELLAR_LAYOUT FAIL: <reason>" (exit 1).
extends SceneTree

const LAYOUT := "res://data/cellar/layout.json"
const CELL := 0.25
const MAX_SHADOWS := 4
const REACH := 1.7  # metres on the floor plan from where you stand to the station's middle (the game's reach is 2.2 from the eye)
const NODES := ["Look", "Colliders", "Spawn", "Player", "PlaceDoor01", "MapBoard", "Stove", "StripBench", "ElectronicsBench", "ScrapStation", "Stash", "Bed", "Radio", "Phone", "PoliceRaid", "HeatMeter", "Sounds"]
const STATIONS := {"Stove": "box_centre", "StripBench": "box_centre", "ElectronicsBench": "box_centre", "ScrapStation": "box_centre", "Stash": "box_centre", "Bed": "bed_centre", "Radio": "radio_pos", "Phone": "phone_centre", "PoliceRaid": "door_pos", "MapBoard": "position"}

var _place: Node3D
var _lay: Dictionary
var _ticks := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_lay = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Dictionary
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("CELLAR_LAYOUT FAIL: ", why)
	quit(1)
	return true

func _physics_process(_delta: float) -> bool:
	_ticks += 1
	if _ticks < 5:  # the colliders are in the physics space only after a few ticks
		return false
	for n in NODES:
		if _place.get_node_or_null(n) == null:
			return _fail("no %s node in the baked cellar" % n)
	var player := _place.get_node("Player") as CharacterBody3D
	var cfg := (JSON.parse_string(FileAccess.get_file_as_string("res://data/player.json")) as Dictionary)["PLAYER"] as Dictionary
	var radius := float(cfg["radius"])
	var height := float(cfg["eyeHeight"]) + 0.12
	var min_clear := float(_lay["minClearance"])
	var space := root.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var post := CylinderShape3D.new()
	post.radius = 0.1
	post.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	var fits := func(x: float, floor_y: float, z: float) -> bool:
		q.transform = Transform3D(Basis.IDENTITY, Vector3(x, floor_y + height * 0.5 + 0.03, z))
		return space.intersect_shape(q, 1).is_empty()

	# Stations: not inside a wall (plain maths on the layout's solids).
	var targets: Dictionary = {}
	for key in STATIONS.keys():
		var p: Vector3 = _place.get_node(key).get(STATIONS[key])
		targets[key] = p
		for s in _lay["solids"]:
			if not bool(s.get("collide", true)) or not String(s["mat"]) in ["plaster", "concrete", "brick_weathered"]:
				continue  # only the masonry counts as "a wall"
			var a: Array = s["a"]
			var b: Array = s["b"]
			if p.x > float(a[0]) + 0.02 and p.x < float(b[0]) - 0.02 and p.y > float(a[1]) and p.y < float(b[1]) and p.z > float(a[2]) + 0.02 and p.z < float(b[2]) - 0.02:
				return _fail("%s (%s) is inside the wall '%s'" % [key, p, s["id"]])

	# Spawn and stairs.
	var spawn := (_place.get_node("Spawn") as Node3D).global_position
	if not fits.call(spawn.x, spawn.y, spawn.z):
		return _fail("the player does not fit on the spawn %s" % spawn)
	var door := (_place.get_node("PlaceDoor01") as Node3D).global_position
	if Vector2(door.x - spawn.x, door.z - spawn.z).length() > float(_place.get_node("PlaceDoor01").get("max_distance")):
		return _fail("the exit door is out of reach from the spawn")
	var last_top := 0.0
	var steps := 0
	for s in _lay["solids"]:
		var id := String(s["id"])
		if not (id.begins_with("step_") or id == "landing"):
			continue
		steps += 1
		var top := float(s["b"][1])
		if top - last_top > float(cfg["stepHeight"]) + 0.001:
			return _fail("stair '%s' rises %.3f m, more than the player's step %.2f" % [id, top - last_top, float(cfg["stepHeight"])])
		last_top = top
		# On a tread narrower than the body the capsule always touches the next step: check a thin post of the player's
		# height instead (nothing stands on the tread, and there is headroom over it).
		var mid := Vector3((float(s["a"][0]) + float(s["b"][0])) * 0.5, top, (float(s["a"][2]) + float(s["b"][2])) * 0.5)
		q.shape = post
		q.transform = Transform3D(Basis.IDENTITY, mid + Vector3(0, height * 0.5 + 0.03, 0))
		var blocked := not space.intersect_shape(q, 1).is_empty()
		q.shape = capsule
		if blocked:
			return _fail("the player does not fit on stair '%s'" % id)
	if steps < 2 or absf(last_top - spawn.y) > 0.01:
		return _fail("the stairs end at %.2f but the spawn is at %.2f" % [last_top, spawn.y])

	# Flood fill on the cellar floor from the foot of the stairs.
	var fa: Array = _lay["footprint"]["a"]
	var fb: Array = _lay["footprint"]["b"]
	var foot := Vector2i(roundi(5.0 / CELL), roundi(5.2 / CELL))
	if not fits.call(foot.x * CELL, 0.0, foot.y * CELL):
		return _fail("the foot of the stairs is blocked")
	var seen: Dictionary = {foot: true}
	var todo: Array[Vector2i] = [foot]
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = player.collision_mask
	ray.exclude = [player.get_rid()]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var x := c.x * CELL
		var z := c.y * CELL
		if x < float(fa[0]) or x > float(fb[0]) or z < float(fa[1]) or z > float(fb[1]):
			return _fail("you can walk out of the building at (%.2f, %.2f)" % [x, z])
		ray.from = Vector3(x, 1.0, z)
		ray.to = Vector3(x, 1.0 + min_clear, z)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and float((hit["position"] as Vector3).y) < min_clear - 0.001:
			return _fail("only %.2f m of headroom at (%.2f, %.2f), need %.2f" % [(hit["position"] as Vector3).y, x, z, min_clear])
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and fits.call(n.x * CELL, 0.0, n.y * CELL):
				seen[n] = true
				todo.append(n)

	for r in _lay["rooms"]:
		if float(r["floorY"]) > 0.01:
			continue  # the stair landing: checked with the stairs above
		var inside := 0
		for c in seen.keys():
			var x := (c as Vector2i).x * CELL
			var z := (c as Vector2i).y * CELL
			if x > float(r["a"][0]) and x < float(r["b"][0]) and z > float(r["a"][1]) and z < float(r["b"][1]):
				inside += 1
		if inside < 4:
			return _fail("room '%s' cannot be reached from the stairs" % r["id"])
	for c in seen.keys():
		if (c as Vector2i).y * CELL < -9.3:
			return _fail("you can walk into the flooded dead end")
	for key in targets.keys():
		var p: Vector3 = targets[key]
		var best := 99.0
		for c in seen.keys():
			best = minf(best, Vector2((c as Vector2i).x * CELL - p.x, (c as Vector2i).y * CELL - p.z).length())
		if best > REACH:
			return _fail("%s at %s: the nearest spot you can stand on is %.2f m away (reach %.2f)" % [key, p, best, REACH])
	for p in _lay.get("pipes", []):
		var low := minf(float(p["from"][1]), float(p["to"][1])) - float(p["radius"])
		if low < min_clear - 0.001 and not bool(p.get("alongWall", false)):  # alongWall = hugs a wall, off the walk route
			return _fail("pipe '%s' hangs at %.2f m, below the %.2f clearance" % [p["id"], low, min_clear])

	var bad := _check_lights()
	if bad != "":
		return _fail(bad)

	print("CELLAR_LAYOUT OK rooms=%d stations=%d stairs=%d floor_cells=%d (%.0f m2)" % [(_lay["rooms"] as Array).size(), targets.size(), steps, seen.size(), seen.size() * CELL * CELL])
	quit(0)
	return true

func _check_lights() -> String:
	var shadows := 0
	var bad_bulbs: Array = []
	for l in _place.get_node("Lights").get_children():
		shadows += int((l as Light3D).shadow_enabled)
		if l.has_method("is_on"):
			bad_bulbs.append(l)
	if shadows > MAX_SHADOWS:
		return "%d lights throw shadows, the shadow atlas holds %d without redrawing" % [shadows, MAX_SHADOWS]
	for l in _lay["lights"]:
		var c := Color(String(l["color"]))
		if String(l["id"]) != "stove_fire" and c.s > 0.35:
			return "light '%s' is as coloured as the stove (%s)" % [l["id"], l["color"]]
	if bad_bulbs.size() != 1:
		return "%d flickering bulbs, want 1" % bad_bulbs.size()
	# Ten minutes of the bad bulb in 1/60 s steps.
	var lamp := bad_bulbs[0] as OmniLight3D
	var glass := lamp.get_node_or_null(lamp.get("bulb_path")) as MeshInstance3D
	if glass == null:
		return "the flickering light does not find its bulb"
	var full := lamp.light_energy
	var lit_glass := glass.material_override
	var on_steps := 0
	var drops: Array[float] = []
	for i in 36000:
		var was: bool = lamp.call("is_on")
		lamp.call("_process", 1.0 / 60.0)
		var now: bool = lamp.call("is_on")
		on_steps += int(now)
		if was and not now:
			drops.append(i / 60.0)
			if drops.size() > 3 and drops[-1] - drops[-4] < 1.0:
				return "the bulb drops out more than 3 times in a second"
		if not is_equal_approx(lamp.light_energy, full if now else 0.0) or (glass.material_override == lit_glass) != now:
			return "the light and the glass do not go out together"
	var share := on_steps / 36000.0
	print("flicker: on %.1f%% of 10 min, %d drop-outs" % [share * 100.0, drops.size()])
	if share < 0.95 or drops.size() < 20:
		return "the bulb is on %.1f%% of the time with %d drop-outs in 10 min" % [share * 100.0, drops.size()]
	return ""
