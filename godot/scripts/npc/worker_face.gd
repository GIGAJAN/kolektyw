# The railway worker's head (#1102): face, hair and hard hat, a 1:1 port of buildFace / buildHat in src/raid/workerModel.js.
# An ordinary tired man of 40-55. Features sit on the curved front of the head, in units of the head radius, so nothing
# floats or sinks. They are big and few, so five men in a line differ at 5-10 m. Warm, never a caricature (moodboard section 9).
# Built looking along +Z, like the guards; RailwayWorker turns the whole man once.
class_name WorkerFace
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")
const BROW_H := {"thin": 0.05, "bushy": 0.20, "grey": 0.15, "dark": 0.14, "joined": 0.13}
const NOSES := {   # size, bridge length, nostril width
	"small": {"s": 0.75, "len": 0.30, "wide": 1.0}, "long": {"s": 0.95, "len": 0.44, "wide": 0.85},
	"wide": {"s": 1.0, "len": 0.28, "wide": 1.6}, "red": {"s": 1.3, "len": 0.32, "wide": 1.15},
}

var _p: Node3D       # what the parts hang on
var _r: float        # head radius
var _sy: float       # how much longer than wide the head is
var _l: Dictionary   # WorkerLook.roll()

static func build(parent: Node3D, r: float, sy: float, look: Dictionary) -> void:
	var f := WorkerFace.new()
	f._p = parent
	f._r = r
	f._sy = sy
	f._l = look
	var head := ball(r, look.skin, 14, 10)
	head.scale = Vector3(1.0, sy, 0.95)
	parent.add_child(head)
	f._eyes()
	f._nose()
	f._jaw()
	f._mouth_and_hair()
	f._hat()

# --- colour helpers: three.js scales and mixes colours in linear light, so do the same or the shades come out darker ---

static func shade(c: Color, k: float) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * k, l.g * k, l.b * k).linear_to_srgb()

static func mix(a: Color, b: Color, t: float) -> Color:
	return a.srgb_to_linear().lerp(b.srgb_to_linear(), t).linear_to_srgb()

## A ball with the same facets as THREE.SphereGeometry: w round, h down, a flat facet (not an edge) to the front when
## w is 14. The mesh is turned inside a holder, so the holder's scale squashes along the head's own axes.
static func ball(r: float, color: Color, w := 8, h := 6) -> Node3D:
	var holder := Node3D.new()
	var m := G.ball(r, color, w, h - 1)   # Godot counts the rings between the bands
	m.rotation.y = -PI / 2.0
	holder.add_child(m)
	return holder

# --- placing ---

func _box(w: float, h: float, d: float, color: Color) -> Node3D:
	return G.box(w * _r, h * _r, d * _r, color)

# Sticks a part on the curved front of the head at (x, y) in head radii, `lift` out from the skin, turned with the curve.
func _put(n: Node3D, x: float, y: float, lift := 0.0) -> Node3D:
	var z := 0.95 * _r * sqrt(maxf(0.05, 1.0 - x * x - y * y))
	n.position = Vector3(x * _r, y * _r * _sy, z + lift * _r)
	n.rotation.y = asin(clampf(x, -0.9, 0.9)) * 0.6
	_p.add_child(n)
	return n

# Places a part by plain coordinates in head radii.
func _at(n: Node3D, x: float, y: float, z: float) -> void:
	_p.add_child(G.at(n, x * _r, y * _r * _sy, z * _r))

# --- the parts ---

func _eyes() -> void:
	var hair: Color = _l.hair
	var skin: Color = _l.skin
	var dark: Color = _l.skin_shade
	var brow_col: Color = {"thin": shade(hair, 0.8), "bushy": hair, "grey": Palette.GUARD_HAIR,
		"dark": Palette.GUARD_EYE, "joined": shade(hair, 0.7)}[_l.brows]
	var bushy: bool = _l.brows == "bushy"
	var tuft := 0.26 if _l.bald else 0.34
	for s in [-1.0, 1.0]:
		_put(_box(0.40, 0.22, 0.10, dark), s * 0.38, 0.14)   # eye socket in shadow
		_put(_box(0.26, 0.10, 0.06, Palette.GUARD_EYE_WHITE), s * 0.38, 0.14, 0.04)
		_put(_box(0.10, 0.09, 0.04, Palette.GUARD_EYE), s * 0.38, 0.14, 0.075)
		_put(_box(0.32, 0.07, 0.08, skin), s * 0.38, 0.20, 0.06)   # upper lid
		var brow := _put(_box(0.48 if bushy else 0.40, BROW_H[_l.brows], 0.17 if bushy else 0.12, brow_col), s * 0.40, 0.31, 0.07)
		brow.rotation.z = s * float(_l.brow_tilt)
		if _l.old > 0.5:
			_put(_box(0.30, 0.07, 0.07, dark), s * 0.38, 0.03, 0.05)   # bags
		if _l.old > 0.25:
			for k in [-1.0, 1.0]:   # crow's feet
				_put(_box(0.14, 0.022, 0.03, dark), s * 0.70, 0.14 + k * 0.05, 0.01).rotation.z = s * k * 0.35
		if _l.old > 0.4:
			_put(_box(0.04, 0.26, 0.04, dark), s * 0.30, -0.28, 0.05)   # smile line
		if _l.ruddy:
			_put(_box(0.30, 0.20, 0.05, mix(skin, Palette.WORKER_RUDDY, 0.45)), s * 0.52, -0.10, 0.03)   # red cheeks
		var ear := _box(0.12, 0.34 * _l.ear_scale, 0.22 * _l.ear_scale, skin)
		if _l.ears_stick:
			ear.rotation.y = s * 0.55
		_at(ear, s * (1.04 if _l.ears_stick else 1.0), 0.02, 0.0)
		_at(_box(0.14, tuft, 0.26 if _l.bald else 0.46, hair), s * 0.93, 0.28, -0.10)   # hair at the temples
		if _l.hair_kind == "saltPepper":
			_at(_box(0.16, 0.10, 0.20, Palette.GUARD_HAIR), s * 0.94, 0.38, -0.02)   # light flecks over them
		if _l.glasses:
			_glasses_side(s)
	if _l.glasses:
		_put(_box(0.20, 0.026, 0.04, Palette.WORKER_GLASSES), 0.0, 0.17, 0.11)   # bridge
	if _l.brows == "joined":
		_put(_box(0.22, 0.12, 0.10, brow_col), 0.0, 0.30, 0.08)

func _glasses_side(s: float) -> void:
	var col := Palette.WORKER_GLASSES
	_put(_box(0.40, 0.026, 0.04, col), s * 0.38, 0.26, 0.11)
	_put(_box(0.40, 0.026, 0.04, col), s * 0.38, 0.02, 0.11)
	_put(_box(0.026, 0.24, 0.04, col), s * 0.18, 0.14, 0.11)
	_put(_box(0.026, 0.24, 0.04, col), s * 0.58, 0.14, 0.11)
	_put(_box(0.024, 0.024, 0.60, col), s * 0.80, 0.18, -0.10)   # the arm back to the ear

func _nose() -> void:
	var nose: Dictionary = NOSES[_l.nose]
	var n: float = nose.s
	var longer: float = nose.len - 0.30
	var col: Color = mix(_l.skin, Palette.WORKER_RUDDY, 0.7) if _l.nose == "red" else _l.skin
	_put(_box(0.16 * n, nose.len, 0.14, _l.skin), 0.0, 0.14 - longer * 0.5, 0.06)
	var tip := -0.07 - longer * 0.9
	_put(ball(0.23 * n * _r, col), 0.0, tip, 0.13 * n + longer * 0.5).scale.x = nose.wide
	for s in [-1.0, 1.0]:
		_put(ball(0.11 * n * _r, col, 6, 5), s * 0.14 * n * nose.wide, tip - 0.08, 0.09)
		_put(_box(0.06, 0.035, 0.05, Palette.WORKER_NOSTRIL), s * 0.07 * nose.wide, tip - 0.19, 0.15 * n)

func _jaw() -> void:
	var stubbly: bool = _l.face_hair in ["stubble", "greyStubble"]
	var stub := mix(_l.skin, Palette.GUARD_HAIR, 0.55) if _l.face_hair == "greyStubble" else mix(_l.skin, Palette.GUARD_STUBBLE, 0.5)
	var col: Color = stub if stubbly else _l.skin
	match _l.jaw:
		"square":
			_at(G.box(_r * 1.18, _r * 0.46 * _sy, _r * 0.72, col), 0.0, -0.62, 0.22)
		"narrow":
			var jaw := ball(0.72 * _r, col, 9, 6)
			jaw.scale = Vector3(0.72, 0.55, 0.70)
			_at(jaw, 0.0, -0.66, 0.30)
		_:
			var jaw := ball(0.72 * _r, col, 9, 6)
			jaw.scale = Vector3(1.12, 0.50, 0.80)
			_at(jaw, 0.0, -0.58, 0.28)
	if stubbly:
		for s in [-1.0, 1.0]:
			_put(_box(0.26, 0.20, 0.04, stub), s * 0.50, -0.25, 0.02)
		_put(_box(0.40, 0.08, 0.05, stub), 0.0, -0.31, 0.09)
	# Heavier build or a round jaw: a soft double chin.
	if _l.build == "belly" or _l.jaw == "round":
		var chin := ball(0.6 * _r, _l.skin_shade)
		chin.scale = Vector3(1.0, 0.4 if _l.build == "belly" else 0.28, 0.7)
		_at(chin, 0.0, -0.86, 0.26)

func _mouth_and_hair() -> void:
	var hair: Color = _l.hair
	var tache := shade(hair, 0.9 if _l.hair_grey else 0.75)
	match _l.face_hair:
		"moustache":
			_put(_box(0.44, 0.07, 0.12, tache), 0.0, -0.33, 0.09)
		"walrus":   # big, with drooping ends
			_put(_box(0.84, 0.20, 0.17, tache), 0.0, -0.34, 0.09)
			for s in [-1.0, 1.0]:
				_put(_box(0.15, 0.36, 0.13, tache), s * 0.40, -0.50, 0.05).rotation.z = s * 0.12
		"beard":   # short and full: round the chin, up the cheeks, a moustache growing into it
			var col := Palette.GUARD_HAIR if _l.hair_grey else shade(hair, 0.85)
			_put(_box(1.0, 0.34, 0.26, col), 0.0, -0.64, 0.12)
			for s in [-1.0, 1.0]:
				_put(_box(0.22, 0.52, 0.14, col), s * 0.62, -0.30)
			_put(_box(0.50, 0.08, 0.10, col), 0.0, -0.36, 0.09)
	_put(_box(0.36, 0.04, 0.05, Palette.GUARD_MOUTH), 0.0, -0.46, 0.04)   # a plain level mouth and a lower lip
	_put(_box(0.26, 0.05, 0.05, mix(_l.skin, Palette.GUARD_MOUTH, 0.3)), 0.0, -0.52, 0.04)
	# The back of the head, so from behind he is still somebody: hair, or bare skin with a fringe at the nape.
	if _l.bald:
		_at(_box(1.2, 0.16, 0.2, hair), 0.0, -0.20, -0.84)
	else:
		_at(_box(1.55, 0.62, 0.42, hair), 0.0, 0.10, -0.82)

# Hard hat: a low dome, a short all-round brim, a peak, ridges. Faded and dull.
func _hat() -> void:
	var col := Palette.WORKER_HAT_WHITE if _l.hat == "white" else Palette.WORKER_HAT_ORANGE
	var rh := _r * 1.12
	var hat := Node3D.new()
	hat.position.y = _r * _sy * 0.55
	hat.rotation.z = _l.hat_tilt
	var rows := []
	for i in 9:
		rows.append(PI / 2.0 * i / 8.0)
	hat.add_child(G.sheet(14, rows, func(u: float, up: float) -> Vector3:
		return Vector3(-cos(TAU * u) * cos(up), sin(up), sin(TAU * u) * cos(up) * 1.1) * rh, col))
	var brim := G.cyl(rh * 1.1, rh * 1.1, 0.012, col, 14)
	brim.scale.z = 1.12
	hat.add_child(G.at(brim, 0.0, 0.004, 0.0))
	hat.add_child(G.at(G.cyl(rh, rh, 0.018, Palette.WORKER_HAT_BAND, 14), 0.0, -0.004, 0.0))   # sweatband under the rim
	var peak := G.box(rh * 1.3, 0.012, rh * 0.55, col)
	peak.rotation.x = 0.16
	hat.add_child(G.at(peak, 0.0, 0.0, rh * 1.22))
	hat.add_child(G.at(G.box(rh * 0.20, 0.016, rh * 1.2, shade(col, 0.92)), 0.0, rh * 0.985, 0.0))   # middle ridge
	for s in [-1.0, 1.0]:
		hat.add_child(G.at(G.box(0.012, 0.03, rh, shade(col, 0.94)), s * rh * 0.52, rh * 0.85, 0.0))
	_p.add_child(hat)
