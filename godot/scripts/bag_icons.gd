# Little flat pictures for the bag window: one per item (draw_icon) and the bulging backpack (draw_backpack).
# A 1:1 port of src/raid/inventoryIcons.js. Static functions that draw on any CanvasItem (call them from its _draw()).
# Shape and colours per item come from data/inventory.json (ICONS, PACK_COLOURS); the few fixed colours are palette ones.
# Tools (drawTool) are not ported: they are out of scope for now.
class_name BagIcons
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var draw_count := 0  # icons drawn so far (the headless test checks that the draw path ran)
static var shapes_drawn: Array = []  # shape names in draw order, when `record` is on (tests only)
static var record := false
static var _centre := Vector2.ZERO  # the current icon's centre, so rotating shapes can rebuild their transform

static func _pack() -> Dictionary:
	var p: Dictionary = GameData.load_data("inventory")["PACK_COLOURS"]
	return {"canvas": Color(String(p["canvas"])), "shade": Color(String(p["shade"])), "strap": Color(String(p["strap"])),
		"buckle": Color(String(p["buckle"])), "stitch": Color(String(p["stitch"]))}

static func shape_of(item_id: String) -> String:
	var icons: Dictionary = GameData.load_data("inventory")["ICONS"]
	var shape := String((icons.get(item_id, {}) as Dictionary).get("shape", "box"))
	return shape if SHAPES.has(shape) else "box"

# Draw one piece fitted into `box`. Unknown item or shape -> a plain grey square.
static func draw_icon(ci: CanvasItem, item_id: String, box: Rect2) -> void:
	var icons: Dictionary = GameData.load_data("inventory")["ICONS"]
	var icon: Dictionary = icons.get(item_id, {"shape": "box"})
	var shape := shape_of(item_id)
	draw_count += 1
	if record:
		shapes_drawn.append(shape)
	var w := box.size.x
	var h := box.size.y
	var s := minf(w, h)  # the shorter side sets the scale
	_centre = box.get_center()
	ci.draw_set_transform_matrix(Transform2D(0.0, _centre))
	match shape:
		"coil": _coil(ci, w, h, s, icon)
		"bundle": _bundle(ci, w, h, s, icon)
		"medal": _medal(ci, s)
		"watch": _watch(ci, s)
		"coins": _coins(ci, s)
		"spoons": _spoons(ci, s)
		"tv": _tv(ci, w, h)
		"radio": _radio(ci, w, h)
		"board": _board(ci, w, h, icon)
		"fridge": _fridge(ci, w, h)
		"relay": _relay(ci, s)
		_: _rect(ci, -s * 0.3, -s * 0.3, s * 0.6, s * 0.6, Palette.CONCRETE)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

const SHAPES := ["coil", "bundle", "medal", "watch", "coins", "spoons", "tv", "radio", "board", "fridge", "relay", "box"]

# ---- helpers ----

static func _rect(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), c)

static func _disc(ci: CanvasItem, x: float, y: float, r: float, c: Color) -> void:
	ci.draw_circle(Vector2(x, y), r, c)

# Points of an ellipse (rotated by `rot` round its own centre), closed when drawn as a polyline.
static func _ellipse(cx: float, cy: float, rx: float, ry: float, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(Vector2(cx, cy) + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts

# Fill of a polygon; skipped if it is degenerate (triangulation fails on a flat shape).
static func _fill(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	if Geometry2D.triangulate_polygon(pts).size() >= 3:
		ci.draw_colored_polygon(pts, c)

static func _cubic(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n := 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(1, n + 1):
		pts.append(p0.bezier_interpolate(p1, p2, p3, float(i) / n))
	return pts

static func _quad(p0: Vector2, p1: Vector2, p2: Vector2, n := 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(1, n + 1):
		var t := float(i) / n
		pts.append(p0.lerp(p1, t).lerp(p1.lerp(p2, t), t))
	return pts

# A dashed line along a polyline: `on` px drawn, `off` px skipped.
static func _dashed(ci: CanvasItem, pts: PackedVector2Array, on: float, off: float, c: Color, width: float) -> void:
	var drawing := true
	var left := on
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := pts[i] - a
		var len := seg.length()
		var d := 0.0
		while d < len:
			var step := minf(left, len - d)
			if drawing:
				ci.draw_line(a + seg * (d / len), a + seg * ((d + step) / len), c, width)
			d += step
			left -= step
			if left <= 0.0:
				drawing = not drawing
				left = on if drawing else off

# ---- item shapes (centre is (0,0), like the canvas version after translate) ----

# A coiled cable: a few loose loops and a copper end sticking out.
static func _coil(ci: CanvasItem, w: float, h: float, s: float, ic: Dictionary) -> void:
	var skin := Color(String(ic["skin"]))
	var core := Color(String(ic["core"]))
	var lw := maxf(2.0, s * 0.09)
	for i in 3:
		ci.draw_polyline(_ellipse((i - 1) * s * 0.05, (i - 1) * s * 0.04, w * 0.36, h * 0.3, 0.2 * i), skin, lw, true)
	ci.draw_line(Vector2(w * 0.3, h * 0.12), Vector2(w * 0.42, h * 0.3), core, lw)

# Straight lengths bundled together, cut ends showing the core.
static func _bundle(ci: CanvasItem, w: float, h: float, s: float, ic: Dictionary) -> void:
	var skin := Color(String(ic["skin"]))
	var core := Color(String(ic["core"]))
	var n := 4
	var t := maxf(3.0, s * 0.13)
	ci.draw_set_transform_matrix(Transform2D(-0.6, _centre))
	var length := Vector2(w, h).length() * 0.42
	for i in n:
		var off := (i - (n - 1) / 2.0) * t * 1.15
		_rect(ci, -length, off - t / 2, length * 2, t, skin)
		_disc(ci, length, off, t * 0.32, core)
	_rect(ci, -length * 0.25, -t * 2.6, t * 0.7, t * 5.2, _pack()["strap"])  # a strap round the bundle

static func _medal(ci: CanvasItem, s: float) -> void:
	_rect(ci, -s * 0.12, -s * 0.38, s * 0.24, s * 0.3, Palette.BRICK)  # ribbon
	_disc(ci, 0, s * 0.12, s * 0.26, Palette.BRASS)
	_disc(ci, 0, s * 0.12, s * 0.14, Palette.COPPER_DARK)

static func _watch(ci: CanvasItem, s: float) -> void:
	_rect(ci, -s * 0.1, -s * 0.42, s * 0.2, s * 0.84, _pack()["strap"])
	_disc(ci, 0, 0, s * 0.22, Palette.ALUMINIUM)
	_disc(ci, 0, 0, s * 0.17, Palette.TEXT_PAPER)
	ci.draw_line(Vector2(0, 0), Vector2(0, -s * 0.12), Palette.FOG_RAID, 1.5)
	ci.draw_line(Vector2(0, 0), Vector2(s * 0.08, 0), Palette.FOG_RAID, 1.5)

static func _coins(ci: CanvasItem, s: float) -> void:
	for i in 4:
		_rect(ci, -s * 0.22, s * 0.18 - i * s * 0.1, s * 0.44, s * 0.08, Palette.BRASS_DARK if i % 2 == 1 else Palette.BRASS)
	_disc(ci, s * 0.16, -s * 0.2, s * 0.13, Palette.BRASS)

static func _spoons(ci: CanvasItem, s: float) -> void:
	ci.draw_set_transform_matrix(Transform2D(-0.5, _centre))
	for dx in [-0.14, 0.0, 0.14]:
		_rect(ci, dx * s - s * 0.025, -s * 0.15, s * 0.05, s * 0.5, Palette.ALUMINIUM)
		_fill(ci, _ellipse(dx * s, -s * 0.24, s * 0.06, s * 0.11), Palette.ALUMINIUM_LIGHT)

static func _tv(ci: CanvasItem, w: float, h: float) -> void:
	_rect(ci, -w * 0.42, -h * 0.36, w * 0.84, h * 0.66, Palette.WOOD)
	_rect(ci, -w * 0.34, -h * 0.28, w * 0.52, h * 0.48, Palette.FOG_DEPOT)
	for y in [-0.15, 0.05]:
		_disc(ci, w * 0.3, h * y, w * 0.04, Palette.TEXT_PAPER)
	_rect(ci, -w * 0.3, h * 0.3, w * 0.06, h * 0.1, _pack()["shade"])
	_rect(ci, w * 0.24, h * 0.3, w * 0.06, h * 0.1, _pack()["shade"])

static func _radio(ci: CanvasItem, w: float, h: float) -> void:
	_rect(ci, -w * 0.42, -h * 0.32, w * 0.84, h * 0.64, Palette.WOOD)
	_rect(ci, -w * 0.36, -h * 0.2, w * 0.36, h * 0.4, Palette.FOG_RAID)
	_rect(ci, w * 0.06, -h * 0.2, w * 0.3, h * 0.2, Palette.TEXT_PAPER)
	_disc(ci, w * 0.21, h * 0.16, h * 0.08, Palette.BRICK)

static func _board(ci: CanvasItem, w: float, h: float, ic: Dictionary) -> void:
	_rect(ci, -w * 0.4, -h * 0.3, w * 0.8, h * 0.6, Color(String(ic["board"])))
	for i in 3:
		_rect(ci, -w * 0.3 + i * w * 0.22, -h * 0.15, w * 0.14, h * 0.18, Palette.FOG_DEPOT)
	_rect(ci, -w * 0.36, h * 0.18, w * 0.72, h * 0.06, Palette.BRASS)  # gold pins

static func _fridge(ci: CanvasItem, w: float, h: float) -> void:
	_rect(ci, -w * 0.36, -h * 0.44, w * 0.72, h * 0.88, Palette.PAPER)
	_rect(ci, -w * 0.36, -h * 0.12, w * 0.72, h * 0.02, Palette.CONCRETE_DARK)
	_rect(ci, w * 0.2, -h * 0.36, w * 0.05, h * 0.16, Palette.CONCRETE_DARK)
	_rect(ci, -w * 0.3, h * 0.3, w * 0.6, h * 0.1, Palette.RUST)  # rusty compressor

static func _relay(ci: CanvasItem, s: float) -> void:
	_rect(ci, -s * 0.24, -s * 0.12, s * 0.48, s * 0.34, Palette.FOG_RAID)
	_rect(ci, -s * 0.2, -s * 0.28, s * 0.4, s * 0.16, Palette.CONCRETE)
	for x in [-0.12, 0.0, 0.12]:
		_rect(ci, x * s - 1, -s * 0.36, 2, s * 0.1, Palette.ALUMINIUM)

# ---- the backpack ----

# A canvas sack that bulges with the load (fill 0..1), with the tops of what you carry (`top_items`, newest first)
# peeking out from under the flap. Drawn in a box of `size` at the origin of the CanvasItem.
static func draw_backpack(ci: CanvasItem, size: Vector2, fill: float, top_items: Array) -> void:
	var p := _pack()
	var W := size.x
	var H := size.y
	var cx := W / 2.0
	var bulge := 0.8 + 0.28 * minf(1.0, fill)  # the sack gets fatter as it fills
	var bw := W * 0.62 * bulge
	var top := H * 0.26
	var bot := H * 0.94
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

	# Shoulder straps behind the sack.
	for sx in [-1, 1]:
		_rect(ci, cx + sx * W * 0.2 - 6, H * 0.08, 12, H * 0.3, p["shade"])

	# Things sticking out of the top (under the flap), most recent first.
	for i in mini(3, top_items.size()):
		draw_icon(ci, String(top_items[i]), Rect2(cx - 46 + i * 30, top - 34 - (i % 2) * 6, 34, 40))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

	# The sack body: a rounded bag, wider at the bottom.
	var span := bot - top
	var body := PackedVector2Array([Vector2(cx - bw * 0.42, top)])
	body.append_array(_cubic(Vector2(cx - bw * 0.42, top), Vector2(cx - bw * 0.62, top + span * 0.4), Vector2(cx - bw * 0.58, bot), Vector2(cx - bw * 0.2, bot)))
	body.append(Vector2(cx + bw * 0.2, bot))
	body.append_array(_cubic(Vector2(cx + bw * 0.2, bot), Vector2(cx + bw * 0.58, bot), Vector2(cx + bw * 0.62, top + span * 0.4), Vector2(cx + bw * 0.42, top)))
	_fill(ci, body, p["canvas"])
	body.append(body[0])
	ci.draw_polyline(body, p["shade"], 2.0, true)

	# A side shadow, so it reads as round.
	_fill(ci, _ellipse(cx + bw * 0.28, (top + bot) / 2 + 10, bw * 0.14, span * 0.4), Color(Palette.FOG_CELLAR, 0.3))

	# Front pocket with a stitched edge.
	var pw := bw * 0.5
	var ph := span * 0.3
	var py := bot - ph - 14
	_rect(ci, cx - pw / 2, py, pw, ph, Palette.GUARD_GREEN_DARK)
	var st := PackedVector2Array([Vector2(cx - pw / 2 + 3, py + 3), Vector2(cx + pw / 2 - 3, py + 3), Vector2(cx + pw / 2 - 3, py + ph - 3),
		Vector2(cx - pw / 2 + 3, py + ph - 3), Vector2(cx - pw / 2 + 3, py + 3)])
	_dashed(ci, st, 4.0, 3.0, p["stitch"], 1.0)

	# The flap over the top, and two leather straps with brass buckles.
	var flap := PackedVector2Array([Vector2(cx - bw * 0.46, top - 4), Vector2(cx + bw * 0.46, top - 4)])
	flap.append_array(_quad(Vector2(cx + bw * 0.46, top - 4), Vector2(cx + bw * 0.44, top + H * 0.2), Vector2(cx, top + H * 0.22)))
	flap.append_array(_quad(Vector2(cx, top + H * 0.22), Vector2(cx - bw * 0.44, top + H * 0.2), Vector2(cx - bw * 0.46, top - 4)))
	_fill(ci, flap, Palette.GUARD_GREEN_DARK)
	flap.append(flap[0])
	ci.draw_polyline(flap, p["shade"], 2.0, true)
	for sx in [-1, 1]:
		var x: float = cx + sx * bw * 0.2
		_rect(ci, x - 5, top + H * 0.06, 10, H * 0.3, p["strap"])
		ci.draw_rect(Rect2(x - 7, top + H * 0.22, 14, 10), p["buckle"], false, 2.0)

	# Seams start to strain when it's nearly full.
	if fill > 0.85:
		var seam := PackedVector2Array([Vector2(cx - bw * 0.5, top + span * 0.35)])
		seam.append_array(_quad(seam[0], Vector2(cx - bw * 0.6, top + span * 0.6), Vector2(cx - bw * 0.45, bot - 20)))
		_dashed(ci, seam, 3.0, 4.0, Palette.WARNING_RED, 1.5)

# ---- ready-made Controls for the bag window ----

# One piece, clipped to its own box so a picture never spills into the next square.
class IconView extends Control:
	var item_id := ""
	func _init(id := "") -> void:
		item_id = id
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks go to the grid underneath
	func _draw() -> void:
		BagIcons.draw_icon(self, item_id, Rect2(Vector2.ZERO, size))

# The backpack picture; reads the bag from GameState and redraws whenever it changes.
class PackView extends Control:
	const W := 220.0
	const H := 270.0
	func _init() -> void:
		custom_minimum_size = Vector2(W, H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.bag_changed.connect(queue_redraw)
	func _draw() -> void:
		var gs := get_node_or_null("/root/GameState")
		if gs == null:
			return
		var bag: Array = gs.state["bag"].duplicate()
		bag.reverse()  # newest first
		BagIcons.draw_backpack(self, Vector2(W, H), gs.bag_weight() / gs.bag_capacity(), bag)
