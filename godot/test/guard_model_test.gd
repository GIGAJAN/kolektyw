# Railway guard model (#534): every variant builds, every state plays and changes the pose, unknown states are
# ignored, the smoke break shows the papirosa and darkens the torch (#1105), the torch switches a real SpotLight3D, and the head turns toward a point at the side.
#   godot --headless --path godot -s res://test/guard_model_test.gd
# Prints "GUARD MODEL OK" (exit 0) or "GUARD MODEL FAIL: <reason>" (exit 1).
extends SceneTree

const STATES := ["idle", "walk", "run", "look_around", "crouch_look", "shine_torch", "cuff", "stagger", "smoke"]

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

# A snapshot of the joints, to compare poses.
func _pose(g: RailwayGuard) -> Array:
	var p: Dictionary = g._parts
	var out := []
	for k in ["body", "upper", "legL", "legR", "kneeL", "armL", "armR", "head", "torch"]:
		out.append((p[k] as Node3D).basis)
		out.append((p[k] as Node3D).position)
	return out

func _same(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] is Basis:
			if not (a[i] as Basis).is_equal_approx(b[i]):
				return false
		elif not (a[i] as Vector3).is_equal_approx(b[i]):
			return false
	return true

# A smoke break (#1105): nothing is built before it, the papirosa shows only in it, the torch goes dark without
# is_torch_on() changing, and leaving it hides the papirosa at once while the smoke in the air fades.
func _smoke_break(packed: PackedScene, variant: String) -> void:
	var g := packed.instantiate() as RailwayGuard
	g.variant = variant
	root.add_child(g)
	await process_frame
	g.set_process(false)   # only the fixed steps below
	var beam := g._parts.beam as SpotLight3D
	var meshes := g.find_children("*", "GeometryInstance3D", true, false).size()
	for state in STATES:
		if state != "smoke":
			g.play(state)
			g.advance(0.05)
	_check(g._smoke == null and g.find_children("*", "GeometryInstance3D", true, false).size() == meshes, "%s: the papirosa was built before he smoked" % variant)
	g.set_draw_range(60.0, 5.0)
	for state in STATES:
		if state == "smoke":
			continue
		g.play("smoke")
		var most := 0
		var lift := 0.0
		for i in 140:   # 7 s: more than one drag
			g.advance(0.05)
			most = maxi(most, g._smoke.smoke.multimesh.visible_instance_count)
			lift = maxf(lift, g._smoke.head_lift())
		_check(g._smoke.cig.is_visible_in_tree(), "%s: no papirosa while he smokes" % variant)
		_check(most >= 6 and most <= 12, "%s: %d bits of smoke at most" % [variant, most])
		_check(lift > 0.1, "%s: the head does not tip back (%.2f)" % [variant, lift])
		_check(g.is_torch_on() and not beam.visible, "%s: the torch: is_torch_on %s, light %s" % [variant, g.is_torch_on(), beam.visible])
		_check((-beam.global_basis.z).y < -0.7, "%s: the dark torch does not point at the ground" % variant)
		g.play(state)
		_check(not g._smoke.cig.visible, "%s: papirosa still shown in %s" % [variant, state])
		_check(g.is_torch_on() and beam.visible, "%s: the beam is not back in %s" % [variant, state])
		g.advance(0.05)
		_check(g._smoke.smoke.visible, "%s: the smoke in the air vanished at once" % variant)
		for i in 60:
			g.advance(0.05)
		_check(not g._smoke.smoke.visible, "%s: the smoke never fades" % variant)
	# The papirosa sits on his face, not inside the head or in front of it.
	var at := g._smoke.cig.position
	var r: float = g._v.headR
	_check(at.z > r * 0.6 and at.z < r, "%s: papirosa at %s, head radius %.3f" % [variant, at, r])
	var extra := g._smoke.cig.find_children("*", "MeshInstance3D", true, false) + [g._smoke.smoke]
	_check(extra.size() <= 3, "%s: %d extra draw calls" % [variant, extra.size()])
	for m in extra:
		var gi := m as GeometryInstance3D
		_check(gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: %s casts a shadow" % [variant, gi.name])
		_check(is_equal_approx(gi.visibility_range_end, 60.0), "%s: %s ignores the draw range" % [variant, gi.name])
	# Switched off by the brain during the smoke, the torch stays off afterwards. A rebuild in the middle keeps the smoke going.
	g.play("smoke")
	g.set_torch(true)
	_check(not beam.visible, "%s: set_torch(true) lit the torch while he smokes" % variant)
	g.set_torch(false)
	g.build(variant)
	_check(g._smoke != null and g._smoke.cig.visible, "%s: a rebuild took the papirosa away" % variant)
	g.play("idle")
	_check(not g.is_torch_on() and not (g._parts.beam as SpotLight3D).visible, "%s: a torch switched off came back on" % variant)
	g.queue_free()
	await process_frame

func _run() -> void:
	var packed := load("res://scenes/npc/railway_guard.tscn") as PackedScene
	_check(packed != null, "railway_guard.tscn does not load")
	if packed == null:
		_finish()
		return
	for variant in ["kaban", "suchar", "kapiszon", "musor", "nonsense"]:
		var g := packed.instantiate() as RailwayGuard
		g.variant = variant
		root.add_child(g)
		await process_frame
		_check(g.get_node_or_null("Model") != null, "%s: no Model node" % variant)
		_check(g.get_state() == "idle", "%s: should start in idle" % variant)
		_check(g.find_children("*", "MeshInstance3D", true, false).size() > 10, "%s: too few meshes" % variant)
		# The model faces -Z: the beam light shines out the front (its own -Z, turned by the model).
		var beam := g.find_child("Beam", true, false) as SpotLight3D
		_check(beam != null, "%s: no SpotLight3D" % variant)
		if beam != null:
			_check((-beam.global_transform.basis.z).dot(Vector3.FORWARD) > 0.9, "%s: beam does not point forward (-Z)" % variant)
			_check(not beam.shadow_enabled, "%s: beam shadows should be off" % variant)
		# Idle pose after a few frames, then each state.
		for i in 5:
			g.advance(0.05)
		var idle := _pose(g)
		for state in STATES:
			g.play(state)
			_check(g.get_state() == state, "%s: play(%s) did not set the state" % [variant, state])
			for i in 40:
				g.advance(0.05)
			if state != "idle":
				_check(not _same(idle, _pose(g)), "%s: %s looks the same as idle" % [variant, state])
		# An unknown state keeps the old one.
		g.play("cuff")
		g.play("moonwalk")
		_check(g.get_state() == "cuff", "%s: unknown state changed the state" % variant)
		# Cuff pose: the cuffs are in the hand.
		for i in 20:
			g.advance(0.05)
		_check((g._parts.handCuffs as Node3D).visible, "%s: cuffs not shown in cuff" % variant)
		g.play("idle")
		for i in 20:
			g.advance(0.05)
		_check(not (g._parts.handCuffs as Node3D).visible, "%s: cuffs still shown after cuff" % variant)
		# Torch.
		g.set_torch(false)
		_check(beam != null and not beam.visible, "%s: set_torch(false) left the light on" % variant)
		g.set_torch(true)
		_check(beam != null and beam.visible, "%s: set_torch(true) left the light off" % variant)
		# Walk really moves the legs both ways.
		g.play("walk")
		var left_min := 9.0
		var left_max := -9.0
		for i in 120:
			g.advance(0.03)
			var a: float = (g._parts.legL as Node3D).rotation.x
			left_min = minf(left_min, a)
			left_max = maxf(left_max, a)
		_check(left_max - left_min > 0.5, "%s: walk swings the leg only %.2f rad" % [variant, left_max - left_min])
		# Looking at a point to the side turns the head that way, and the body stays.
		g.play("idle")
		for i in 40:
			g.advance(0.05)
		var before: float = (g._parts.head as Node3D).rotation.y
		var left_point := g.to_global(Vector3(-5.0, 1.6, -1.0))   # Godot: -X is to the left of a guard facing -Z
		var right_point := g.to_global(Vector3(5.0, 1.6, -1.0))
		g.look_at_point(left_point)
		for i in 60:
			g.advance(0.05)
		var left_turn: float = (g._parts.head as Node3D).rotation.y
		var left_dir := -beam.global_transform.basis.z
		_check(left_dir.dot((left_point - beam.global_position).normalized()) > 0.97, "%s: beam does not aim at the left point" % variant)
		g.look_at_point(right_point)
		for i in 60:
			g.advance(0.05)
		var right_turn: float = (g._parts.head as Node3D).rotation.y
		var right_dir := -beam.global_transform.basis.z
		_check(right_dir.dot((right_point - beam.global_position).normalized()) > 0.97, "%s: beam does not aim at the right point" % variant)
		_check(left_turn > before + 0.5, "%s: head did not turn left (%.2f -> %.2f)" % [variant, before, left_turn])
		_check(right_turn < before - 0.5, "%s: head did not turn right (%.2f -> %.2f)" % [variant, before, right_turn])
		_check(absf(left_turn) <= deg_to_rad(70.0) + 0.05, "%s: head yaw not clamped (%.2f)" % [variant, left_turn])
		# The body itself never turns: only the head and the beam follow.
		_check(absf(g.rotation.y) < 0.0001 and absf((g._parts.upper as Node3D).rotation.y) < 0.01, "%s: the body turned with the look" % variant)
		# Let go: the head comes back to the front.
		g.clear_look()
		for i in 60:
			g.advance(0.05)
		_check(absf((g._parts.head as Node3D).rotation.y) < 0.3, "%s: head did not come back after clear_look" % variant)
		g.queue_free()
		await process_frame
		await _smoke_break(packed, variant)
	_check(GuardPose.STATE_WEIGHTS.keys().find("smoke") == 8, "smoke is not state 8: the network sends the index")
	_finish()

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD MODEL OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD MODEL FAIL: " + f)
		print("GUARD MODEL FAIL: %d problems" % _fails.size())
		quit(1)
