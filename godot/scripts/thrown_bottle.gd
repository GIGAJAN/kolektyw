# The empty glass bottle (#755): a loud lure. Flies like any throwable (thrown_stone.gd; numbers: data/throwing.json ITEMS.bottle)
# but smashes where it lands: a glass sound, and shards on the ground for restSeconds. It also smashes on a guard instead of passing
# through him: a chest sphere (bodyChest / bodyRadius) and a head sphere at his eyes (guard_brain.json stagger.headRadius). With
# effect "stagger" a hit on the head staggers him (#758, GuardBrain.stagger).
class_name ThrownBottle
extends ThrownStone

const BottleSound := preload("res://scripts/bottle_sound.gd")
const SausageScript := preload("res://scripts/thrown_sausage.gd")

var _thrower: Object = null
var _thrown_from := Vector3.ZERO   # where the thrower stood at the throw

const SIDES := 8
# [height, radius] from the dented bottom to the lip: a 0.5 l bottle, 28 cm
const PROFILE := [[-0.128, 0.0], [-0.14, 0.03], [-0.132, 0.036], [-0.07, 0.036], [0.015, 0.036], [0.04, 0.036],
	[0.062, 0.027], [0.085, 0.015], [0.128, 0.013], [0.13, 0.016], [0.14, 0.015]]

func _init() -> void:
	what = "bottle"

func _ready() -> void:
	super._ready()
	# Noted now, as it leaves the hand: a staggered guard goes looking where it was thrown from, not where you are by then.
	_thrown_from = get_meta("start", Vector3.ZERO)
	if has_meta("from"):   # a friend's throw: exclude holds my own body, not his
		_thrown_from = get_meta("from")
	elif not exclude.is_empty():
		_thrower = instance_from_id(PhysicsServer3D.body_get_object_instance_id(exclude[0]))
		if _thrower is Node3D:
			_thrown_from = (_thrower as Node3D).global_position

# Green glass and a dirty paper label, one shade per corner so no face is flat. Along y, centred: hand, flight and floor share it.
static func build_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 755
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for p: Array in PROFILE:
		var ring := []
		for k in SIDES + 1:
			var a := TAU * (k % SIDES) / SIDES
			ring.append(Vector3(cos(a) * p[1], p[0], sin(a) * p[1]))
		rings.append(ring)
	for i in PROFILE.size() - 1:
		var label := i == 3   # the band between -0.07 and 0.015
		for k in SIDES:
			var base: Color = Palette.PAPER.lerp(Palette.DIRT, 0.25) if label else (Palette.PAINT_GREEN_FADED if k == 1 else Palette.GUARD_BOTTLE)
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				st.set_color(base.lerp(Palette.NEAR_BLACK, rng.randf() * 0.35))
				st.add_vertex(rings[c[0]][c[1]])
	st.generate_normals()
	return st.commit()

# What is left: the neck on its side and a scatter of curved slivers, within ~0.3 m.
static func build_shards() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 756
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 22:
		var at := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * sqrt(rng.randf()) * 0.3
		var size := rng.randf_range(0.012, 0.04)
		var turn := rng.randf() * TAU
		var col := Palette.GUARD_BOTTLE if i % 5 else Palette.PAPER.lerp(Palette.DIRT, 0.3)   # a few bits of label
		for k in 3:
			var v := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * k / 3.0) * size * rng.randf_range(0.4, 1.0)
			st.set_color(col.lerp(Palette.PAINT_GREEN_FADED, rng.randf() * 0.6))
			st.add_vertex(at + v + Vector3.UP * rng.randf_range(0.001, 0.014))
	for k in SIDES:   # the neck, broken off jagged
		var ring := []
		for e: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
			var a: float = TAU * e[0] / SIDES
			var x := 0.0 if e[1] == 1 else 0.05 + 0.02 * float(int(e[0]) % SIDES % 3)
			ring.append(Vector3(0.06 - x, 0.016 + sin(a) * 0.015, 0.04 + cos(a) * 0.015))
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(Palette.GUARD_BOTTLE.lerp(Palette.NEAR_BLACK, rng.randf() * 0.4))
			st.add_vertex(ring[i])
	st.generate_normals()
	return st.commit()

func _physics_process(dt: float) -> void:
	if not has_landed and _age + dt < float(_cfg["maxFlightSeconds"]):
		var v := velocity - Vector3.UP * float(_cfg["gravity"]) * dt
		var from := global_position
		var to := from + v * dt
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, exclude))
		if not wall.is_empty():
			to = wall["position"]   # a man behind a wall is not hit
		var body := _body_hit(from, to)
		if not body.is_empty():
			_age += dt
			velocity = v
			_land(body)
			return
	super._physics_process(dt)

# The first guard the step from..to goes through, as a ray-like hit ({} = none); "head" says it was his head.
func _body_hit(from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	var near := INF
	var r := float(_cfg["bodyRadius"])
	var head_r := float((GameData.load_data("guard_brain")["stagger"] as Dictionary)["headRadius"])
	for g in get_tree().get_nodes_in_group("guard"):
		var man := g as GuardPatrol
		var chest := man.global_position + Vector3.UP * float(_cfg["bodyChest"])
		var at := _entry(from, to, chest, r)
		var on_head := _entry(from, to, man.eye_position(), head_r)
		if not on_head.is_finite() and at.is_finite():
			# The chest ball is broad and reaches up round the chin: a bottle whose line carries on into the head hit the head.
			var ahead := _entry(at, at + (to - from).normalized() * r * 2.0, man.eye_position(), head_r)
			if ahead.is_finite() and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, ahead, 1, exclude)).is_empty():
				on_head = ahead
		var head := on_head.is_finite()
		if not at.is_finite() or (head and from.distance_to(on_head) < from.distance_to(at)):
			at = on_head
		if at.is_finite() and from.distance_to(at) < near:
			near = from.distance_to(at)
			best = {"position": at, "normal": Vector3.ZERO, "collider": g, "head": head}
	return best

# Where the step from..to first enters the ball (from itself if it starts inside); Vector3.INF = it does not.
static func _entry(from: Vector3, to: Vector3, centre: Vector3, r: float) -> Vector3:
	if from.distance_to(centre) <= r:
		return from
	var cut := Geometry3D.segment_intersects_sphere(from, to, centre, r)
	return Vector3.INF if cut.is_empty() else cut[0]

func _land(hit: Dictionary) -> void:
	# Before the noise: a staggered man hears nothing, his neighbours hear the smash as usual.
	var man := hit.get("collider") as GuardPatrol
	var brain: GuardBrain = null if man == null else man.get_node_or_null("Brain") as GuardBrain
	if brain != null:
		brain.smashed_on_me = hit["position"]
		if hit.get("head", false) and String(_cfg["effect"]) == "stagger":
			brain.stagger(_thrown_from, _thrower)
	super._land(hit)
	_mesh.mesh = build_shards()
	_mesh.material_override = SausageScript.material()   # plain vertex colours, both sides
	_mesh.scale = Vector3.ONE
	_mesh.rotation = Vector3(0.0, _rng.randf() * TAU, 0.0)
	# the glass falls to the ground, also from a chest or a wall
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(land_pos + Vector3.UP * 0.05, land_pos + Vector3.DOWN * 6.0, 1, exclude))
	if not down.is_empty():
		_mesh.global_position = down["position"]
	_mesh.reset_physics_interpolation()

func _level_of(row: Dictionary) -> float:
	return minf(super._level_of(row), 1.0)

func _ring(_row: Dictionary) -> void:
	BottleSound.play_at(get_tree(), land_pos, float(_cfg["volume"]))
