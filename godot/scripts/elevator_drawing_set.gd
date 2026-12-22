# The build board of the elevator (#688): planks on two stakes in the yard, the blueprint and the bill nailed to them, a
# tarpaulin with what you brought on the left, a pallet with what was delivered on the right. Only looked at from one camera
# (nobody walks here): no collisions. The ground is y 0, x is right. Pictures: elevator_drawing_art.gd (materials/elevator/);
# the metals are the scrapyard's own heaps (scrapyard_scale_set.gd), so steel looks like steel in both places.
extends "res://scripts/bench_set.gd"

const Art := preload("res://scripts/elevator_drawing_art.gd")
const Metals := preload("res://scripts/scrapyard_scale_set.gd")

const BOARD := Vector2(1.4, 0.68)
const BOARD_AT := Vector3(0.0, 0.535, -0.34)
const LEAN := -9.0
const PLAN := Vector2(0.8, 0.595)
const BILL := Vector2(0.37, 0.53)
const SACK_AT := Vector3(-0.37, 0.0, -0.04)
const PALLET_AT := Vector3(0.4, 0.0, -0.05)
const PALLET := Vector3(0.72, 0.075, 0.36)

var board: Node3D
var plan_node: Node3D
var bill_node: Node3D

var _plan_mat: StandardMaterial3D
var _bill_mat: StandardMaterial3D
var _metals: Node3D

func _init() -> void:
	dir = Art.DIR

func build(cfg: Dictionary) -> void:
	_rng.seed = 688
	_metals = Metals.new()  # only its heap() is used
	add_child(_metals)
	_yard()
	_board()
	_sack()
	_pallet()
	_things()
	hang_lamp(cfg)
	_lamp.light_color = Palette.FLASHLIGHT.lerp(Palette.DAYLIGHT_COLD, 0.55)  # a site lamp on a long cord: a blueprint must stay blue

# ---- the yard ----

func _yard() -> void:
	var st := _st()
	_quad(st, Vector3(-1.5, 0, -1.65), Vector3(1.5, 0, -1.65), Vector3(1.5, 0, 0.65), Vector3(-1.5, 0, 0.65))
	_done(st, "ground")
	st = _st()
	_quad(st, Vector3(-2.2, 1.85, -1.64), Vector3(2.2, 1.85, -1.64), Vector3(2.2, -0.05, -1.64), Vector3(-2.2, -0.05, -1.64))
	var far := _done(st, "yard")
	(far.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # far away: neither lamp reaches it
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _board() -> void:
	board = Node3D.new()
	board.name = "Board"
	board.position = BOARD_AT
	board.rotation_degrees = Vector3(LEAN, 0.0, -0.7)
	add_child(board)
	# Five planks: each its own length and thickness, one picture across all of them
	var st := _st()
	var edge := _st()
	var h := BOARD.y / 5.0
	for i in 5:
		var x0 := -BOARD.x * 0.5 + _rng.randf_range(0.0, 0.035)
		var x1 := BOARD.x * 0.5 - _rng.randf_range(0.0, 0.035)
		var y1 := BOARD.y * 0.5 - i * h - 0.002
		var y0 := y1 - h + 0.004
		var z := _rng.randf_range(-0.004, 0.0)
		_quad(st, Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), Vector3(x0, y0, z), Rect2(x0 / BOARD.x + 0.5, i / 5.0, (x1 - x0) / BOARD.x, 0.2))
		_quad(edge, Vector3(x0, y1, z - 0.024), Vector3(x1, y1, z - 0.024), Vector3(x1, y1, z), Vector3(x0, y1, z), Rect2(0, 0, 1, 1))
		for x: float in [x0, x1]:
			_quad(edge, Vector3(x, y1, z), Vector3(x, y1, z - 0.024), Vector3(x, y0, z - 0.024), Vector3(x, y0, z), Rect2(0.2 * i, 0, 0.03, 1))
	_done(st, "board", board)
	_done(edge, "board_edge", board)
	st = _st()
	for x: float in [-0.53, 0.53]:
		var xf := _at(Vector3(x, -0.12, -0.045), Vector3(0, 0, 1.2 * signf(x)))
		for f: Array in [[Vector3(-0.03, 0.54, 0.02), Vector3(0.03, 0.54, 0.02), 1.0], [Vector3(0.03, 0.54, 0.02), Vector3(0.03, 0.54, -0.02), 0.6], [Vector3(-0.03, 0.54, -0.02), Vector3(-0.03, 0.54, 0.02), 0.6], [Vector3(-0.03, 0.54, -0.02), Vector3(0.03, 0.54, -0.02), 0.0]]:
			var a: Vector3 = f[0]
			var b: Vector3 = f[1]
			if f[2] == 0.0:
				_quad(st, xf * a, xf * b, xf * Vector3(0.03, 0.54, 0.02), xf * Vector3(-0.03, 0.54, 0.02), Rect2(0.1, 0, 0.3, 0.04))
			else:
				_quad(st, xf * a, xf * b, xf * (b - Vector3.UP * 1.02), xf * (a - Vector3.UP * 1.02), Rect2(0.35 if x > 0.0 else 0.0, 0, 0.3 * f[2], 1))
	_done(st, "stake", board)
	plan_node = _paper(Vector3(-0.268, 0.008, 0.004), 0.9, PLAN, [0.0, 0.333, 0.667, 1.0], [0.0, 0.5, 1.0], "blueprint")
	_plan_mat = (plan_node.get_child(0) as MeshInstance3D).material_override
	bill_node = _paper(Vector3(0.37, -0.012, 0.004), -2.2, BILL, [0.0, 0.5, 1.0], [0.0, 0.5, 1.0], "bill")
	_bill_mat = (bill_node.get_child(0) as MeshInstance3D).material_override

# A folded sheet, nailed at its corners: it stands off the planks along the folds and curls at the free lower corner.
func _paper(at: Vector3, turn: float, size: Vector2, xs: Array, ys: Array, tex: String) -> Node3D:
	var g := Node3D.new()
	g.position = at
	g.rotation_degrees.z = turn
	board.add_child(g)
	var p := func(i: int, j: int) -> Vector3:
		var lift := 0.0
		if i > 0 and i < xs.size() - 1:
			lift += 0.007 if i % 2 else -0.001
		if j > 0 and j < ys.size() - 1:
			lift += 0.005
		if j == ys.size() - 1:
			lift += 0.02 if i == xs.size() - 1 else 0.004
		return Vector3((xs[i] - 0.5) * size.x, (0.5 - ys[j]) * size.y, lift)
	var st := _st()
	for j in ys.size() - 1:
		for i in xs.size() - 1:
			_quad(st, p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1), Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]))
	var m := _new_mat(load(Art.DIR + tex + ".png"))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # torn edges
	m.alpha_scissor_threshold = 0.5
	_done(st, tex, g).material_override = m
	return g

func set_plan(img: Image) -> void:
	_plan_mat.albedo_texture = ImageTexture.create_from_image(img)

func set_bill(img: Image) -> void:
	_bill_mat.albedo_texture = ImageTexture.create_from_image(img)

# Where a pixel of a paper is in the world, and which pixel of it a look falls on ((-1, -1) = beside it).
static func on_paper(node: Node3D, size: Vector2, px: Vector2) -> Vector3:
	return node.global_transform * Vector3(px.x / Art.PPM - size.x * 0.5, size.y * 0.5 - px.y / Art.PPM, 0.005)

static func paper_under(node: Node3D, size: Vector2, from: Vector3, way: Vector3) -> Vector2:
	var inv := node.global_transform.affine_inverse()
	var o := inv * from
	var d := inv.basis * way
	if absf(d.z) < 1e-5:
		return -Vector2.ONE
	var p := o - d * (o.z / d.z)
	if absf(p.x) > size.x * 0.5 or absf(p.y) > size.y * 0.5:
		return -Vector2.ONE
	return Vector2(p.x + size.x * 0.5, size.y * 0.5 - p.y) * Art.PPM

# ---- on the ground ----

func _sack() -> void:  # the tarpaulin does not lie flat
	var st := _st()
	var cols := 7
	var rows := 4
	var hs := []
	for i in (cols + 1) * (rows + 1):
		hs.append(_rng.randf_range(0.002, 0.012))
	var p := func(i: int, j: int) -> Vector3:
		return SACK_AT + Vector3((float(i) / cols - 0.5) * 0.76 + (j - 2) * 0.008, hs[j * (cols + 1) + i], (float(j) / rows - 0.5) * 0.42)
	for j in rows:
		for i in cols:
			_quad(st, p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1), Rect2(float(i) / cols, float(j) / rows, 1.0 / cols, 1.0 / rows))
	var m := _done(st, "sack")
	(m.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR

func _pallet() -> void:
	var g := Node3D.new()
	g.position = PALLET_AT
	g.rotation_degrees.y = -3.0
	add_child(g)
	var top := _st()
	var edge := _st()
	var n := 5
	var w := PALLET.x * 0.5
	for i in n:
		var z0 := -PALLET.z * 0.5 + i * PALLET.z / n + 0.004
		var z1 := z0 + PALLET.z / n - 0.012
		var y := PALLET.y + _rng.randf_range(-0.003, 0.002)
		_quad(top, Vector3(-w, y, z0), Vector3(w, y, z0), Vector3(w, y, z1), Vector3(-w, y, z1), Rect2(0, i / float(n), 1, 1.0 / n))
		_quad(edge, Vector3(-w, y, z1), Vector3(w, y, z1), Vector3(w, y - 0.016, z1), Vector3(-w, y - 0.016, z1), Rect2(0, 0.0, 1, 0.2))
		_quad(edge, Vector3(-w, y, z0), Vector3(-w, y, z1), Vector3(-w, y - 0.016, z1), Vector3(-w, y - 0.016, z0), Rect2(0, 0, 0.1, 0.2))
	for x: float in [-w + 0.05, 0.0, w - 0.05]:
		_bx(edge, _at(Vector3(x, (PALLET.y - 0.018) * 0.5, 0.0)), Vector3(0.09, PALLET.y - 0.018, PALLET.z - 0.02), 0.5)
	_done(top, "pallet", g)
	_done(edge, "pallet_edge", g)

func _things() -> void:
	# A shovel leaning on the board
	var g := Node3D.new()
	g.position = Vector3(0.79, 0.015, -0.12)
	g.rotation_degrees = Vector3(-17.0, 24.0, 6.0)
	add_child(g)
	var st := _st()
	for q: Array in [[Vector3(-0.07, 0.2, 0.0), Vector3(0.0, 0.215, -0.018), Vector3(0.0, 0.0, 0.012), Vector3(-0.055, 0.05, 0.012), 0.0], [Vector3(0.0, 0.215, -0.018), Vector3(0.07, 0.2, 0.0), Vector3(0.055, 0.05, 0.012), Vector3(0.0, 0.0, 0.012), 0.5]]:
		_quad(st, q[0], q[1], q[2], q[3], Rect2(q[4], 0, 0.5, 1))
	_done(st, "shovel", g)
	st = _st()
	_tube(st, [Vector3(0, 0.17, -0.008), Vector3(0, 0.45, -0.004), Vector3(0.004, 0.9, 0.0)], 0.0125, 6, false, 0.75)
	_done(st, "shaft", g)
	# Bricks: one holds the tarpaulin, two are left over
	st = _st()
	for q: Array in [[Vector3(-0.71, 0.034, 0.1), Vector3(0, 24, 0)], [Vector3(-0.82, 0.034, -0.3), Vector3(0, -12, 0)], [Vector3(-0.8, 0.1, -0.29), Vector3(0, 31, 0)]]:
		_bx(st, _at(q[0], q[1]), Vector3(0.2, 0.062, 0.1), 0.45)
	_done(st, "brick")

# ---- what you bring ----

# One heap standing on its origin, about 0.12 across; money is a few bundles.
func heap(id: String) -> Node3D:
	if id != "money":
		return _metals.heap(id)
	return _bundles([[-0.026, 0.0, -0.012, 8.0], [0.034, 0.0, 0.018, 98.0], [-0.012, 0.0, 0.042, -14.0], [-0.012, 0.015, 0.006, 24.0], [0.012, 0.03, 0.01, 70.0]])

# A small part of a heap: a bucket of metal, or one bundle.
func portion(id: String) -> Node3D:
	if id == "money":
		return _bundles([[0.0, 0.0, 0.0, 12.0]])
	var g := Node3D.new()
	var st := _st()
	_cy(st, Transform3D.IDENTITY, 0.036, 0.05, 0.072, 12, true, false)
	_tube(st, [Vector3(-0.05, 0.068, 0), Vector3(-0.047, 0.055, 0.03), Vector3(0, 0.042, 0.052), Vector3(0.047, 0.055, 0.03), Vector3(0.05, 0.068, 0)], 0.0022, 4)
	_done(st, "bucket", g)
	var in_it: Node3D = _metals.heap(id)
	in_it.position = Vector3(0.0, 0.05, 0.0)
	in_it.scale = Vector3(0.62, 0.62, 0.62)
	in_it.rotation.y = 0.7
	g.add_child(in_it)
	return g

func _bundles(places: Array) -> Node3D:
	var g := Node3D.new()
	var top := _st()
	var side := _st()
	for q: Array in places:
		var xf := _at(Vector3(q[0], q[1], q[2]), Vector3(0, q[3], 0))
		var x := 0.047
		var z := 0.022
		var h := 0.0145
		_quad(top, xf * Vector3(-x, h, -z), xf * Vector3(x, h, -z), xf * Vector3(x, h, z), xf * Vector3(-x, h, z))
		for f: Array in [[Vector3(-x, h, z), Vector3(x, h, z), 1.0], [Vector3(x, h, z), Vector3(x, h, -z), 0.35], [Vector3(x, h, -z), Vector3(-x, h, -z), 1.0], [Vector3(-x, h, -z), Vector3(-x, h, z), 0.35]]:
			var a: Vector3 = f[0]
			var b: Vector3 = f[1]
			_quad(side, xf * a, xf * b, xf * (b - Vector3.UP * h), xf * (a - Vector3.UP * h), Rect2(0, 0, f[2], 1))
		_quad(side, xf * Vector3(-0.008, h + 0.0006, -z), xf * Vector3(0.008, h + 0.0006, -z), xf * Vector3(0.008, h + 0.0006, z), xf * Vector3(-0.008, h + 0.0006, z), Rect2(0.42, 0, 0.12, 1))  # the paper band
	_done(top, MONEY + "banknote.png", g)
	_done(side, "notes", g)
	return g
