# The guard's papirosa and its smoke (#1105), ported from src/raid/guardSmoke.js: every few seconds he draws on it (the ember
# glows, RailwayGuard tips his head back by head_lift()), then breathes out a grey puff; between drags a thin wisp curls up.
#
# RailwayGuard makes one on the first play("smoke") only, so a guard who never smokes pays nothing. Three draw calls while he
# smokes: the papirosa, the ember, and one MultiMesh with every bit of smoke. None of them casts a shadow or a light.
# Built in the model's frame (+Z forward). The smoke lives in world space, so it stays in the air when he walks off.
# Numbers: "smoke" in data/guard_model.json.
class_name GuardSmoke
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")
const TEX := 16   # px of the smoke picture: a few fat hard pixels, no soft sprite

static var _tex: ImageTexture

var cig: Node3D
var ember: MeshInstance3D
var smoke: MultiMeshInstance3D

var _n: Dictionary
var _model: Node3D
var _on := false
var _t := 0.0          # s into the current cycle
var _wisp_t := 0.0
var _exhaled := false
var _puffs: Array[Dictionary] = []   # the living ones: pos, vel, life, max, base, grow, alpha, roll

func _init(model: Node3D, head: Node3D, v: Dictionary, numbers: Dictionary) -> void:
	_model = model
	_n = numbers
	_t = randf() * float(_n.cycle)
	# At the corner of the mouth, set on the surface of the head the way the face is.
	var r: float = v.headR
	var sy: float = v.headStretch
	var x := 0.24 * r
	var y := -0.5 * r * sy
	cig = Node3D.new()
	cig.name = "papirosa"
	cig.position = Vector3(x, y, 0.95 * r * sqrt(maxf(0.05, 1.0 - pow(x / r, 2.0) - pow(y / (r * sy), 2.0))) - 0.004)
	cig.basis = Basis.from_euler(Vector3(0.38, 0.42, 0.0), EULER_ORDER_XYZ)   # drooping, out to the side
	head.add_child(cig)
	# A papirosa: a long empty cardboard mouthpiece, pinched flat where he bites it, and a short tobacco end with ash.
	var tube := G.rod(0.0055, 0.0055, 0.034, Palette.TEXT_PAPER, 6)
	var pinch := G.rod(0.0055, 0.0055, 0.016, Palette.PAPER, 6)
	pinch.scale.x = 0.6
	cig.add_child(G.at(pinch, 0.0, 0.0, 0.008))
	cig.add_child(G.at(tube, 0.0, 0.0, 0.031))
	cig.add_child(G.at(G.rod(0.0058, 0.0058, 0.003, Palette.PAPER, 6), 0.0, 0.0, 0.046))   # where the two are joined
	cig.add_child(G.at(G.rod(0.0050, 0.0055, 0.022, Palette.TEXT_PAPER, 6), 0.0, 0.0, 0.058))
	cig.add_child(G.at(G.rod(0.0050, 0.0050, 0.007, Palette.GUARD_SMOKE, 6), 0.0, 0.0, 0.0715))   # ash
	G.merge_parts(cig, [])
	ember = G.box(0.012, 0.012, 0.010, Palette.GUARD_EMBER_DIM)
	ember.material_override = G.glow_mat(Palette.GUARD_EMBER_DIM)   # own material: it glows and cools
	ember.position.z = 0.079
	cig.add_child(ember)
	cig.visible = false

	smoke = MultiMeshInstance3D.new()
	smoke.name = "Smoke"
	smoke.top_level = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = int(_n.pool)
	mm.visible_instance_count = 0
	smoke.multimesh = mm
	smoke.material_override = _smoke_mat(float(_n.smoke_glow))
	smoke.custom_aabb = AABB(Vector3(-1.5, -1.0, -1.5), Vector3(3.0, 3.0, 3.0))
	smoke.visible = false
	model.add_child(smoke)
	for m in cig.find_children("*", "MeshInstance3D", true, false) + [smoke]:
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Lit and in his mouth, or gone at once. Smoke already in the air fades by itself.
func set_on(on: bool) -> void:
	_on = on
	cig.visible = on

## How far (radians) the head tips back right now: a little, while he draws.
func head_lift() -> float:
	return sin(minf(1.0, _t / float(_n.inhale)) * PI) * float(_n.head_lift) if _on else 0.0

## The range of the guard's other meshes (the MultiMesh is no MeshInstance3D, so GuardGfx.set_draw_range misses it).
func set_draw_range(end: float, margin: float) -> void:
	for m in cig.find_children("*", "MeshInstance3D", true, false) + [smoke]:
		(m as GeometryInstance3D).visibility_range_end = end
		(m as GeometryInstance3D).visibility_range_end_margin = margin

## One step, after the pose of this frame is set.
func advance(dt: float) -> void:
	if not _model.is_inside_tree() or (not _on and _puffs.is_empty()):
		return
	var cam := _model.get_viewport().get_camera_3d()
	if _on:
		_drag(dt, cam)
	_drift(dt, cam)

func _drag(dt: float, cam: Camera3D) -> void:
	_t += dt
	if _t >= float(_n.cycle):
		_t = fmod(_t, float(_n.cycle))
		_exhaled = false
	var inhale: float = _n.inhale
	# Up while he draws, then slowly back down.
	var glow := _t / inhale if _t < inhale else maxf(0.0, 1.0 - (_t - inhale) / float(_n.cool))
	(ember.material_override as StandardMaterial3D).albedo_color = Palette.GUARD_EMBER_DIM.lerp(Palette.GUARD_EMBER, 0.25 + glow * 0.75)
	# Far off it would be smaller than one pixel and flicker: it keeps the size of about a pixel, bigger on the drag.
	var from := ember.global_position
	var far := cam.global_position.distance_to(from) if cam != null else 0.0
	var size := minf(far * float(_n.far_size) * lerpf(0.75, 1.25, glow), float(_n.far_size_max))
	ember.scale = Vector3.ONE * maxf(1.0, size / 0.012)

	_wisp_t -= dt
	if _wisp_t <= 0.0:
		_wisp_t = _n.wisp_every
		_emit(from, Vector3(randf_range(-0.02, 0.02), 0.22, randf_range(-0.02, 0.02)), _n.wisp, 0.0)
	if _t >= float(_n.exhale_at) and not _exhaled:
		_exhaled = true
		for i in 3:
			var vel := Vector3(randf_range(-0.05, 0.05), 0.12 + i * 0.03, 0.35 - i * 0.08)
			_emit(cig.global_position, _model.global_basis * vel, _n.puff, i * 0.2)

func _emit(from: Vector3, vel: Vector3, kind: Dictionary, extra_life: float) -> void:
	if _puffs.size() >= int(_n.pool):
		_puffs.pop_front()   # the oldest is nearly gone anyway
	var life := float(kind.life) + extra_life
	_puffs.append({"pos": from, "vel": vel, "life": life, "max": life, "base": float(kind.size), "grow": float(kind.grow),
		"alpha": float(kind.alpha), "roll": randf() * TAU})

# Up, wider and thinner. The quads are turned to the camera here, each with its own roll, so no two puffs look the same.
func _drift(dt: float, cam: Camera3D) -> void:
	var mm := smoke.multimesh
	smoke.global_transform = Transform3D(Basis(), _model.global_position + Vector3.UP * 1.6)
	var face := cam.global_basis.orthonormalized() if cam != null else Basis()
	var alive: Array[Dictionary] = []
	for p in _puffs:
		p.life -= dt
		if p.life <= 0.0:
			continue
		var age: float = 1.0 - p.life / p.max
		p.vel *= maxf(0.0, 1.0 - dt * 0.8)
		p.vel.y += dt * 0.05
		p.pos += p.vel * dt
		var size: float = p.base + p.grow * age
		mm.set_instance_transform(alive.size(), Transform3D(face * Basis(Vector3.BACK, p.roll) * Basis.from_scale(Vector3.ONE * size),
			p.pos - smoke.global_position))
		mm.set_instance_color(alive.size(), Color(Color.WHITE, p.alpha * sin(minf(1.0, age * 4.0) * PI / 2.0) * (1.0 - age)))
		alive.append(p)
	_puffs = alive
	mm.visible_instance_count = alive.size()
	smoke.visible = not alive.is_empty()

# Lit like everything else, so it is dark at night and shows up in the beam of a torch; `glow` keeps a trace of it in the shade.
static func _smoke_mat(glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Palette.GUARD_SMOKE
	m.albedo_texture = _smoke_tex()
	m.emission_enabled = true
	m.emission = Palette.GUARD_SMOKE
	m.emission_energy_multiplier = glow
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

# A ragged cloud in three steps of alpha, the same on every run (seeded).
static func _smoke_tex() -> ImageTexture:
	if _tex != null:
		return _tex
	var rng := RandomNumberGenerator.new()
	rng.seed = 1105
	var lumps := []
	for i in 5:
		var a := i * TAU / 5.0 + rng.randf() * 0.6
		lumps.append([Vector2(cos(a), sin(a)) * rng.randf_range(1.6, 3.2), rng.randf_range(3.2, 4.8)])
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	for y in TEX:
		for x in TEX:
			var at := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * TEX / 2.0
			var k := 0.0
			for l in lumps:
				k = maxf(k, 1.0 - at.distance_to(l[0]) / float(l[1]))
			k += rng.randf_range(-0.10, 0.10)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0 if k < 0.08 else (0.3 if k < 0.3 else (0.6 if k < 0.55 else 0.9))))
	_tex = ImageTexture.create_from_image(img)
	return _tex
