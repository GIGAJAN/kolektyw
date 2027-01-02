# The kloszard stands ON the ground (#1237): the lowest point of his soles, read from the meshes, standing (all through his breath
# and sway), crouching, and walking at four speeds (there his body moves evenly, bum_walk_test.gd, so a sole may be 2 cm in or over it). In the saddle the bike says how high he is: not one of his parts is raised.
#   godot --headless --path godot -s res://test/bum_ground_test.gd
# Prints "BUM GROUND OK" (exit 0) or "BUM GROUND FAIL: <reason>" (exit 1).
extends SceneTree

const RidePose := preload("res://scripts/npc/bum_ride_pose.gd")

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

# The lowest corner of each boot and sole over the figure's own ground: [left, right]
func _soles(man: BumFigure) -> Array:
	var out := []
	for tag: String in ["L", "R"]:
		var low := INF
		for mi: MeshInstance3D in (man.parts["foot" + tag] as Node3D).find_children("*", "MeshInstance3D", true, false):
			for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				low = minf(low, (mi.global_transform * v).y - man.global_position.y)
		out.append(low)
	return out

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	var man := BumFigure.create(Palette.BRICK, 15839)
	root.add_child(man)
	man.set_process(false)
	man.global_position = Vector3(3.0, 1.0, -2.0)
	var span := [INF, -INF]
	for i in 200:
		man.set("_t", i * 0.13)
		man.call("_apply")
		var low: float = _soles(man).min()
		span = [minf(span[0], low), maxf(span[1], low)]
	_check(span[0] > -0.001 and span[1] < 0.0055, "standing, his soles are %.4f to %.4f m over the ground" % span)
	print("standing, 26 s of breath and sway: soles %.4f to %.4f m over the ground" % span)
	man.set("_t", 0.0)
	for speed: float in [0.6, 1.8, 2.9, 6.5]:
		man.set_speed(speed)
		man.snap()
		var line := []
		for i in 16:
			man.set("_phase", i * TAU / 16.0)
			man.call("_apply")
			var low: float = _soles(man).min()
			line.append("%.1f" % (low * 1000.0))
			_check(absf(low) < 0.020, "walking %.1f m/s, moment %d of the step: the lowest sole is %.4f m over the ground" % [speed, i, low])
		print("walking %.1f m/s, the lowest sole at 16 moments, mm: %s" % [speed, ", ".join(line)])
	man.set_speed(0.0)
	man.snap()
	var stand := man.head_height()
	man.set_crouched(true)
	man.snap()
	for low: float in _soles(man):
		_check(absf(low) < 0.005, "crouching, a sole is %.4f m over the ground" % low)
	print("crouching: soles %.4f and %.4f m" % _soles(man))
	man.set_crouched(false)
	man.snap()
	man.set_riding(true)
	var hips := man.to_local((man.parts["upper"] as Node3D).global_position)
	var due := RidePose.on_model() * (RidePose.HIP * Vector3(1.0, 1.0, 0.0)) * Vector3(-1.0, 1.0, -1.0)   # the model looks the other way
	_check((man.get_node("Model") as Node3D).position.length() < 0.00001 and hips.distance_to(due) < 0.0001, "in the saddle his hips are at %s, not %s" % [hips, due])
	var jump := man.head_height() - stand
	_check(absf(jump) < BumFigure.LIFT, "getting on, his head jumps %.3f m" % jump)
	print("in the saddle: hips at %s; getting on or off moves his head by %.3f m (the lift is %.4f)" % [hips, jump, BumFigure.LIFT])
	man.set_riding(false)
	_check(absf(_soles(man).min()) < 0.0055 and absf(man.head_height() - stand) < 0.0001, "off the bike he is not where he stood")
	if _fails.is_empty():
		print("BUM GROUND OK")
		quit(0)
	else:
		print("BUM GROUND FAIL: " + "; ".join(_fails.slice(0, 8)))
		quit(1)
