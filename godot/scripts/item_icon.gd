# Little flat pictures of the items for the bag window, drawn in code (no image files). Port of src/raid/inventoryIcons.js.
# Shapes and the cable colours come from data/inventory.json "ICONS"; the other small colours are the same hexes as in the JS file.
# Use: preload("item_icon.gd").paint(self, "medal", Vector2(46, 46)) inside any CanvasItem's _draw().
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")

const STRAP := Color("#5a4632")
const SHADE := Color("#2b2d27")
const GOLD := Color("#e0b25a")
const COPPER_DARK := Color("#b8662e")
const SILVER := Color("#a7adaf")
const SILVER_LIGHT := Color("#c4c8c9")
const BLACK_GREEN := Color("#14160f")
const COIN_DARK := Color("#c8a050")

# Draws one piece into a box of `size` at the CanvasItem's origin. The caller clips (clip_contents) so it never spills.
static func paint(ci: CanvasItem, item_id: String, size: Vector2) -> void:
	var icons: Dictionary = GameData.load_data("inventory")["ICONS"]
	var icon: Dictionary = icons.get(item_id, {"shape": "box"})
	var w := size.x
	var h := size.y
	var s := minf(w, h)  # the shorter side sets the scale
	var c := size * 0.5
	ci.draw_set_transform(c, 0.0, Vector2.ONE)
	match String(icon.get("shape", "box")):
		"coil": _coil(ci, c, w, h, s, Color(String(icon["skin"])), Color(String(icon["core"])))
		"bundle": _bundle(ci, c, w, h, s, Color(String(icon["skin"])), Color(String(icon["core"])))
		"medal":
			_rect(ci, -s * 0.12, -s * 0.38, s * 0.24, s * 0.3, PaletteScript.BRICK)
			ci.draw_circle(Vector2(0, s * 0.12), s * 0.26, GOLD)
			ci.draw_circle(Vector2(0, s * 0.12), s * 0.14, COPPER_DARK)
		"watch":
			_rect(ci, -s * 0.1, -s * 0.42, s * 0.2, s * 0.84, STRAP)
			ci.draw_circle(Vector2.ZERO, s * 0.22, SILVER)
			ci.draw_circle(Vector2.ZERO, s * 0.17, PaletteScript.TEXT_PAPER)
			ci.draw_line(Vector2.ZERO, Vector2(0, -s * 0.12), SHADE, 1.5)
			ci.draw_line(Vector2.ZERO, Vector2(s * 0.08, 0), SHADE, 1.5)
		"coins":
			for i in 4:
				_rect(ci, -s * 0.22, s * 0.18 - i * s * 0.1, s * 0.44, s * 0.08, COIN_DARK if i % 2 == 1 else GOLD)
			ci.draw_circle(Vector2(s * 0.16, -s * 0.2), s * 0.13, GOLD)
		"spoons":
			ci.draw_set_transform(c, -0.5, Vector2.ONE)
			for dx in [-0.14, 0.0, 0.14]:
				_rect(ci, dx * s - s * 0.025, -s * 0.15, s * 0.05, s * 0.5, SILVER)
				_ellipse(ci, Vector2(dx * s, -s * 0.24), s * 0.06, s * 0.11, SILVER_LIGHT)
		"tv":
			_rect(ci, -w * 0.42, -h * 0.36, w * 0.84, h * 0.66, STRAP)
			_rect(ci, -w * 0.34, -h * 0.28, w * 0.52, h * 0.48, BLACK_GREEN)
			for y in [-0.15, 0.05]:
				ci.draw_circle(Vector2(w * 0.3, h * y), w * 0.04, PaletteScript.TEXT_PAPER)
			_rect(ci, -w * 0.3, h * 0.3, w * 0.06, h * 0.1, SHADE)
			_rect(ci, w * 0.24, h * 0.3, w * 0.06, h * 0.1, SHADE)
		"radio":
			_rect(ci, -w * 0.42, -h * 0.32, w * 0.84, h * 0.64, STRAP)
			_rect(ci, -w * 0.36, -h * 0.2, w * 0.36, h * 0.4, SHADE)
			_rect(ci, w * 0.06, -h * 0.2, w * 0.3, h * 0.2, PaletteScript.TEXT_PAPER)
			ci.draw_circle(Vector2(w * 0.21, h * 0.16), h * 0.08, PaletteScript.BRICK)
		"board":
			_rect(ci, -w * 0.4, -h * 0.3, w * 0.8, h * 0.6, Color(String(icon.get("board", "#3d5a3a"))))
			for i in 3:
				_rect(ci, -w * 0.3 + i * w * 0.22, -h * 0.15, w * 0.14, h * 0.18, BLACK_GREEN)
			_rect(ci, -w * 0.36, h * 0.18, w * 0.72, h * 0.06, GOLD)  # gold pins
		"fridge":
			_rect(ci, -w * 0.36, -h * 0.44, w * 0.72, h * 0.88, PaletteScript.PAPER)
			_rect(ci, -w * 0.36, -h * 0.12, w * 0.72, h * 0.02, PaletteScript.CONCRETE_DARK)
			_rect(ci, w * 0.2, -h * 0.36, w * 0.05, h * 0.16, PaletteScript.CONCRETE_DARK)
			_rect(ci, -w * 0.3, h * 0.3, w * 0.6, h * 0.1, PaletteScript.RUST)  # rusty compressor
		"relay":
			_rect(ci, -s * 0.24, -s * 0.12, s * 0.48, s * 0.34, SHADE)
			_rect(ci, -s * 0.2, -s * 0.28, s * 0.4, s * 0.16, PaletteScript.CONCRETE)
			for x in [-0.12, 0.0, 0.12]:
				_rect(ci, x * s - 1.0, -s * 0.36, 2.0, s * 0.1, SILVER)
		_:
			_rect(ci, -s * 0.3, -s * 0.3, s * 0.6, s * 0.6, PaletteScript.CONCRETE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _rect(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), col)

# Filled ellipse: a circle drawn under a squashed transform (keeps the current rotation and centre).
static func _ellipse(ci: CanvasItem, at: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)

# A coiled cable: a few loose loops and a copper end sticking out.
static func _coil(ci: CanvasItem, c: Vector2, w: float, h: float, s: float, skin: Color, core: Color) -> void:
	var lw := maxf(2.0, s * 0.09)
	for i in 3:
		var off := Vector2((i - 1) * s * 0.05, (i - 1) * s * 0.04)
		var rot := 0.2 * i
		var pts := PackedVector2Array()
		for k in 21:
			var a := TAU * k / 20.0
			var p := Vector2(cos(a) * w * 0.36, sin(a) * h * 0.3).rotated(rot) + off
			pts.append(p)
		ci.draw_polyline(pts, skin, lw)
	ci.draw_line(Vector2(w * 0.3, h * 0.12), Vector2(w * 0.42, h * 0.3), core, lw)

# Straight lengths bundled together, cut ends showing the core.
static func _bundle(ci: CanvasItem, c: Vector2, w: float, h: float, s: float, skin: Color, core: Color) -> void:
	var n := 4
	var t := maxf(3.0, s * 0.13)
	ci.draw_set_transform(c, -0.6, Vector2.ONE)
	var len := Vector2(w, h).length() * 0.42
	for i in n:
		var off := (i - (n - 1) / 2.0) * t * 1.15
		_rect(ci, -len, off - t / 2.0, len * 2.0, t, skin)
		ci.draw_circle(Vector2(len, off), t * 0.32, core)
	_rect(ci, -len * 0.25, -t * 2.6, t * 0.7, t * 5.2, STRAP)  # a strap round the bundle
