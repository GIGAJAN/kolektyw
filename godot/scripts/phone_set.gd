# The cellar phone as a thing (#950): a black bakelite desk phone with a rotary dial on a plank shelf, cracked, its cloth cord
# mended with tape, beside it a card with six pencilled numbers nailed to the wall, under the card the note with what the
# feldsher says. Only the set and what moves on it (handset, cord, dial, red pencil mark); using it is phone_view.gd, the
# paint phone_art.gd (one sheet for the set, one for the papers). Numbers: data/phone.json.
# Local space: the middle of the shelf board is 0, x right, y up, +z into the room; the wall is at z -0.15.
extends Node3D

const Art := preload("res://scripts/phone_art.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const GameData := preload("res://scripts/game_data.gd")

# The case, from the foot up: y, half width, front z, back z, radius of the corners. Between the 4th and the 5th = the slope.
const CASE := [[0.0, 0.117, 0.104, -0.092, 0.02], [0.007, 0.121, 0.108, -0.095, 0.022], [0.02, 0.119, 0.105, -0.093, 0.024], [0.034, 0.107, 0.092, -0.086, 0.026],
	[0.122, 0.081, 0.014, -0.076, 0.022], [0.127, 0.076, 0.008, -0.072, 0.02]]
const DIAL_R := 0.049
const PLATE_R := 0.053
const HALF := 0.083          # from the middle of the handset to its ear and mouth piece

var handset: Node3D
var note: MeshInstance3D
var mark: MeshInstance3D
var _wheel: Node3D
var _cord: MeshInstance3D
var _phone: Node3D
var _card_at: Node3D         # where the card hangs; its mesh is merged with the pins
var _cfg: Dictionary
var _k := -1.0               # how far the handset is up
var _note_mat: StandardMaterial3D

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _uv(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) / Art.SIZE, Vector2(r.size) / Art.SIZE)

func build(cfg: Dictionary) -> void:
	_cfg = cfg
	var paint := Kit.mat(Art.DIR + "phone.png")
	var paper := Kit.mat(Art.DIR + "papers.png", true)
	_shelf(paint)
	_phone = Kit.node(self, _v(cfg["phone"]["pos"]), Vector3(0, float(cfg["phone"]["yawDeg"]), 0))
	_case(paint)
	_dial(paint)
	handset = Kit.node(_phone, Vector3.ZERO)
	_handset(paint)
	_cord = MeshInstance3D.new()
	_cord.material_override = paint
	_phone.add_child(_cord)
	var card := _sheet(paper, Art.CARD, cfg["card"], Vector2(0.9, 0.95), 0.016)
	_card_at = Kit.node(self, card.position, card.rotation_degrees)
	note = _sheet(paper, Art.NOTE, cfg["note"], Vector2(0.95, 0.9), 0.012)
	_note_mat = paper.duplicate() as StandardMaterial3D
	note.material_override = _note_mat
	note.visible = false
	mark = Kit.quad(paper, Vector3.ZERO, Vector3(Art.MARK.size.x / Art.PPM, 0, 0), Vector3(0, -Art.MARK.size.y / Art.PPM, 0), self, _uv(Art.MARK))
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.visible = false
	for q: Array in [[_card_at, 0.022, -0.011], [_card_at, 0.207, -0.013], [note, 0.119, -0.0165]]:
		var m := Art.PIN.size.x / 1000.0 * 0.55
		Kit.quad(paper, Vector3(q[1] - m * 0.5, q[2] + m * 0.5, 0.003), Vector3(m, 0, 0), Vector3(0, -m, 0), q[0], _uv(Art.PIN))
	Kit.merge(self, [handset, note, mark, _wheel, _cord])
	lift(0.0)

# The finger wheel has holes in it, so it is cut out by alpha; the rest of the sheet is solid.
func _cut_paint() -> StandardMaterial3D:
	var m := Kit.mat(Art.DIR + "phone.png").duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	return m

# Rings of points joined into a skin. Every ring has the same number of points; the picture goes along the rings and down
# from the first ring to the last. `closed` = the rings go all the way round.
static func _skin(s: SurfaceTool, rings: Array, r: Rect2, closed: bool) -> void:
	var n: int = rings[0].size()
	var last := n if closed else n - 1
	var down := [0.0]
	for i in rings.size() - 1:
		down.append(down[-1] + rings[i][n / 2].distance_to(rings[i + 1][n / 2]))
	var across := [0.0]
	for k in last:
		across.append(across[-1] + rings[1][k].distance_to(rings[1][(k + 1) % n]))
	var normal := func(i: int, k: int) -> Vector3:
		var a: Vector3 = rings[i][posmod(k - 1, n) if closed else maxi(k - 1, 0)]
		var b: Vector3 = rings[i][posmod(k + 1, n) if closed else mini(k + 1, n - 1)]
		var c: Vector3 = rings[maxi(i - 1, 0)][k % n]
		var d: Vector3 = rings[mini(i + 1, rings.size() - 1)][k % n]
		return (b - a).cross(d - c).normalized()
	for i in rings.size() - 1:
		for k in last:
			var p := []
			for q: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				p.append([rings[q[0]][q[1] % n], r.position + r.size * Vector2(across[q[1]] / across[-1], down[q[0]] / down[-1]), normal.call(q[0], q[1])])
			Kit.four(s, p)

static func _fan(s: SurfaceTool, ring: Array, n: Vector3, r: Rect2, flat_x: Vector3, flat_y: Vector3) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in ring:
		mid += p / ring.size()
	var half := Vector2.ZERO
	for p: Vector3 in ring:
		half = half.max(Vector2(absf((p - mid).dot(flat_x)), absf((p - mid).dot(flat_y))))
	var corner := func(p: Vector3) -> Array:
		return [p, r.position + r.size * (Vector2(0.5, 0.5) + Vector2((p - mid).dot(flat_x) / half.x, -(p - mid).dot(flat_y) / half.y) * 0.49), n]
	for i in ring.size():
		Kit.tri(s, corner.call(mid), corner.call(ring[i]), corner.call(ring[(i + 1) % ring.size()]))

func _case(paint: Material) -> void:
	var rings := []
	for q: Array in CASE:
		# from the back of the left side, round the front, to the back of the right side; nobody sees the back
		var ring := [Vector3(-q[1], q[0], q[3])]
		var r: float = q[4]
		for c: Array in [[-1.0, 180.0], [1.0, 90.0]]:
			for i in 5:
				var a := deg_to_rad(float(c[1]) - i * 22.5)
				ring.append(Vector3(c[0] * (q[1] - r) + cos(a) * r, q[0], q[2] - r + sin(a) * r))
		ring.append(Vector3(q[1], q[0], q[3]))
		rings.append(ring)
	rings.reverse()  # the picture starts at the shoulder
	var s := Kit.st()
	_skin(s, rings, _uv(Art.BODY), false)
	_fan(s, rings[0], Vector3.UP, _uv(Art.TOP), Vector3.RIGHT, Vector3.FORWARD)
	Kit.done(s, paint, _phone)
	for x: float in [-1.0, 1.0]:  # the prongs of the cradle, one bent outwards
		for z: float in [-0.052, -0.006]:
			Kit.box(paint, Vector3(x * 0.056, 0.137, z), Vector3(0.017, 0.026, 0.012), _phone, _uv(Rect2i(Art.TOP.position + Vector2i(30, 24), Vector2i(34, 26))), Vector3(0, 0, -x * (6.0 if x < 0 else 14.0)))
	Kit.box(paint, Vector3(0, 0.129, -0.03), Vector3(0.05, 0.012, 0.03), _phone, _uv(Rect2i(Art.TOP.position + Vector2i(80, 20), Vector2i(50, 30))))

func _dial(paint: Material) -> void:
	var low := Vector3(0, CASE[3][0], CASE[3][2])
	var up := (Vector3(0, CASE[4][0], CASE[4][2]) - low)
	var n := Vector3.RIGHT.cross(up.normalized())
	var top := Kit.node(_phone, low + up * 0.5)
	top.basis = Basis(Vector3.RIGHT, up.normalized(), n)
	var steel := _uv(Rect2i(Art.STEEL.position + Vector2i(2, 2), Vector2i(46, 10)))
	Kit.turned(paint, [[-0.004, PLATE_R], [0.004, PLATE_R - 0.0015]], 20, top, steel)
	Kit.cut(paint, Kit.round_outline(PLATE_R - 0.0015, 20), 0.004, Rect2(-PLATE_R, -PLATE_R, PLATE_R * 2, PLATE_R * 2), top).name = "Plate"
	_fit_uv(top.get_node("Plate"), Art.PLATE)
	_wheel = Kit.node(top, Vector3(0, 0, 0.0085))
	var face := Kit.cut(_cut_paint(), Kit.round_outline(DIAL_R, 20), 0.0, Rect2(-DIAL_R, -DIAL_R, DIAL_R * 2, DIAL_R * 2), _wheel)
	_fit_uv(face, Art.WHEEL)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the finger stop: a bent bit of steel from the rim over the wheel
	var a := deg_to_rad(-25.0)
	var dir := Vector3(cos(a), sin(a), 0)
	Kit.bar(paint, dir * 0.054 + Vector3(0, 0, 0.002), dir * 0.05 + Vector3(0, 0, 0.013), 0.005, top, steel)
	Kit.bar(paint, dir * 0.0505 + Vector3(0, 0, 0.0125), dir * 0.029 + Vector3(0.002, -0.002, 0.0125), 0.005, top, steel)

# Kit.cut takes the whole picture; this puts it on its piece of the sheet.
static func _fit_uv(mi: MeshInstance3D, r: Rect2i) -> void:
	var arrays := mi.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var to := _uv(r)
	for i in uv.size():
		uv[i] = to.position + to.size * uv[i]
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = m

# Lies along x, the mouth piece on the left (where the cord goes in), both pieces looking down.
func _handset(paint: Material) -> void:
	var s := Kit.st()
	var rings := []
	for q: Array in [[-0.076, 0.004, 0.0155], [-0.058, 0.0125, 0.0135], [-0.028, 0.0185, 0.0125], [0.0, 0.02, 0.013], [0.028, 0.0185, 0.0125], [0.058, 0.0125, 0.0135], [0.076, 0.004, 0.0155]]:
		var ring := []
		for k in 8:
			var a := k * TAU / 8 + 0.2
			ring.append(Vector3(q[0], q[1] + cos(a) * q[2] * 0.82, sin(a) * q[2]))
		rings.append(ring)
	# along the handle the picture runs from left to right
	var turned := []
	for k in 9:
		turned.append(rings.map(func(r: Array) -> Vector3: return r[k % 8]))
	_skin(s, turned, _uv(Art.GRIP), false)
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, side * 0.32)
		var o := Vector3(side * HALF, 0.0, 0.0)
		var bell := []
		for q: Array in [[0.017, 0.007], [0.013, 0.02], [0.001, 0.0265], [-0.006, 0.0305], [-0.018, 0.0305], [-0.022, 0.027]]:
			var ring := []
			for k in 12:
				ring.append(o + tilt * Vector3(cos(k * TAU / 12) * q[1], q[0], sin(k * TAU / 12) * q[1]))
			bell.append(ring)
		var from := Rect2i(Art.GRIP.position + Vector2i(4 if side < 0 else 178, 0), Vector2i(56, 72))
		_skin(s, bell, _uv(from), true)
		_fan(s, bell[-1], tilt * Vector3.DOWN, _uv(Art.CAP), tilt * Vector3.RIGHT, tilt * Vector3.BACK)
	Kit.done(s, paint, handset)

func _shelf(paint: Material) -> void:
	var tilt := Kit.node(self, Vector3(0, 0, -0.004), Vector3(0.6, 0, -0.9))
	var s := Kit.st()
	# the plank: sawn by eye, one front corner split off
	var w := 0.302
	var top := [Vector3(-w, 0.013, -0.147), Vector3(w, 0.013, -0.147), Vector3(w + 0.004, 0.013, 0.105), Vector3(w - 0.03, 0.012, 0.139), Vector3(-w + 0.004, 0.013, 0.147)]
	var uv := func(p: Vector3) -> Vector2: return _uv(Art.SHELF).position + _uv(Art.SHELF).size * Vector2(clampf(p.x / 0.62 + 0.5, 0.01, 0.99), clampf(p.z / 0.3 + 0.5, 0.01, 0.99))
	for i in range(1, 4):
		Kit.tri(s, [top[0], uv.call(top[0]), Vector3.UP], [top[i], uv.call(top[i]), Vector3.UP], [top[i + 1], uv.call(top[i + 1]), Vector3.UP])
		Kit.tri(s, [top[0] - Vector3(0, 0.026, 0), uv.call(top[0]), Vector3.DOWN], [top[i] - Vector3(0, 0.026, 0), uv.call(top[i]), Vector3.DOWN], [top[i + 1] - Vector3(0, 0.026, 0), uv.call(top[i + 1]), Vector3.DOWN])
	for q: Array in [[4, 3, 0.0, 0.92], [3, 2, 0.92, 0.08], [2, 1, 0.3, 0.4], [0, 4, 0.1, 0.4]]:
		var e := _uv(Art.EDGE)
		Kit.face(s, top[q[0]], top[q[1]] - top[q[0]], Vector3(0, -0.026, 0), Rect2(e.position + Vector2(e.size.x * q[2], 0), Vector2(e.size.x * q[3], e.size.y)))
	Kit.done(s, paint, tilt)
	var wood := _uv(Rect2i(Art.PEG.position, Vector2i(98, 40)))
	Kit.box(paint, Vector3(-0.225, -0.085, -0.045), Vector3(0.028, 0.145, 0.2), self, wood, Vector3(0, 0, 2.5))
	Kit.box(paint, Vector3(0.21, -0.085, -0.045), Vector3(0.028, 0.145, 0.2), self, wood, Vector3(0, 0, -4))
	# the line: from the set to the wall and up it, held by bent staples
	var wire := _uv(Art.LINE)
	var last := Vector3(-0.09, 0.03, -0.09)
	for q: Vector3 in [Vector3(0.0, 0.018, -0.125), Vector3(0.028, 0.03, -0.147), Vector3(0.035, 0.16, -0.149), Vector3(0.028, 0.42, -0.15), Vector3(0.045, 0.7, -0.15), Vector3(0.036, 1.05, -0.15)]:
		Kit.bar(paint, last, q, 0.0065, self, wire)
		last = q
	for q: Array in [[Vector3(0.0335, 0.21, -0.147), 12.0], [Vector3(0.036, 0.55, -0.147), -9.0], [Vector3(0.041, 0.86, -0.147), 6.0]]:
		Kit.box(paint, q[0], Vector3(0.02, 0.006, 0.008), self, _uv(Art.STEEL), Vector3(0, 0, q[1]))
	# the pencil the card was written with
	var red := _uv(Rect2i(Art.PEG.position + Vector2i(102, 4), Vector2i(98, 30)))
	Kit.bar(paint, Vector3(0.09, 0.0165, 0.108), Vector3(0.152, 0.0155, 0.094), 0.0075, self, Rect2(red.position + Vector2(0, red.size.y), Vector2(red.size.y, -red.size.y)))
	Kit.bar(paint, Vector3(0.152, 0.0155, 0.094), Vector3(0.163, 0.0145, 0.0915), 0.0045, self, _uv(Rect2i(Art.PEG.position + Vector2i(183, 4), Vector2i(8, 30))))

# A paper on the wall, a little wavy, its lower corners standing off (`bow` metres).
func _sheet(paper: Material, r: Rect2i, at: Dictionary, curl: Vector2, bow: float) -> MeshInstance3D:
	var size := Vector2(r.size) / Art.PPM
	var s := Kit.st()
	var uv := _uv(r)
	var point := func(x: int, y: int) -> Vector3:
		var k := Vector2(x / 4.0, y / 4.0)
		var out := pow(k.y, 3.0) * (pow(k.x, 4.0) * curl.x + pow(1.0 - k.x, 4.0) * curl.y * 0.4) * bow + sin(k.x * 7.0 + k.y * 3.0) * 0.0012
		return Vector3(k.x * size.x, -k.y * size.y, out)
	for y in 4:
		for x in 4:
			var p := []
			for q: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]:
				var n: Vector3 = (point.call(q.x, q.y + 1) - point.call(q.x, q.y)).cross(point.call(q.x + 1, q.y) - point.call(q.x, q.y)).normalized()
				p.append([point.call(q.x, q.y), uv.position + uv.size * Vector2(q) / 4.0, n])
			Kit.four(s, p)
	var mi := Kit.done(s, paper, self)
	mi.rotation.z = deg_to_rad(float(at["tiltDeg"]))
	mi.position = _v(at["pos"]) + mi.basis * Vector3(-size.x * 0.5, size.y * 0.5, 0)
	return mi

# ---- what moves ----

# 0 = the handset lies on the cradle, 1 = it is held up in front of you; the cord follows.
func lift(k: float) -> void:
	if is_equal_approx(k, _k):
		return
	_k = k
	var c: Dictionary = _cfg["handset"]
	var e := smoothstep(0.0, 1.0, k)
	handset.position = _v(c["rest"]).lerp(_v(c["lifted"]), e) + Vector3(0, 0.03 * sin(PI * e), 0)
	handset.rotation_degrees = _v(c["restTurn"]).lerp(_v(c["liftedTurn"]), e)
	_draw_cord(e)

func _draw_cord(e: float) -> void:
	var end := handset.transform * Vector3(-HALF - 0.012, 0.006, 0.0)
	var tail := handset.transform * Vector3(-HALF - 0.034, 0.002, 0.006)
	var rest := [Vector3(-0.108, 0.014, -0.05), Vector3(-0.145, 0.006, -0.035), Vector3(-0.158, 0.005, 0.03), Vector3(-0.15, 0.006, 0.085), Vector3(-0.142, -0.05, 0.152), Vector3(-0.13, -0.098, 0.157),
		Vector3(-0.112, -0.055, 0.156), Vector3(-0.118, 0.008, 0.128), Vector3(-0.137, 0.007, 0.055), Vector3(-0.142, 0.05, -0.02)]
	var up := [Vector3(-0.108, 0.014, -0.05), Vector3(-0.145, 0.006, -0.03), Vector3(-0.157, 0.006, 0.03), Vector3(-0.152, 0.008, 0.075), Vector3(-0.158, 0.02, 0.11), Vector3(-0.163, 0.05, 0.13),
		Vector3(-0.165, 0.09, 0.14), Vector3(-0.166, 0.13, 0.142), Vector3(-0.166, 0.165, 0.14), tail + Vector3(-0.012, -0.03, 0.0)]
	var pts := []
	for i in rest.size():
		pts.append((rest[i] as Vector3).lerp(up[i], e))
	pts += [tail, end]
	var way := []
	for i in pts.size() - 1:
		for q in 3:
			way.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], q / 3.0))
	way.append(end)
	var s := Kit.st()
	_tube(s, way, 0, way.size() - 1, 0.0043, Art.CORD, 3)
	_tube(s, way, 7, 10, 0.0068, Art.TAPE, 3)     # where it was cut and mended
	_tube(s, way, 25, 27, 0.0062, Art.TAPE, 3)
	for q: Array in [[10, 0.4], [10, 2.4], [11, 4.4], [27, 1.2], [6, 3.3]]:  # threads that came loose
		var a: Vector3 = way[q[0]]
		var out := Vector3(cos(q[1]), sin(q[1]) * 0.7 + 0.4, 0.3) * 0.014
		var side := Vector3(0.0009, 0, 0)
		var pale := _uv(Rect2i(Art.LINE.position + Vector2i(4, 2), Vector2i(6, 4)))
		Kit.tri(s, [a - side, pale.position, Vector3.BACK], [a + side, pale.end, Vector3.BACK], [a + out, pale.position, Vector3.BACK])
	_cord.mesh = s.commit()

func _tube(s: SurfaceTool, way: Array, from: int, to: int, r: float, sheet: Rect2i, every: int) -> void:
	var rings := []
	for i in range(from, to + 1):
		var d: Vector3 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK).normalized()
		var up := side.cross(d)
		var ring := []
		for k in 5:
			ring.append(way[i] + (side * cos(k * TAU / 5) + up * sin(k * TAU / 5)) * r)
		rings.append(ring)
	var uv := _uv(sheet)
	for i in rings.size() - 1:
		for k in 5:
			var p := []
			for q: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				var c: Vector3 = way[from + q.x]
				var at: Vector3 = rings[q.x][q.y % 5]
				p.append([at, uv.position + uv.size * Vector2((i % every + q.x - i) / float(every), q.y / 5.0), (at - c).normalized()])
			Kit.four(s, p)

# The wheel turned clockwise by the finger, 0 .. 1 of the way for the number of this row.
func wind(row: int, k: float) -> void:
	_wheel.rotation_degrees.z = -(Art.hole_deg(row) + 25.0) * k

# What she said, and what you can answer ("" = nothing).
func write(line: String, yes: String) -> void:
	note.visible = line != ""
	if line == "":
		return
	var img := (load(Art.DIR + "papers.png") as Texture2D).get_image()
	img.clear_mipmaps()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var page := Art.note(img, line, yes)
	page.clear_mipmaps()
	img.blit_rect(page, Rect2i(Vector2i.ZERO, Art.NOTE.size), Art.NOTE.position)  # same places as on the baked sheet
	img.generate_mipmaps()
	_note_mat.albedo_texture = ImageTexture.create_from_image(img)

# ---- where the choices are ----

# How many numbers the card holds; the row after the last is the answer on the note.
static func rows() -> int:
	return GameData.load_data("phone")["PHONE"]["calls"].size()

# The place of a number on the card, or of the answer on the note: its top left corner on that paper, and its size.
static func spot(row: int) -> Rect2:
	if row >= rows():
		return Rect2(0.012, Art.YES_AT.y - 0.004, 0.2, 0.045)
	return Rect2(0.012, Art.ROW_TOP + Art.ROW * row - 0.005, 0.206, 0.032)

func on_paper(row: int, p: Vector2, off := 0.0) -> Vector3:   # metres from the paper's top left -> this node's space
	var paper: Node3D = note if row >= rows() else _card_at
	return paper.transform * Vector3(p.x, -p.y, off)

func point(row: int) -> void:
	mark.visible = row >= 0
	if row < 0:
		return
	var paper: Node3D = note if row >= rows() else _card_at
	mark.basis = paper.basis
	var drop := Art.YES_AT.y + 0.0165 - 0.0195 if row >= rows() else Art.ROW_TOP + Art.ROW * row + Art.LETTER - 0.0178
	mark.position = on_paper(row, Vector2(0.0045, drop), 0.0035)
