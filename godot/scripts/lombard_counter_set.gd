# The pawnshop counter (#686): a partition with a barred window, dirty glass, a hatch with a tin tray, a desk lamp and shelves of
# other people's things behind. Only looked at from one camera (nobody walks here): no collisions. The counter top is y 0, x is
# right, the window stands at z -0.22, the player is in front of it. Pictures: lombard_counter_art.gd (baked to materials/lombard/).
extends "res://scripts/bench_set.gd"

const Art := preload("res://scripts/lombard_counter_art.gd")
const Things := preload("res://scripts/bag_sack_items.gd")

const WIN := Rect2(-0.44, 0.0, 1.0, 0.4)  # the window in the partition, x and y in metres
const WIN_Z := -0.22
const HATCH := Vector2(0.13, 0.13)        # half width and height
const INSIDE := Vector3(0.09, 0.0, -0.42) # where a sold thing is put, under his lamp
const RULES_AT := Vector3(-0.575, 0.235, -0.212)

var tray: Node3D
var shutter: Node3D
var card: Node3D   # "НЕТ", hangs on the shutter

func _init() -> void:
	dir = Art.DIR

func build(cfg: Dictionary) -> void:
	_rng.seed = 686
	_room()
	_window()
	_hatch()
	_desk()
	_shelves()
	hang_lamp(cfg)
	_glow(cfg["spill"], Palette.FLASHLIGHT)  # what his desk throws back at the shelves
	_glow(cfg["hall"], Palette.MERCURY_LAMP)  # a tired tube on the player's side, or the bars and the signs would be black

# A weak light without shadows.
func _glow(c: Dictionary, colour: Color) -> void:
	var o := OmniLight3D.new()
	o.light_color = colour
	o.light_energy = float(c["energy"])
	o.omni_range = float(c["range"])
	o.light_specular = 0.0
	o.light_cull_mask = 1
	o.position = Vector3(c["pos"][0], c["pos"][1], c["pos"][2])
	add_child(o)

func _room() -> void:
	var st := _st()
	_quad(st, Vector3(-0.8, 0, -0.8), Vector3(0.8, 0, -0.8), Vector3(0.8, 0, 0.4), Vector3(-0.8, 0, 0.4))
	_done(st, "counter")
	# The partition: one picture, the window cut out of it
	st = _st()
	for r: Rect2 in [Rect2(-1, 0, 1 + WIN.position.x, 0.75), Rect2(WIN.end.x, 0, 1 - WIN.end.x, 0.75), Rect2(WIN.position.x, WIN.end.y, WIN.size.x, 0.75 - WIN.end.y)]:
		_quad(st, Vector3(r.position.x, r.end.y, WIN_Z), Vector3(r.end.x, r.end.y, WIN_Z), Vector3(r.end.x, r.position.y, WIN_Z), Vector3(r.position.x, r.position.y, WIN_Z),
			Rect2((r.position.x + 1.0) / 2.0, 1.0 - r.end.y / 0.75, r.size.x / 2.0, r.size.y / 0.75))
	_done(st, "wall")
	st = _st()  # the sheet with his rules curls off the boards at the bottom
	var w := 0.11
	_quad(st, Vector3(-w, 0.145, 0.0), Vector3(w, 0.14, 0.0), Vector3(w, -0.07, 0.004), Vector3(-w, -0.07, 0.003), Rect2(0, 0, 1, 0.74))
	_quad(st, Vector3(-w, -0.07, 0.003), Vector3(w, -0.07, 0.004), Vector3(w - 0.004, -0.14, 0.03), Vector3(-w + 0.002, -0.143, 0.016), Rect2(0, 0.74, 1, 0.26))
	var s := _done(st, "rules")
	s.position = RULES_AT
	s.rotation.z = 0.035

# A wooden strip: the grain runs along its longest side, every face shows its own stretch of the board.
func _plank(st: SurfaceTool, xf: Transform3D, s: Vector3) -> void:
	var axis := s.max_axis_index()
	var h := s * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
			[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.DOWN]]:
		var u: Vector3 = f[0] * h
		var v: Vector3 = f[1] * h
		if absf(v[axis]) > absf(u[axis]):  # turned, so the picture's length follows the board
			var keep := u
			u = v
			v = -keep
		var n: Vector3 = f[2] * h
		var size := Vector2(minf(1.0, u.length() * 2.0), minf(1.0, v.length() * 2.0 / 0.12))
		_quad(st, xf * (n - u + v), xf * (n + u + v), xf * (n + u - v), xf * (n - u - v), _bit(size))

# A box whose picture is taken from its place on the window, so the wear goes across all the bars.
func _by_place(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT], [Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.DOWN]]:
		var n: Vector3 = f[2] * h
		var p := []
		for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			p.append(c + n + f[0] * h * k.x + f[1] * h * k.y)
		var u0: float = (p[0].x + p[0].z - WIN_Z - WIN.position.x) / WIN.size.x
		var u1: float = (p[1].x + p[1].z - WIN_Z - WIN.position.x) / WIN.size.x
		var v0: float = 1.0 - (p[0].y + p[0].z - WIN_Z) / WIN.size.y
		var v1: float = 1.0 - (p[3].y + p[3].z - WIN_Z) / WIN.size.y
		_quad(st, p[0], p[1], p[2], p[3], Rect2(u0, v0, u1 - u0, v1 - v0))

func _window() -> void:
	# Planks round the opening, none of them quite straight
	var st := _st()
	var mid := WIN.get_center()
	for q: Array in [[Vector3(mid.x, WIN.end.y, WIN_Z + 0.008), Vector3(WIN.size.x + 0.09, 0.036, 0.034), 0.5], [Vector3(WIN.position.x, mid.y, WIN_Z + 0.006), Vector3(0.036, WIN.size.y, 0.03), 0.7],
			[Vector3(WIN.end.x, mid.y, WIN_Z + 0.006), Vector3(0.036, WIN.size.y, 0.03), -0.8]]:
		_plank(st, _at(q[0], Vector3(0, 0, q[2])), q[1])
	_done(st, "frame")
	# The grille: square bars, two flats across them; the bars stop above the hatch
	st = _st()
	for i in 13:
		var x := WIN.position.x + 0.05 + i * 0.075
		var low := HATCH.y + 0.02 if absf(x) < HATCH.x + 0.01 else 0.0
		if i == 10:  # somebody pulled at this one
			_by_place(st, Vector3(x + 0.004, 0.32, WIN_Z), Vector3(0.011, 0.16, 0.011))
			_by_place(st, Vector3(x + 0.011, 0.2, WIN_Z + 0.004), Vector3(0.011, 0.1, 0.011))
			_by_place(st, Vector3(x + 0.004, 0.075, WIN_Z), Vector3(0.011, 0.15, 0.011))
			continue
		_by_place(st, Vector3(x + _rng.randf_range(-0.003, 0.003), (low + 0.4) * 0.5, WIN_Z), Vector3(0.011, 0.4 - low, 0.011))
	for y: float in [HATCH.y + 0.022, 0.31]:
		_by_place(st, Vector3(mid.x, y, WIN_Z + 0.007), Vector3(WIN.size.x, 0.02, 0.005))
	for x: float in [-HATCH.x - 0.012, HATCH.x + 0.012]:  # the rails the shutter runs in
		_by_place(st, Vector3(x, 0.15, WIN_Z + 0.012), Vector3(0.02, 0.3, 0.022))
	_done(st, "grille")
	# The glass stands behind the bars and is cut away at the hatch
	st = _st()
	for r: Rect2 in [Rect2(WIN.position.x, 0, -HATCH.x - WIN.position.x, 0.4), Rect2(HATCH.x, 0, WIN.end.x - HATCH.x, 0.4), Rect2(-HATCH.x, HATCH.y, HATCH.x * 2.0, 0.4 - HATCH.y)]:
		_quad(st, Vector3(r.position.x, r.end.y, WIN_Z - 0.015), Vector3(r.end.x, r.end.y, WIN_Z - 0.015), Vector3(r.end.x, r.position.y, WIN_Z - 0.015), Vector3(r.position.x, r.position.y, WIN_Z - 0.015),
			Rect2((r.position.x - WIN.position.x) / WIN.size.x, 1.0 - r.end.y / 0.4, r.size.x / WIN.size.x, r.size.y / 0.4))
	var g := _done(st, "glass")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat("glass").transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _hatch() -> void:
	shutter = Node3D.new()
	shutter.name = "Shutter"
	shutter.position = Vector3(0, 0, WIN_Z + 0.016)
	add_child(shutter)
	var st := _st()
	_quad(st, Vector3(-0.137, 0.148, 0), Vector3(0.137, 0.148, 0), Vector3(0.137, 0.0, 0), Vector3(-0.137, 0.0, 0))
	_quad(st, Vector3(-0.137, 0.0, 0.0), Vector3(0.137, 0.0, 0.0), Vector3(0.137, 0.003, 0.012), Vector3(-0.137, 0.003, 0.012), Rect2(0, 0.92, 1, 0.08))
	_done(st, "shutter", shutter)
	st = _st()
	_tube(st, [Vector3(-0.045, 0.028, 0), Vector3(-0.043, 0.03, 0.02), Vector3(0.0, 0.026, 0.025), Vector3(0.043, 0.03, 0.02), Vector3(0.045, 0.028, 0)], 0.0045, 5, false, 0.2)
	_done(st, "tray", shutter)
	card = Node3D.new()
	card.name = "Card"
	card.position = Vector3(0.0, 0.146, 0.006)
	shutter.add_child(card)
	st = _st()
	_quad(st, Vector3(-0.094, -0.018, 0.002), Vector3(0.094, -0.022, 0.002), Vector3(0.092, -0.124, 0.016), Vector3(-0.095, -0.12, 0.012))
	_done(st, "net", card)
	st = _st()
	_tube(st, [Vector3(-0.065, -0.025, 0.003), Vector3(0.0, 0.004, 0.004), Vector3(0.065, -0.028, 0.003)], 0.0018, 3)
	_done(st, "scrap", card)
	card.visible = false
	# The tray: a shallow tin box without a lid, its front lip bent by thumbs
	tray = Node3D.new()
	tray.name = "Tray"
	add_child(tray)
	st = _st()
	var w := 0.105
	var d := 0.08
	var h := 0.02
	_quad(st, Vector3(-w, 0.003, -d), Vector3(w, 0.003, -d), Vector3(w, 0.003, d), Vector3(-w, 0.003, d))
	for q: Array in [[Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(0, h * 0.8, 0.007)], [Vector3(w, 0, -d), Vector3(-w, 0, -d), Vector3(0, h, 0)], [Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(0.003, h, 0)], [Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(-0.003, h, 0)]]:
		_quad(st, q[0] + q[2], q[1] + q[2], q[1], q[0], Rect2(0, 0.84, 1, 0.16))
	_done(st, "tray", tray)

# ---- behind the glass ----

func _desk() -> void:
	# The lamp: foot, bent neck, shade pointing at the hatch
	var st := _st()
	var foot := Vector3(0.44, 0, -0.5)
	_cy(st, _at(foot), 0.058, 0.05, 0.016, 12)
	var head := _at(Vector3(0.325, 0.285, -0.425), Vector3(-22, 0, -42))
	_cy(st, head * _at(Vector3(0, -0.052, 0)), 0.068, 0.026, 0.066, 12, true, false)
	_cy(st, head * _at(Vector3(0, 0.014, 0)), 0.026, 0.02, 0.03, 10)
	_tube(st, [foot + Vector3(0, 0.01, 0), foot + Vector3(0.012, 0.13, -0.004), foot + Vector3(0.004, 0.25, 0.01), foot + Vector3(-0.04, 0.325, 0.035), head * Vector3(0, 0.04, 0)], 0.0065, 6, false, 0.4)
	_done(st, "lamp")
	st = _st()
	_cy(st, head * _at(Vector3(0, -0.045, 0)), 0.05, 0.05, 0.002, 10)
	var b := _done(st, "bulb")
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat("bulb").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for q: MeshInstance3D in [b, get_child(b.get_index() - 1)]:
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the light sits inside the shade
	# His abacus, pushed aside
	var ab := _at(Vector3(-0.27, 0.0, -0.43), Vector3(0, 24, 0)) * _at(Vector3(0, 0.02, 0), Vector3(14, 0, 0))
	st = _st()
	for q: Array in [[Vector3(-0.1, 0, 0), Vector3(0.014, 0.018, 0.17)], [Vector3(0.1, 0, 0), Vector3(0.014, 0.018, 0.17)], [Vector3(0, 0, -0.085), Vector3(0.214, 0.018, 0.014)], [Vector3(0, 0, 0.085), Vector3(0.214, 0.018, 0.014)]]:
		_plank(st, ab * _at(q[0]), q[1])
	_done(st, "frame")
	st = _st()
	for i in 7:
		var z := -0.065 + i * 0.0215
		var push := _rng.randf_range(-0.004, 0.012)
		_tube(st, [ab * Vector3(-0.092 + push, 0.004, z), ab * Vector3(0.086 + push, 0.004, z)], 0.0082, 5, false, 0.182)
	_done(st, "beads")
	# Whoever sits there keeps out of the light: a back, a shoulder, a cap. No face.
	st = _st()
	var o := Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.6)), Vector3(0.6, -0.14, -0.74)) * _at(Vector3.ZERO, Vector3(0, 0, 5))
	for q: Array in [[0.0, 0.18, 0.2, 0.2], [0.2, 0.2, 0.17, 0.05], [0.25, 0.17, 0.06, 0.05]]:  # coat, then the slope of the shoulders
		_cy(st, o * _at(Vector3(0, q[0], 0)), q[1], q[2], q[3], 12, true, false)
	var hd := _at(Vector3(0.572, 0.14, -0.72), Vector3(10, 0, 7))
	for q: Array in [[0.0, 0.045, 0.062, 0.05], [0.05, 0.062, 0.066, 0.06], [0.1, 0.084, 0.088, 0.03], [0.13, 0.088, 0.066, 0.045], [0.175, 0.066, 0.0, 0.012]]:  # neck, head, a fur hat
		_cy(st, hd * _at(Vector3(0, q[0], 0)), q[1], q[2], q[3], 12, true, false)
	_done(st, "coat").layers = 2  # the desk's glow passes him by, only the torch finds him

func _shelves() -> void:
	var st := _st()
	_quad(st, Vector3(-1.1, 0.65, -0.98), Vector3(1.1, 0.65, -0.98), Vector3(1.1, -0.25, -0.98), Vector3(-1.1, -0.25, -0.98))
	_done(st, "back")
	st = _st()
	for y: float in [-0.03, 0.185]:
		var lean := 0.006 if y > 0.0 else -0.004
		_quad(st, Vector3(-1, y + lean, -0.97), Vector3(1, y - lean, -0.97), Vector3(1, y - lean, -0.8), Vector3(-1, y + lean, -0.8))
		_quad(st, Vector3(-1, y + lean, -0.8), Vector3(1, y - lean, -0.8), Vector3(1, y - lean - 0.02, -0.8), Vector3(-1, y + lean - 0.02, -0.8), Rect2(0, 0.85, 1, 0.15))
	_done(st, "shelf")
	_samovar(_at(Vector3(-0.36, 0.0, -0.6), Vector3(0, 25, 0)).scaled_local(Vector3.ONE * 1.1))
	_clock(_at(Vector3(0.22, 0.185, -0.86), Vector3(0, -12, 3)))
	_recorder(_at(Vector3(-0.34, 0.188, -0.88), Vector3(0, 9, 0)))
	_boots(_at(Vector3(-0.67, 0.19, -0.86), Vector3(0, 35, 0)))
	# The rest of the shelf is things the player knows from raids, on their way back into the world
	for q: Array in [["old_tv", Vector3(0.62, 0.32, -0.93), Vector3(90, 0, -8)], ["old_radio", Vector3(-0.03, 0.275, -0.92), Vector3(90, 0, 4)], ["parcel", Vector3(-0.12, -0.03, -0.88), Vector3(0, 20, 0)], ["parcel", Vector3(0.26, -0.03, -0.87), Vector3(0, -30, 0)],
			["wristwatch", Vector3(-0.17, 0.187, -0.84), Vector3(0, 70, 0)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Things.mesh_of(q[0])
		mi.material_override = Things.material()
		mi.transform = _at(q[1], q[2])
		add_child(mi)
	# Pawn tickets on strings
	st = _st()
	for q: Array in [[Vector3(-0.3, 0.17, -0.505), 8.0], [Vector3(0.25, 0.23, -0.8), -12.0], [Vector3(-0.27, 0.25, -0.785), 5.0], [Vector3(-0.55, 0.3, -0.785), -6.0]]:
		var xf := _at(q[0], Vector3(0, 0, q[1]))
		_quad(st, xf * Vector3(-0.02, 0, 0), xf * Vector3(0.02, 0, 0), xf * Vector3(0.02, -0.062, 0.004), xf * Vector3(-0.02, -0.062, 0.004))
	_done(st, "ticket")

func _samovar(xf: Transform3D) -> void:
	var st := _st()
	var prof := [[0.045, 0.0], [0.05, 0.012], [0.026, 0.026], [0.03, 0.04], [0.062, 0.075], [0.07, 0.115], [0.066, 0.15], [0.05, 0.165], [0.03, 0.172], [0.026, 0.195]]
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for k in 12:
			var p := func(q: Array, n: int) -> Vector3: return xf * Vector3(cos(n * TAU / 12) * q[0], q[1], -sin(n * TAU / 12) * q[0])
			_quad(st, p.call(b, k), p.call(b, k + 1), p.call(a, k + 1), p.call(a, k), Rect2(k / 12.0, 1.0 - b[1] / 0.2, 1.0 / 12, (b[1] - a[1]) / 0.2))
	_tube(st, [xf * Vector3(0, 0.06, 0.06), xf * Vector3(0, 0.058, 0.095), xf * Vector3(0, 0.045, 0.1)], 0.008, 6)
	_bx(st, xf * _at(Vector3(0, 0.076, 0.085)), Vector3(0.03, 0.006, 0.006))
	for x: float in [-1.0, 1.0]:
		_tube(st, [xf * Vector3(x * 0.066, 0.14, 0), xf * Vector3(x * 0.095, 0.142, 0), xf * Vector3(x * 0.094, 0.11, 0), xf * Vector3(x * 0.069, 0.1, 0)], 0.006, 5)
	_done(st, "samovar")

func _clock(xf: Transform3D) -> void:
	var st := _st()
	var up := xf * _at(Vector3(0, 0.075, -0.025), Vector3(90, 0, 0))
	_cy(st, up, 0.062, 0.062, 0.05, 14, true, false)
	for x: float in [-1.0, 1.0]:
		_cy(st, xf * _at(Vector3(x * 0.032, 0.135, 0), Vector3(0, 0, -x * 24.0)), 0.027, 0.01, 0.018, 9)
		_tube(st, [xf * Vector3(x * 0.03, 0.03, 0.0), xf * Vector3(x * 0.045, 0.0, 0.006)], 0.005, 4)
	_tube(st, [xf * Vector3(-0.014, 0.148, 0), xf * Vector3(-0.012, 0.172, 0), xf * Vector3(0.012, 0.172, 0), xf * Vector3(0.014, 0.148, 0)], 0.003, 4)
	_done(st, "clock_body")
	st = _st()
	for i in 14:
		var a := Vector2.from_angle(i * TAU / 14) * 0.058
		var b := Vector2.from_angle((i + 1) * TAU / 14) * 0.058
		st.set_normal(xf.basis.z)
		for q: Vector2 in [Vector2.ZERO, b, a]:
			st.set_uv(Vector2(0.5 + q.x / 0.116 * 0.96, 0.5 - q.y / 0.116 * 0.96))
			st.add_vertex(xf * Vector3(q.x, 0.075 + q.y, 0.0265))
	_done(st, "clock_face")

func _recorder(xf: Transform3D) -> void:
	var st := _st()
	_quad(st, xf * Vector3(-0.15, 0.16, 0.05), xf * Vector3(0.15, 0.16, 0.05), xf * Vector3(0.15, 0, 0.05), xf * Vector3(-0.15, 0, 0.05))
	_done(st, "deck")
	st = _st()
	_bx(st, xf * _at(Vector3(0, 0.08, 0)), Vector3(0.3, 0.16, 0.098), 0.32)
	_tube(st, [xf * Vector3(-0.13, 0.15, 0), xf * Vector3(-0.125, 0.19, 0.01), xf * Vector3(0.125, 0.193, 0.01), xf * Vector3(0.13, 0.15, 0)], 0.006, 5)
	_done(st, "deck_side")

func _boots(xf: Transform3D) -> void:
	var st := _st()
	for i in 2:  # one stands, the other has sunk over to the side
		var b := xf * _at(Vector3(i * 0.12, 0, i * 0.012), Vector3(0, i * -14.0, i * -7.0))
		_cy(st, b * _at(Vector3(0, 0.06, -0.03), Vector3(-3, 0, 0)), 0.038, 0.046, 0.125, 9, true, false)
		_cy(st, b * _at(Vector3(0, 0.035, -0.045), Vector3(78, 0, 0)), 0.042, 0.032, 0.125, 9, true)
		_bx(st, b * _at(Vector3(0, 0.008, 0.012)), Vector3(0.07, 0.016, 0.16), 0.3)
		_bx(st, b * _at(Vector3(0, 0.022, -0.05)), Vector3(0.066, 0.045, 0.05), 0.3)
	_done(st, "boot")

# ---- what lies on the player's side ----

# A valuable is the same model as in the sack (#678). Returns one piece.
func piece(id: String) -> Node3D:
	if id == "silver_spoons":
		return _spoons()
	var mi := MeshInstance3D.new()
	mi.mesh = Things.mesh_of(id)
	mi.material_override = Things.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return mi

# In the sack the spoons are bundled bowl on bowl; on the counter they are spread like a fan, or nobody could tell what they are.
# Same picture as the sack's (its "spoon" part).
func _spoons() -> Node3D:
	var g := Node3D.new()
	var rc: Rect2 = Things.Art.rect("spoon")
	# From the tip of the bowl to the end of the handle: distance, half width, how deep the middle lies
	var w := [[0.0, 0.004, 0.0], [0.01, 0.0145, 0.004], [0.026, 0.0175, 0.007], [0.042, 0.012, 0.004], [0.054, 0.0045, -0.001], [0.1, 0.0035, -0.001], [0.133, 0.0065, -0.001], [0.145, 0.004, 0.0]]
	var st := _st()
	for i in 4:
		var xf := _at(Vector3((i - 1.5) * 0.011, 0.009 + (i % 2) * 0.003, 0.068), Vector3(0, (1.5 - i) * 15.0 + _rng.randf_range(-3, 3), 0))
		for k in w.size() - 1:
			for side: float in [-1.0, 1.0]:
				var p := []
				var uv := []
				for e: Array in [[k, 0.0], [k, side], [k + 1, side], [k + 1, 0.0]]:
					var q: Array = w[e[0]]
					p.append(xf * Vector3(float(q[1]) * e[1], -float(q[2]) * (1.0 - absf(e[1])), float(q[0]) - 0.145))
					uv.append(rc.position + rc.size * Vector2(float(q[0]) / 0.145, 0.5 + float(e[1]) * 0.45 * float(q[1]) / 0.0175))
				var n: Vector3 = (p[3] - p[1]).cross(p[2] - p[0]).normalized()
				st.set_normal(n if n.y > 0.0 else -n)
				for c: int in ([0, 1, 2, 0, 2, 3] if n.y > 0.0 else [0, 2, 1, 0, 3, 2]):  # the front side up, or it is lit from below
					st.set_uv(uv[c])
					st.add_vertex(p[c])
	_done(st, "scrap", g).material_override = Things.material()
	st = _st()
	_tube(st, [Vector3(-0.024, 0.002, 0.03), Vector3(-0.012, 0.016, 0.027), Vector3(0.012, 0.016, 0.031), Vector3(0.025, 0.002, 0.028)], 0.0022, 4)
	_done(st, "scrap", g)
	return g

# The checked handkerchief a valuable was carried in, folded up at the back, so the thing on it leans towards the player.
# Its slope is `tilt` degrees from the front edge (z 0.075).
func rag(tilt: float) -> Node3D:
	var st := _st()
	var nx := 6
	var rows := [0.075, 0.03, -0.02, -0.07, -0.09]
	var slope := tan(deg_to_rad(tilt))
	var pts := []
	for j in rows.size():
		var row := []
		for i in nx + 1:
			var edge := absf(i / 3.0 - 1.0)
			var y: float = (0.075 - rows[j]) * slope * (1.0 if edge < 0.9 else 0.55) - 0.003 + _rng.randf_range(-0.003, 0.0005)
			if j == rows.size() - 1:
				y = 0.0
			row.append(Vector3((i / 3.0 - 1.0) * (0.088 + _rng.randf_range(-0.006, 0.006)), maxf(0.0015, y), rows[j] + _rng.randf_range(-0.006, 0.006)))
		pts.append(row)
	for j in rows.size() - 1:
		for i in nx:
			_quad(st, pts[j + 1][i], pts[j + 1][i + 1], pts[j][i + 1], pts[j][i], Rect2(i / float(nx), 1.0 - (j + 1) / 4.0, 1.0 / nx, 0.25))
	for side: int in [0, nx]:  # closes the fold at the sides
		for j in rows.size() - 1:
			var a: Vector3 = pts[j][side]
			var b: Vector3 = pts[j + 1][side]
			_quad(st, b, a, Vector3(a.x, 0, a.z), Vector3(b.x, 0, b.z), Rect2(0.0, 0.3, 0.2, 0.2))
	return _done(st, "rag")

# The scrap with his price: creased, its far edge stands up, so it faces the player. Its own material: every price is another picture.
func price_scrap() -> MeshInstance3D:
	var st := _st()
	var p := [Vector2(0.047, 0.001), Vector2(0.014, 0.008), Vector2(-0.02, 0.025), Vector2(-0.047, 0.042)]
	var l := 0.0
	var at := [0.0]
	for i in 3:
		l += p[i].distance_to(p[i + 1])
		at.append(l)
	for i in 3:
		var a: Vector2 = p[i]
		var b: Vector2 = p[i + 1]
		_quad(st, Vector3(-0.068, b.y, b.x), Vector3(0.068, b.y + 0.002 * i, b.x), Vector3(0.068, a.y, a.x), Vector3(-0.068, a.y, a.x), Rect2(0, 1.0 - at[i + 1] / l, 1, (at[i + 1] - at[i]) / l))
	var mi := _done(st, "scrap")
	mi.material_override = _new_mat(null)
	return mi
