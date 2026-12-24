# The stacks of the wagon graveyard: old wheelsets, three with two on top, and piles of worn-out sleepers, each pile laid by hand: every sleeper
# lies a little off, some have been taken from the top. Solid cover, so they stay inside their colliders (places/depot6_old/
# graveyard.place.json: 3.2 x 2.2 m and 1.7 x 2.8 m, 1.95 m high). Where: data/depot2.json GRAVEYARD, how: data/depot6/wrecks.json "stacks".
# All of them are one mesh. Frame: the plan of the depot round `mid`, y from the ground (m).
class_name Depot6WreckStacks
extends RefCounted

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Gear := preload("res://scripts/depot6/depot6_running_gear.gd")

const SETS := [Vector2(-1.05, 0.0), Vector2(0.0, 0.0), Vector2(1.05, 0.0), Vector2(-0.52, 0.875), Vector2(0.52, 0.875)]   # where a wheelset lies: along the stack, up
const LAYERS := 11

static func draw(p: Pen, gy: Dictionary, o: Dictionary, mid: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	for k in (gy["wheelStacks"] as Array).size():
		rng.seed = int(o["seed"]) + k
		p.xf = _at(gy["wheelStacks"][k], mid)
		wheels(p, rng)
	for k in (gy["sleeperStacks"] as Array).size():
		rng.seed = int(o["seed"]) + 100 + k
		p.xf = _at(gy["sleeperStacks"][k], mid)
		sleepers(p, int((o["taken"] as Array)[k]), rng)
	p.xf = Transform3D.IDENTITY

static func _at(s: Array, mid: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5 * float(s[2])), Vector3(float(s[0]) - mid.x, 0.0, float(s[1]) - mid.y))

static func wheels(p: Pen, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	var from := p.uv2.size()
	for q: Vector2 in SETS:
		var up := Gear.WHEEL_R + Gear.FLANGE + q.y
		var turn := Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.02, 0.02)) * Basis(Vector3.RIGHT, rng.randf() * TAU)
		p.xf = home * Transform3D(turn, Vector3(q.x + rng.randf_range(-0.02, 0.02), up, rng.randf_range(-0.03, 0.03))) * Transform3D(Basis.IDENTITY, Vector3(0, -Gear.WHEEL_R, 0))
		Gear.wheelset(p, 0.0)
		p.paint("steel", Pen.GEAR, 0.0, 0.3)
		for s: float in [-1.0, 1.0]:   # the journals the axle boxes ran on
			p.lathe(Vector3(0, Gear.WHEEL_R, 0), Vector3(s, 0, 0), Vector3.UP, [Vector2(0.075, 0.79), Vector2(0.065, 1.04), Vector2(0.0, 1.04)], 5)
	for i in range(from, p.uv2.size()):   # no rail has rubbed them and no train has oiled them for years: scrap, not running gear
		p.uv2[i].y = Pen.SCRAP
	p.xf = home

static func sleepers(p: Pen, taken: int, rng: RandomNumberGenerator) -> void:
	var home := p.xf
	for layer in LAYERS:
		for k in 4:
			if layer == LAYERS - 1 and k < taken or layer == LAYERS - 2 and k < taken - 3:
				continue
			var long := rng.randf_range(2.42, 2.6)
			var at := Vector3(-0.51 + k * 0.34 + rng.randf_range(-0.035, 0.035), 0.085 + layer * 0.175, rng.randf_range(-0.09, 0.09))
			var last := layer == LAYERS - 1 and k == 3 and taken > 1
			var turn := 0.13 if last else rng.randf_range(-0.018, 0.018)
			p.xf = home * Transform3D(Basis.from_euler(Vector3(0, turn, rng.randf_range(-0.03, 0.03))), at if not last else at - Vector3(0.18, 0, 0))
			var w := rng.randf_range(0.115, 0.135)
			p.paint("boards", Pen.PLANK, rng.randf_range(-0.1, 0.55))
			p.box(Vector3(-w, -0.08, -long * 0.5), Vector3(w, 0.08, long * 0.5))
			if layer >= LAYERS - 2 or k in [0, 3]:   # a plate or its rusty print where the rail lay
				if rng.randf() < 0.3:
					var z := (0.76 if rng.randf() < 0.5 else -0.76) + rng.randf_range(-0.05, 0.05)
					p.paint("steel", Pen.SCRAP, 0.0)
					p.box(Vector3(-w * 0.9, 0.08, z - 0.14), Vector3(w * 0.9, 0.095, z + 0.14), "y")
	p.xf = home
