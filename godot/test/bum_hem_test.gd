# The underside of the kloszard's long coat (#1237), all three room colours and the men who wear them: crouched, at rest and walking,
# nothing that hangs lower than the coat's hem is seen from behind (the torn strips of the front stuck out there like planks); upright
# the strips do hang under it. What is seen there instead is one closed cloth over his thighs, painted dark but not black and not flat.
#   godot --headless --path godot -s res://test/bum_hem_test.gd
# Prints "BUM HEM OK" (exit 0) or "BUM HEM FAIL: <reason>" (exit 1).
extends SceneTree

const Coat := preload("res://scripts/npc/bum_coat.gd")
const HEM := 0.73            # the lower edge of the skirt, in the trunk's space
const SHARES := 5            # a triangle is looked at in this many points along each side

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok and not _fails.has(why):
		_fails.append(why)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	var jackets: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["PLAYER_COLOURS"]
	var all := Vector2i.ZERO
	for i in jackets.size():
		for look: int in [(i + 1) * 7919 + i, 15839, 3 + i]:      # his own (net_avatar.gd), the one it was seen on, any other
			all += _strips(Palette.from_rgb_int(int(jackets[i]["jacket"])), look)
		_cloth(Palette.from_rgb_int(int(jackets[i]["jacket"])), i)
	if _fails.is_empty():
		print("BUM HEM OK (%d lines of sight to the torn strips upright, %d crouched)" % [all.x, all.y])
		quit(0)
	else:
		print("BUM HEM FAIL: " + "; ".join(_fails.slice(0, 8)))
		quit(1)

# How many lines of sight from behind end on something of the long coat that hangs lower than its hem: upright, crouched.
func _strips(jacket: Color, look: int) -> Vector2i:
	var man := BumFigure.create(jacket, look)
	root.add_child(man)
	man.set_process(false)
	var out := Vector2i.ZERO
	for crouched: bool in [false, true]:
		man.set_crouched(crouched)
		for moment in 5 if crouched else 1:
			man.set_speed(0.0 if moment == 0 else 4.0)
			man.snap()
			man.set("_phase", (moment - 1) * PI / 2.0 + 0.3)
			man.call("_apply")
			out[int(crouched)] += _seen(man)
	_check(out.x > 20, "seed %d, upright: no torn strip hangs under the coat" % look)
	_check(out.y == 0, "seed %d, crouched: %d lines of sight from behind end on a strip under the coat" % [look, out.y])
	man.queue_free()
	return out

func _seen(man: BumFigure) -> int:
	var trunk := (man.parts["armL"] as Node3D).get_parent() as Node3D
	var arms := [man.parts["armL"], man.parts["armR"]]
	var low := []          # points of the coat under its hem
	var solid := []        # everything that is drawn: [a, b, c], its front turned to the eye when the corners run clockwise
	for mi: MeshInstance3D in man.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var own := trunk.global_transform.affine_inverse() * mi.global_transform
		var hangs: bool = (mi.material_override as StandardMaterial3D).albedo_texture == load(Coat.CLOTH) and trunk.is_ancestor_of(mi)
		for arm: Node in arms:
			hangs = hangs and not arm.is_ancestor_of(mi)
		hangs = hangs and mi != man.parts.get("seat")      # the closed cloth itself
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var t := [mi.global_transform * v[i], mi.global_transform * v[i + 1], mi.global_transform * v[i + 2]]
			solid.append(t)
			if not hangs or minf(minf((own * v[i]).y, (own * v[i + 1]).y), (own * v[i + 2]).y) > HEM - 0.01:
				continue
			for a in SHARES + 1:
				for b in SHARES + 1 - a:
					var at: Vector3 = v[i] * (float(a) / SHARES) + v[i + 1] * (float(b) / SHARES) + v[i + 2] * (float(SHARES - a - b) / SHARES)
					if (own * at).y < HEM - 0.01:
						low.append([mi.global_transform * at, (t[2] - t[0]).cross(t[1] - t[0])])
	var seen := 0
	for turn in range(-60, 61, 15):
		for up: float in [0.0, 15.0, INF]:
			var way := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn))      # he faces -Z
			var eye := way * 1.5 + Vector3.UP * 0.9                              # INF: somebody crouching a step and a half behind him
			for p: Array in low:
				var to: Vector3 = (eye - p[0]).normalized() if up == INF else (way * cos(deg_to_rad(up)) + Vector3.UP * sin(deg_to_rad(up)))
				if (p[1] as Vector3).dot(to) > 0.0 and not solid.any(func(t: Array) -> bool: return _hides(p[0], to, t)):
					seen += 1
	return seen

func _hides(from: Vector3, to: Vector3, t: Array) -> bool:
	if ((t[2] - t[0]) as Vector3).cross(t[1] - t[0]).dot(to) <= 0.0:
		return false      # seen from its back it is not drawn
	var hit: Variant = Geometry3D.ray_intersects_triangle(from + to * 0.002, to, t[0], t[1], t[2])
	return hit != null

# The cloth underneath: closed, its own piece of the picture from edge to edge, darker than the outside of the coat, neither black nor flat.
func _cloth(jacket: Color, which: int) -> void:
	var man := BumFigure.create(jacket, which)
	root.add_child(man)
	var seat := man.parts.get("seat") as MeshInstance3D
	_check(seat != null, "no cloth under the coat")
	if seat == null:
		man.queue_free()
		return
	var colour := (seat.material_override as StandardMaterial3D).albedo_color
	var inside := PackedFloat32Array()
	for r: Rect2i in Coat.UNDER:
		inside.append_array(_light(r.grow_individual(-30, 0, -30, -16), colour))
	var outside := _light(Rect2i(0, 130, 512, 60), jacket)
	var mean := _mean(inside)
	var spread := 0.0
	for l in inside:
		spread += (l - mean) * (l - mean) / inside.size()
	print("colour %d: the cloth underneath %.3f (+-%.3f), the coat outside %.3f" % [which, mean, sqrt(spread), _mean(outside)])
	_check(mean < _mean(outside) * 0.9, "colour %d: the cloth underneath is as light as the coat" % which)
	_check(mean > _mean(outside) * 0.5 and mean > 0.12, "colour %d: a black hole under the coat (%.3f)" % [which, mean])
	_check(sqrt(spread) > 0.025, "colour %d: the cloth underneath is flat" % which)
	man.queue_free()

func _mean(of: PackedFloat32Array) -> float:
	var sum := 0.0
	for l in of:
		sum += l
	return sum / of.size()

# How light the picture is there: the cloth in its colour, the dirt laid over it.
func _light(r: Rect2i, colour: Color) -> PackedFloat32Array:
	var cloth: Image = (load(Coat.CLOTH) as Texture2D).get_image()
	var dirt: Image = (load(Coat.DIRT) as Texture2D).get_image()
	var out := PackedFloat32Array()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := dirt.get_pixel(x, y)
			out.append((cloth.get_pixel(x, y) * colour).lerp(d, d.a).get_luminance())
	return out
