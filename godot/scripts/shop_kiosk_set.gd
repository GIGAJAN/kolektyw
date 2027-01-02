# The kiosk (#760): a painted steel street stall, its window barred, three shelves behind dirty glass, a nail board with tools on each side (#1050), a sill with a chipped
# money tray. Looked at from one camera only: no collisions. x is right, the wall with the window is z 0, the player is at +z.
# PROVISIONAL look (logic stage): the art pass repaints it. Pictures: shop_kiosk_art.gd (baked to materials/shop/).
extends "res://scripts/bench_set.gd"

const Art := preload("res://scripts/shop_kiosk_art.gd")
const Things := preload("res://scripts/bag_sack_items.gd")

const WIN := Rect2(-0.42, -0.015, 0.84, 0.515)  # the window, x and y in metres
const DEPTH := 0.24
# The tools' two bays (#1050), left and right of the shelves behind the same front: a nail board close to the glass, so what
# hangs there is big. x from the post to the frame, y as the window.
const BAY := Vector2(0.446, 0.706)
const BOARD := 0.115  # how deep the nail board stands
# Two nails under each tool in the bays: the points its lower edge rests on (they follow "at" and "pose" in shop_kiosk.json), so no
# nail crosses a tool: hacksaw by its bow, pliers, wrench; gloves, crowbar. The tools hang flat against the board, so the nails
# are short. The board between the gloves and the crowbar is free for the voltage tester (#1288).
const NAILS: Array[Vector2] = [Vector2(-0.637, 0.4707), Vector2(-0.576, 0.4797), Vector2(-0.659, 0.2769), Vector2(-0.551, 0.261), Vector2(-0.625, 0.0941), Vector2(-0.555, 0.1214),
	Vector2(0.565, 0.3759), Vector2(0.64, 0.3591), Vector2(0.567, 0.0745), Vector2(0.652, 0.1)]
const NAIL := Vector3(0.0045, 0.009, 0.026)  # shank, head, how far it stands out of the board
const BACK := Rect2(-0.744, -0.065, 1.488, 0.615)  # what the picture "back" covers: both boards and the inside between them

func _init() -> void:
	dir = Art.DIR

func build(cfg: Dictionary) -> void:
	_rng.seed = 760
	_front()
	_inside()
	_bars()
	_sill()
	hang_lamp(cfg)
	for c: Array in [[cfg["spill"], Palette.FLASHLIGHT], [cfg["hall"], Palette.MERCURY_LAMP]]:
		var o := OmniLight3D.new()
		o.light_color = c[1]
		o.light_energy = float(c[0]["energy"])
		o.omni_range = float(c[0]["range"])
		o.light_specular = 0.0
		o.position = Vector3(c[0]["pos"][0], c[0]["pos"][1], c[0]["pos"][2])
		add_child(o)

# A rectangle facing the player, its picture cut from a sheet that covers `whole`.
func _pane(st: SurfaceTool, r: Rect2, z: float, whole: Rect2) -> void:
	_quad(st, Vector3(r.position.x, r.end.y, z), Vector3(r.end.x, r.end.y, z), Vector3(r.end.x, r.position.y, z), Vector3(r.position.x, r.position.y, z),
		Rect2((r.position.x - whole.position.x) / whole.size.x, (whole.end.y - r.end.y) / whole.size.y, r.size.x / whole.size.x, r.size.y / whole.size.y))

func _front() -> void:
	var whole := Rect2(-0.9, -0.5, 1.8, 1.3)
	var st := _st()
	_pane(st, Rect2(whole.position.x, WIN.end.y, whole.size.x, whole.end.y - WIN.end.y), 0.0, whole)
	_pane(st, Rect2(whole.position.x, whole.position.y, whole.size.x, WIN.position.y - whole.position.y), 0.0, whole)
	_pane(st, Rect2(whole.position.x, WIN.position.y, -BAY.y - whole.position.x, WIN.size.y), 0.0, whole)
	_pane(st, Rect2(BAY.y, WIN.position.y, whole.end.x - BAY.y, WIN.size.y), 0.0, whole)
	_done(st, "wall")
	st = _st()  # the hand-painted board above the window
	_quad(st, Vector3(-0.19, 0.597, 0.012), Vector3(0.19, 0.603, 0.012), Vector3(0.19, 0.53, 0.012), Vector3(-0.19, 0.524, 0.012))
	_done(st, "sign")

func _inside() -> void:
	var st := _st()
	_pane(st, Rect2(WIN.position.x - 0.05, WIN.position.y - 0.05, WIN.size.x + 0.1, WIN.size.y + 0.1), -DEPTH, BACK)
	for r: Rect2 in bays():
		_pane(st, r.grow(0.02), -BOARD, BACK)
		for x: float in [r.position.x, r.end.x]:   # the board's own sides
			_quad(st, Vector3(x, WIN.end.y, -BOARD), Vector3(x, WIN.end.y, 0.0), Vector3(x, WIN.position.y, 0.0), Vector3(x, WIN.position.y, -BOARD), Rect2(0.4, 0, 0.07, 1))
	for s: float in [-1.0, 1.0]:  # the sides of the niche
		var x := s * WIN.size.x * 0.5
		_quad(st, Vector3(x, WIN.end.y, -DEPTH if s < 0.0 else 0.0), Vector3(x, WIN.end.y, 0.0 if s < 0.0 else -DEPTH),
			Vector3(x, WIN.position.y, 0.0 if s < 0.0 else -DEPTH), Vector3(x, WIN.position.y, -DEPTH if s < 0.0 else 0.0), Rect2(0.19, 0, 0.1, 1))
	_done(st, "back")
	st = _st()  # three boards, a little crooked
	for q: Array in [[0.042, 0.2], [0.197, -0.3], [0.352, 0.15]]:
		_bx(st, _at(Vector3(0, q[0], -DEPTH * 0.5 - 0.01), Vector3(0, 0, q[1])), Vector3(WIN.size.x, 0.016, DEPTH - 0.04), 0.84)
	_done(st, "shelf")

func _bars() -> void:
	var st := _st()  # they stand between the three columns, never across a price
	for x: float in [-0.405, -0.135, 0.135, 0.405]:
		_bx(st, _at(Vector3(x + _rng.randf_range(-0.003, 0.003), WIN.get_center().y, 0.014), Vector3(0, 0, _rng.randf_range(-0.6, 0.6))), Vector3(0.011, WIN.size.y, 0.011), 0.52)
	_bx(st, _at(Vector3(0, 0.485, 0.02), Vector3(0, 0, 0.3)), Vector3(WIN.size.x, 0.018, 0.006), 0.52)
	for s: float in [-1.0, 1.0]:  # the frame of the window
		_bx(st, _at(Vector3(s * (WIN.size.x * 0.5 + 0.012), WIN.get_center().y, 0.008)), Vector3(0.028, WIN.size.y + 0.05, 0.02), 0.52)
		_bx(st, _at(Vector3(0, WIN.get_center().y + s * (WIN.size.y * 0.5 + 0.012), 0.008)), Vector3(WIN.size.x + 0.05, 0.028, 0.02), 0.52)
	for r: Rect2 in bays():
		var side := signf(r.get_center().x)
		_bx(st, _at(Vector3(side * (BAY.y + 0.012), WIN.get_center().y, 0.008), Vector3(0, 0, side * 0.3)), Vector3(0.028, WIN.size.y + 0.05, 0.02), 0.52)
		for s: float in [-1.0, 1.0]:
			_bx(st, _at(Vector3(r.get_center().x + side * 0.008, WIN.get_center().y + s * (WIN.size.y * 0.5 + 0.012), 0.007)), Vector3(r.size.x + 0.05, 0.028, 0.02), 0.52)
		_bx(st, _at(Vector3(r.get_center().x, 0.485, 0.019), Vector3(0, 0, -0.5 * side)), Vector3(r.size.x, 0.018, 0.006), 0.52)
	for at: Vector2 in NAILS:
		_bx(st, _at(Vector3(at.x, at.y - NAIL.x * 0.5, -BOARD + NAIL.z * 0.5)), Vector3(NAIL.x, NAIL.x, NAIL.z), 0.52)
		_bx(st, _at(Vector3(at.x, at.y - NAIL.y * 0.5, -BOARD + NAIL.z), Vector3(0, 0, 400.0 * at.x)), Vector3(NAIL.y, NAIL.y, 0.003), 0.52)  # the head, each turned its own way
	_done(st, "bars")
	st = _st()
	_pane(st, WIN, -0.004, WIN)
	for r: Rect2 in bays():
		_pane(st, r, -0.004, r)
	var g := _done(st, "glass")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat("glass").transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

static func bays() -> Array:
	var w := BAY.y - BAY.x
	return [Rect2(-BAY.y, WIN.position.y, w, WIN.size.y), Rect2(BAY.x, WIN.position.y, w, WIN.size.y)]

func _sill() -> void:
	var st := _st()
	var y := -0.056  # its top and its front edge, the whole picture once
	_quad(st, Vector3(-0.48, y, 0.0), Vector3(0.48, y, 0.0), Vector3(0.48, y, 0.15), Vector3(-0.48, y, 0.15))
	_quad(st, Vector3(-0.48, y, 0.15), Vector3(0.48, y, 0.15), Vector3(0.48, y - 0.026, 0.15), Vector3(-0.48, y - 0.026, 0.15), Rect2(0, 0.83, 1, 0.17))
	_done(st, "sill")
	# The money tray: a shallow enamel dish, its corners knocked
	st = _st()
	var o := Vector3(0.0, -0.055, 0.085)
	var w := 0.09
	var d := 0.05
	var h := 0.016
	_quad(st, o + Vector3(-w, 0.002, -d), o + Vector3(w, 0.002, -d), o + Vector3(w, 0.002, d), o + Vector3(-w, 0.002, d))
	for q: Array in [[Vector3(-w, 0, d), Vector3(w, 0, d), Vector3(0, h * 0.8, 0.008)], [Vector3(w, 0, -d), Vector3(-w, 0, -d), Vector3(0, h, -0.006)],
			[Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(0.008, h, 0)], [Vector3(-w, 0, -d), Vector3(-w, 0, d), Vector3(-0.008, h, 0)]]:
		_quad(st, o + q[0] + q[2], o + q[1] + q[2], o + q[1], o + q[0])
	_done(st, "tray")

# A price card: its picture is written by the view, so each has its own material.
func price_card() -> MeshInstance3D:
	var st := _st()
	_quad(st, Vector3(-0.065, 0.036, 0), Vector3(0.065, 0.038, 0), Vector3(0.064, -0.036, 0.004), Vector3(-0.066, -0.035, 0.004))
	var mi := _done(st, "card")
	var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission = Palette.TEXT_PAPER
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# One piece of a thing: the model of the bag and the hand, turned as `pose` says ([x, y, z degrees, scale, and for
# things on a nail how far round they hang]) and stood on y 0.
func piece(id: String, pose: Array) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Things.mesh_of(id)
	mi.material_override = Things.material()
	var hang := Basis(Vector3.BACK, deg_to_rad(float(pose[4]) if pose.size() > 4 else 0.0))
	mi.transform = Transform3D((hang * Basis.from_euler(Vector3(pose[0], pose[1], pose[2]) * PI / 180.0)).scaled(Vector3.ONE * float(pose[3])), Vector3.ZERO)
	var box := mi.transform * mi.mesh.get_aabb()
	mi.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z)
	return mi
