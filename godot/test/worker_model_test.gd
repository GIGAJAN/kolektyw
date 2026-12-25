# Railway worker model (#1102): a seed is always the same man, different seeds differ, every rolled value lies inside
# data/railWorker.json, he faces -Z, the lower sole stays on the floor in every pose, the poses differ and ease.
#   godot --headless --path godot -s res://test/worker_model_test.gd
# Prints "WORKER MODEL OK" (exit 0) or "WORKER MODEL FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const FLOOR_LIMIT := 0.01   # m
const JOINTS := ["body", "upper", "legL", "legR", "kneeL", "kneeR", "footL", "footR", "armL", "armR", "head"]

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok and not _fails.has(why):
		_fails.append(why)

func _initialize() -> void:
	seed(1)   # the sway clocks start at random
	_run()

func _in(v: float, a: Array) -> bool:
	return v >= float(a[0]) - 0.0001 and v <= float(a[1]) + 0.0001

func _looks() -> void:
	var data := GameData.load_data("railWorker")
	var cfg: Dictionary = data["WORKER_LOOK"]
	var lists := {"build": cfg["builds"], "face_hair": cfg["faceHair"], "jaw": cfg["jaws"], "nose": cfg["noses"], "brows": cfg["brows"], "hat": ["white", "orange"],
		"hair_kind": data["WORKER_HAIRS"].map(func(h: Dictionary) -> String: return h["id"]),
		"skin": data["WORKER_SKINS"].map(func(s: Dictionary) -> Color: return Palette.from_rgb_int(int(s["skin"])))}
	var chances := {"glasses": cfg["glassesChance"], "ears_stick": cfg["earStickChance"], "bald": cfg["baldBackChance"], "gloves": cfg["gloveChance"], "notebook": cfg["notebookChance"]}
	var seen := {}
	var hits := {}
	var orange := 0
	const N := 2000
	for i in N:
		var l := WorkerLook.roll(i)
		for pair in [["height", "height"], ["age", "age"], ["head_width", "headWidth"], ["head_length", "headLength"], ["ear_scale", "earScale"]]:
			_check(_in(l[pair[0]], cfg[pair[1]]), "seed %d: %s = %s is outside %s" % [i, pair[0], l[pair[0]], cfg[pair[1]]])
		_check(_in(l.voice_pitch, data["WORKER_SOUNDS"]["pitch"]), "seed %d: voice pitch %s" % [i, l.voice_pitch])
		_check(_in(l.old, [0.0, 1.0]), "seed %d: old = %s" % [i, l.old])
		_check(l.nose != "red" or l.ruddy, "seed %d: a red nose without red cheeks" % i)
		for k in lists:
			_check(lists[k].has(l[k]), "seed %d: %s = %s is not in the data" % [i, k, l[k]])
			seen[[k, l[k]]] = true
		for k in chances:
			hits[k] = int(hits.get(k, 0)) + int(l[k])
		orange += int(l.hat == "orange")
	for k in lists:
		for v in lists[k]:
			_check(seen.has([k, v]), "%s = %s never comes up" % [k, v])
	for k in chances:
		var share := float(hits[k]) / N
		print("  %-10s %.3f (data %.2f)" % [k, share, chances[k]])
		_check(absf(share - float(chances[k])) < 0.05, "%s comes up %.3f, data says %.2f" % [k, share, chances[k]])
	print("  %-10s %.3f (data %.2f)" % ["orange hat", float(orange) / N, cfg["hatChance"]["orange"]])
	_check(absf(float(orange) / N - float(cfg["hatChance"]["orange"])) < 0.05, "orange hats: %d of %d" % [orange, N])

# The short palette has his colours by name; the data file stays the source.
func _colours() -> void:
	var c: Dictionary = GameData.load_data("railWorker")["WORKER_COLORS"]
	var used := {
		"coat": Palette.WORKER_COAT, "quilt": Palette.WORKER_QUILT, "trousers": Palette.WORKER_TROUSERS, "boots": Palette.WORKER_BOOTS,
		"bootSole": Palette.WORKER_BOOT_SOLE, "vest": Palette.WORKER_VEST, "vestDark": Palette.WORKER_VEST_DARK, "reflect": Palette.WORKER_REFLECT,
		"hatWhite": Palette.WORKER_HAT_WHITE, "hatOrange": Palette.WORKER_HAT_ORANGE, "hatBand": Palette.WORKER_HAT_BAND, "glove": Palette.WORKER_GLOVE,
		"notebook": Palette.WORKER_NOTEBOOK, "pen": Palette.GUARD_ARMBAND, "eyeWhite": Palette.GUARD_EYE_WHITE, "eye": Palette.GUARD_EYE,
		"mouth": Palette.GUARD_MOUTH, "nostril": Palette.WORKER_NOSTRIL, "stubble": Palette.GUARD_STUBBLE, "greyHair": Palette.GUARD_HAIR,
		"darkHair": Palette.GUARD_EYE, "glassesFrame": Palette.WORKER_GLASSES, "ruddy": Palette.WORKER_RUDDY,
	}
	for k in c:
		_check(used.has(k) and (used[k] as Color).is_equal_approx(Palette.from_rgb_int(int(c[k]))), "colour '%s' differs from railWorker.json" % k)

# World height of the lowest point of a foot's mesh.
func _sole(w: RailwayWorker, joint: String) -> float:
	var low := 9.0
	for n in (w._parts[joint] as Node3D).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for v in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			low = minf(low, (mi.global_transform * v).y)
	return low

func _pose(w: RailwayWorker) -> Array:
	return JOINTS.map(func(j: String) -> Transform3D: return (w._parts[j] as Node3D).transform)

func _biggest_jump(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, (a[i] as Transform3D).basis.get_rotation_quaternion().angle_to((b[i] as Transform3D).basis.get_rotation_quaternion()))
	return worst

func _floor(w: RailwayWorker, state: String, scale: float) -> void:
	w.speed_scale = scale
	w.play(state)
	for i in 60:
		w.advance(1.0 / 60.0)
	var low := 9.0
	var high := -9.0
	var lift := 0.0      # how high the other foot comes
	var tilt := 0.0      # fore-aft tilt of the soles
	for i in 150:   # 2.5 s: more than a whole walk cycle (about 1 s)
		w.advance(1.0 / 60.0)
		var l := _sole(w, "footL")
		var r := _sole(w, "footR")
		low = minf(low, minf(l, r))
		high = maxf(high, minf(l, r))
		lift = maxf(lift, maxf(l, r))
		for j in ["footL", "footR"]:
			tilt = maxf(tilt, absf((w._parts[j] as Node3D).global_basis.z.normalized().y))
	print("  %-8s x%.1f %.2f m man: lower sole %+.1f .. %+.1f mm, other foot up to %.0f mm, fore-aft tilt %.4f" % [state, scale, w.look.height, low * 1000.0, high * 1000.0, lift * 1000.0, tilt])
	_check(absf(low) < FLOOR_LIMIT and absf(high) < FLOOR_LIMIT, "%s x%.1f: the lower sole is %.1f .. %.1f mm off the floor" % [state, scale, low * 1000.0, high * 1000.0])
	_check(tilt < 0.001, "%s: a foot is tilted (%.4f)" % [state, tilt])

func _model(look_seed: int, chatty: bool) -> void:
	var w := RailwayWorker.create(look_seed)
	root.add_child(w)
	await process_frame
	w.set_process(false)
	_check(w.get_state() == "idle", "should start in idle")
	# The front is -Z: the hard hat's peak and the nose reach further that way than anything behind.
	var front := 0.0
	var back := 0.0
	var top := 0.0
	var tris := 0
	var meshes := w.find_children("*", "MeshInstance3D", true, false)
	for n in meshes:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size() / 3
	for n in (w._parts.head as Node3D).find_children("*", "MeshInstance3D", true, false):
		for v in (n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = (n as MeshInstance3D).global_transform * v
			front = minf(front, p.z)
			back = maxf(back, p.z)
			top = maxf(top, p.y)
	print("  seed %d: %d meshes, %d triangles; face reaches %.3f m forward (-Z), %.3f m back; %.2f m man, hat top at %.2f m" % [look_seed, meshes.size(), tris, -front, back, w.look.height, top])
	_check(-front > back + 0.02, "seed %d does not face -Z (front %.3f, back %.3f)" % [look_seed, -front, back])
	_check(meshes.size() == JOINTS.size() - 1, "seed %d: %d meshes, expected one per moving part" % [look_seed, meshes.size()])
	if not chatty:
		w.queue_free()
		return
	for f in [["idle", 1.0], ["walk", 0.6], ["walk", 1.0], ["walk", 1.6], ["walk", 3.1], ["inspect", 1.0], ["pee", 1.0]]:
		_floor(w, f[0], f[1])
	w.speed_scale = 1.0
	# Every pose is its own, and a change is eased: no joint jumps in one frame.
	w.play("idle")
	for i in 60:
		w.advance(1.0 / 60.0)
	var idle := _pose(w)
	for state in ["walk", "inspect", "pee", "alarm"]:
		var before := _pose(w)
		w.play(state)
		w.advance(1.0 / 60.0)
		_check(_biggest_jump(before, _pose(w)) < 0.35, "%s snaps in: %.2f rad in a frame" % [state, _biggest_jump(before, _pose(w))])
		for i in 45:
			w.advance(1.0 / 60.0)
		_check(_biggest_jump(idle, _pose(w)) > 0.3, "%s looks like idle" % state)
	w.play("moonwalk")
	_check(w.get_state() == "alarm", "an unknown state changed the state")
	# The pointing hand is up in front of him, the other is not.
	var hand := (w._parts.armR as Node3D).to_global(Vector3(0.0, -0.6, 0.0))
	print("  alarm: the pointing hand is at %.2f m, %.2f m in front" % [hand.y, -hand.z])
	_check(hand.z < -0.4 and hand.y > 1.0, "alarm does not point forward: %s" % hand)
	# The head turns by set_head_yaw, to his left (-X) for a positive angle.
	w.play("pee")
	w.set_head_yaw(0.8)
	for i in 60:
		w.advance(1.0 / 60.0)
	var face := (w._parts.head as Node3D).global_basis.z
	print("  head yaw 0.80: reads %.2f, he looks to x %.2f" % [w.head_yaw(), face.x])
	_check(face.x < -0.5 and absf(w.head_yaw() - 0.8) < 0.1, "set_head_yaw(0.8) looks to %s" % face)
	w.set_draw_range(60.0, 5.0)
	w.build(look_seed + 1)
	for n in w.find_children("*", "MeshInstance3D", true, false):
		_check((n as MeshInstance3D).visibility_range_end == 60.0, "the draw range is lost in a rebuild")
	w.queue_free()

func _run() -> void:
	_check(WorkerLook.roll(7) == WorkerLook.roll(7) and WorkerLook.roll_name(7) == WorkerLook.roll_name(7), "seed 7 gives two different men")
	var five := {}
	for i in range(1, 6):
		var l := WorkerLook.roll(i)
		five[[l.build, l.face_hair, l.jaw, l.nose, l.brows, l.hat, l.glasses, l.hair_kind]] = true
		print("  seed %d: %s, %d, %.2f m, %s, %s, jaw %s, nose %s, brows %s, hair %s, hat %s" % [i, WorkerLook.roll_name(i).full, l.age, l.height, l.build, l.face_hair, l.jaw, l.nose, l.brows, l.hair_kind, l.hat])
	_check(five.size() == 5, "5 seeds give only %d different men" % five.size())
	_looks()
	_colours()
	for i in range(1, 6):
		await _model(i, i == 1)
	if _fails.is_empty():
		print("WORKER MODEL OK")
		quit(0)
	else:
		for f in _fails:
			printerr("WORKER MODEL FAIL: " + f)
		print("WORKER MODEL FAIL: %d problems" % _fails.size())
		quit(1)
