# A guard never freezes on the upright edge of a box (#1130, GuardPatrol._slide). No depot: one floor and one wagon-sized box.
#   godot --headless --path godot -s res://test/guard_edge_test.gd
# Puts a guard on 300 spots a hair apart where he just touches the corner that held him in depot 6, and walks him on for half a
# second. Plain move_and_slide must freeze on some of them (or the test proves nothing), the guard's own move on none.
# Prints "GUARD EDGE OK" (exit 0) or "GUARD EDGE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const WALK := Vector3(-0.115866, 0.0, 0.993265)   # the way he was heading when he froze
const STEPS := 30

var _held := 0   # spots round the garage corner he did not get away from

func _initialize() -> void:
	_run()

func _box(size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	root.add_child(b)

func _run() -> void:
	_box(Vector3(200.0, 1.0, 200.0), Vector3(82.0, -0.5, 98.0))
	_box(Vector3(10.2, 2.85, 3.04), Vector3(82.0, 2.275, 98.0))   # the wagon body in the graveyard
	var g := GuardPatrol.create({"id": "T"}, GameData.load_data("depot6/guards")["tuning"], true)
	g.drive_enabled = false
	root.add_child(g)
	await physics_frame
	await physics_frame
	_check_corner(g)
	var plain := _frozen(g, false)
	var own := _frozen(g, true)
	print("GUARD EDGE frozen on %d of 300 spots with plain move_and_slide, on %d with the guard's own move" % [plain, own])
	if _held > 0:
		printerr("GUARD EDGE FAIL: the corner of a garage held him on %d spots" % _held)
		quit(1)
	elif plain > 0 and own == 0:
		print("GUARD EDGE OK")
		quit(0)
	else:
		printerr("GUARD EDGE FAIL: " + ("he froze on %d spots" % own if own > 0 else "the trap is not reproduced any more"))
		quit(1)

# The corner that held the old guard at the east fence of depot 6 (#1165): he walks (nearly) straight at it, on his way past it.
func _check_corner(g: GuardPatrol) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	const CORNER := Vector3(87.1, 0.0, 99.52)   # of the wagon body
	for i in 60:
		g.global_position = CORNER + Vector3(0.002 + i * 0.004, 0.001, 0.6)   # its edge is a hair to one side of him, or more
		g.velocity = Vector3.ZERO
		for k in 240:
			var to := GuardPatrol._flat(CORNER + Vector3(0.2, 0.0, -6.0) - g.global_position).normalized()
			var hv := GuardPatrol._flat(g.velocity).move_toward(to, 4.0 * dt)
			g.velocity = Vector3(hv.x, g.velocity.y - 9.8 * dt, hv.z)
			g._slide(dt)
			if g.is_on_floor() and g.velocity.y < 0.0:
				g.velocity.y = 0.0
		if g.global_position.z > CORNER.z - 0.5:
			_held += 1

func _frozen(g: GuardPatrol, own: bool) -> int:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var n := 0
	for ix in 25:
		for iz in 12:
			var from := Vector3(87.39994 + ix * 0.000005, 0.000944, 99.5145 + iz * 0.001)
			g.global_position = from
			g.velocity = Vector3.ZERO
			for k in STEPS:
				g.velocity = WALK + Vector3(0.0, g.velocity.y - 9.8 * dt, 0.0)
				if own:
					g._slide(dt)
				else:
					g.move_and_slide()
				if g.is_on_floor() and g.velocity.y < 0.0:
					g.velocity.y = 0.0
			if GuardPatrol._flat(g.global_position - from).length() < WALK.length() * dt * STEPS * 0.5:
				n += 1
	return n
