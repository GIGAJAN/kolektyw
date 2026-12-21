# Headless test of the real hall lamp lights (#637, depot6_hall_lamps.gd + depot6_lamp_shadows.gd).
#   godot --headless --path godot -s res://test/depot6_lamp_lights_test.gd
# One SpotLight3D per working lamp of a switched-on hall (sample: the wagon hall), none in the other halls; all under the
# hall's interior node; only the shadowNearest nearest working ones cast shadows. Prints "LAMP LIGHTS OK" or "LAMP LIGHTS FAIL: ...".
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const LIT := ["halaWag"]
const EYE := Vector3(-37, 1.6, 42)

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var cfg: Dictionary = GameData.load_data("depot6/interiors")["mercury"]["light"]
	var by_hall := {}
	var all: Array = []
	for n in b.find_children("*", "SpotLight3D", true, false):
		if n.has_meta("mercury"):
			var id := String(n.get_meta("mercury"))
			by_hall[id] = by_hall.get(id, []) + [n]
			all.append(n)
	for id in b.halls["lamps"]:
		var recs: Array = b.halls["lamps"][id]
		var working := recs.filter(func(r): return not r["dead"])
		var got: Array = by_hall.get(id, [])
		print("%s: %d lamps, %d working, %d real lights" % [id, recs.size(), working.size(), got.size()])
		_check(got.size() == working.size(), "%s: %d lights for %d working lamps" % [id, got.size(), working.size()])
		_check((got.size() > 0) == (id in LIT), "%s: %d lights, lit halls are %s" % [id, got.size(), LIT])
		var inside: Node3D = b.cells.cell_of_member(id)["interior"]
		for l in got:
			_check(inside.is_ancestor_of(l), "%s: light at %s is not under the hall's interior node" % [id, l.global_position])
			_check(l.distance_fade_enabled, "%s: light at %s has no distance fade" % [id, l.global_position])
			_check(working.any(func(r): return Vector2(r["x"], r["z"]).distance_to(Vector2(l.global_position.x, l.global_position.z)) < 0.3), "%s: light at %s is not at a working lamp" % [id, l.global_position])
	# the flickering bulb takes its light along, and a dropped-out one is not in the shadow budget
	var flick: Array = b.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n is Depot6LampFlicker and n.light() != null and n.light().has_meta("mercury"))
	_check(flick.size() == 1, "%d flickering hall lamps with a light (want 1)" % flick.size())
	b.cells.update(EYE.x, EYE.z)
	var man: Depot6LampShadows = b.get_node("LampShadows")
	man.update(EYE)
	_nearest(all, EYE, int(cfg["shadowNearest"]))
	for f in flick:
		var at: Vector3 = f.global_position + Vector3.DOWN * 2.0
		f.force_out(60.0)
		man.update(at)
		_check(not f.light().is_visible_in_tree() and not f.light().shadow_enabled, "a dropped-out lamp still lights or casts shadows")
		_nearest(all, at, int(cfg["shadowNearest"]))
	b.cells.update(200.0, 200.0)  # far away: the hall is not drawn, so are its lights
	man.update(EYE)
	_check(all.all(func(l): return not l.is_visible_in_tree() and not l.shadow_enabled), "hall lamps still on when the hall is hidden")
	print("LAMP LIGHTS OK" if _fails.is_empty() else "LAMP LIGHTS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

# Exactly n working lamps cast shadows and no working lamp without one is nearer.
func _nearest(all: Array, eye: Vector3, n: int) -> void:
	var far_on := 0.0
	var near_off := INF
	var on := 0
	for l in all:
		if not l.is_visible_in_tree():
			_check(not l.shadow_enabled, "a dark lamp casts shadows")
			continue
		var d: float = l.global_position.distance_to(eye)
		if l.shadow_enabled:
			on += 1
			far_on = maxf(far_on, d)
		else:
			near_off = minf(near_off, d)
	print("from %s: %d shadowed lamps, farthest %.1f m; nearest without shadow %.1f m" % [eye, on, far_on, near_off])
	_check(on == n, "%d lamps cast shadows from %s (want %d)" % [on, eye, n])
	_check(far_on <= near_off, "the shadowed lamps are not the nearest ones from %s" % eye)
