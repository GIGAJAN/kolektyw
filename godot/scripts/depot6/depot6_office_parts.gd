# Depot 6 stage 6c part A2 (#507): the furniture kinds of the office and gatehouses (desk, filing cabinet, steel shelf, safe...),
# drawn from boxes in a prop's own frame: u runs along the prop's width, v out of its back towards its front, y up.
# Sizes come from the "kinds" table of data/depot6/office.json; colours are logical keys of shells.json "colors".
# Big things get ONE box collider (hide behind them); small things (phone, kettle, papers, boards, calendar) are visual only.
class_name Depot6OfficeParts
extends RefCounted

# c = {z: Depot6Zone, o: Vector2 (world point of u 0, v 0), uv: Vector2, vv: Vector2, fy: floor height, cols: Array of AABB}
static func make(c: Dictionary, kind: String, p: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(p.get("w", k["w"]))
	var d := float(p.get("d", k["d"]))
	var h := float(k["h"])
	match kind:
		"desk": _desk(c, p, w, d, h, rng)
		"table": _table(c, p, w, d, h, rng)
		"cabinet": _cabinet(c, w, d, h)
		"shelf": _shelf(c, w, d, h, rng)
		"hanger": _hanger(c, w, d)
		"stove": _stove(c, w, d, h)
		"heater": _heater(c, w, d, h)
		"board": _board(c, w, rng)
		"calendar": _calendar(c, w)
		"counter": _counter(c, w, d, h)
		"drawing": _drawing(c, w, d, h)
		"bookcase": _bookcase(c, w, d, h, rng)
		"safe": _safe(c, w, d, h)
		"rug": _rug(c, w, d)
		"planboard": _planboard(c, w)
		"keyboard": _keyboard(c, w)
		"bench": _bench(c, w, d, h)
		"locker": _locker(c, w, d, h)
		"sofa": _sofa(c, w, d, h)
		"toilet": _toilet(c, w, d, h)
		"sink": _sink(c, w, d, h)
		"stall": _stall(c, w, d, h)
		"medkit": _medkit(c, w)

# --- helpers ------------------------------------------------------------------------------------------------------

static func _rect(c: Dictionary, u0: float, u1: float, v0: float, v1: float) -> Array:
	var a: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * u0 + (c["vv"] as Vector2) * v0
	var b: Vector2 = (c["o"] as Vector2) + (c["uv"] as Vector2) * u1 + (c["vv"] as Vector2) * v1
	return [minf(a.x, b.x), maxf(a.x, b.x), minf(a.y, b.y), maxf(a.y, b.y)]

static func _b(c: Dictionary, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, col: String) -> void:
	var r := _rect(c, u0, u1, v0, v1)
	var fy := float(c["fy"])
	(c["z"] as Depot6Zone).box(r[0], r[1], fy + y0, fy + y1, r[2], r[3], col, false)

# The one collider of a big prop.
static func _col(c: Dictionary, u0: float, u1: float, v0: float, v1: float, y1: float) -> void:
	var r := _rect(c, u0, u1, v0, v1)
	var fy := float(c["fy"])
	(c["z"] as Depot6Zone).collider(r[0], r[1], fy, fy + y1, r[2], r[3])
	(c["cols"] as Array).append(AABB(Vector3(r[0], fy, r[2]), Vector3(r[1] - r[0], y1, r[3] - r[2])))

# A chair at u centre uc, v centre vc. sit = +1: the sitter looks towards +v (back of the chair at the -v side).
static func _chair(c: Dictionary, uc: float, vc: float, sit: float) -> void:
	_b(c, uc - 0.04, uc + 0.04, vc - 0.04, vc + 0.04, 0.0, 0.42, "steel")
	_b(c, uc - 0.21, uc + 0.21, vc - 0.21, vc + 0.21, 0.42, 0.47, "wood")
	var b0 := vc - sit * 0.21
	_b(c, uc - 0.2, uc + 0.2, minf(b0, b0 - sit * 0.04), maxf(b0, b0 - sit * 0.04), 0.47, 0.9, "wood")

# --- kinds --------------------------------------------------------------------------------------------------------

static func _desk(c: Dictionary, p: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	_b(c, 0.0, 0.4, 0.0, d, 0.0, h - 0.05, "varnish")
	_b(c, w - 0.4, w, 0.0, d, 0.0, h - 0.05, "varnish")
	_b(c, 0.4, w - 0.4, 0.0, 0.03, 0.2, h - 0.05, "varnish")  # modesty panel
	_b(c, -0.02, w + 0.02, 0.0, d + 0.03, h - 0.05, h, "varnishLight")
	_col(c, 0.0, w, 0.0, d, h)
	_chair(c, w * 0.5 + rng.randf_range(-0.12, 0.12), d + 0.3 + rng.randf_range(0.0, 0.12), -1.0)
	if p.get("phone", true):  # black bakelite phone with its handset on top
		_b(c, 0.3, 0.5, 0.35, 0.53, h, h + 0.08, "phone")
		_b(c, 0.28, 0.52, 0.4, 0.46, h + 0.08, h + 0.11, "phone")
	if rng.randf() < 0.8:
		_b(c, w - 0.85, w - 0.5, 0.2, 0.42, h, h + 0.012, "paper")
	if rng.randf() < 0.5:
		_b(c, w - 0.75, w - 0.5, 0.32, 0.52, h, h + 0.03, "paper")

static func _table(c: Dictionary, p: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	for lu in [0.02, w - 0.08]:
		for lv in [0.02, d - 0.08]:
			_b(c, lu, lu + 0.06, lv, lv + 0.06, 0.0, h - 0.04, "varnish")
	_b(c, -0.02, w + 0.02, -0.02, d + 0.02, h - 0.04, h, "varnishLight")
	_col(c, 0.0, w, 0.0, d, h)
	var each := int(p.get("chairsEach", 0))
	if each > 0:  # meeting table: chairs on both long sides
		for i in each:
			var uc := w * (float(i) + 0.5) / float(each)
			_chair(c, uc + rng.randf_range(-0.06, 0.06), -0.3 - rng.randf_range(0.0, 0.1), 1.0)
			_chair(c, uc + rng.randf_range(-0.06, 0.06), d + 0.3 + rng.randf_range(0.0, 0.1), -1.0)
	elif p.get("chair", true):
		_chair(c, w * 0.5 + rng.randf_range(-0.1, 0.1), d + 0.3 + rng.randf_range(0.0, 0.1), -1.0)
	if p.get("logbook", false):  # log book with a ribbon of paper
		_b(c, 0.2, 0.46, 0.2, 0.39, h, h + 0.03, "guardDark")
		_b(c, 0.22, 0.44, 0.22, 0.37, h + 0.03, h + 0.036, "paper")
	if p.get("kettle", false):  # aluminium kettle with a spout
		_b(c, w - 0.35, w - 0.18, 0.25, 0.42, h, h + 0.19, "alu")
		_b(c, w - 0.18, w - 0.1, 0.31, 0.36, h + 0.1, h + 0.14, "alu")

static func _cabinet(c: Dictionary, w: float, d: float, h: float) -> void:
	_b(c, 0.0, w, 0.0, d, 0.0, h, "guard")
	_col(c, 0.0, w, 0.0, d, h)
	for y in [0.45, 0.95, 1.4]:  # drawer joints and handles on the front
		_b(c, 0.03, w - 0.03, d, d + 0.01, y, y + 0.025, "guardDark")
		_b(c, w * 0.5 - 0.08, w * 0.5 + 0.08, d, d + 0.02, y + 0.12, y + 0.16, "steel")

static func _shelf(c: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	_col(c, 0.0, w, 0.0, d, h)
	_b(c, 0.0, 0.04, 0.0, d, 0.0, h, "steel")
	_b(c, w - 0.04, w, 0.0, d, 0.0, h, "steel")
	_b(c, 0.04, w - 0.04, 0.0, 0.02, 0.0, h, "steel")  # back
	var files := ["paper", "woodDark", "guardDark", "rug", "paper"]
	for i in 5:
		var y := 0.15 + 0.4 * i
		_b(c, 0.04, w - 0.04, 0.02, d, y, y + 0.03, "steel")
		if i == 4:
			break
		var u := 0.08
		while u < w - 0.2:  # box files, each a little different in width and height
			var fw := rng.randf_range(0.07, 0.13)
			_b(c, u, u + fw, 0.08, d - 0.04, y + 0.03, y + 0.03 + rng.randf_range(0.22, 0.33), String(files[rng.randi() % files.size()]))
			u += fw + rng.randf_range(0.0, 0.03)

static func _hanger(c: Dictionary, w: float, d: float) -> void:
	_b(c, 0.0, w, 0.0, 0.03, 1.5, 1.58, "woodDark")
	for u in [0.1, 0.3, 0.5]:
		_b(c, u - 0.015, u + 0.015, 0.03, 0.09, 1.5, 1.54, "steel")
	_b(c, 0.12, 0.42, 0.03, d, 0.7, 1.5, "guardDark")  # a hanging coat

static func _stove(c: Dictionary, w: float, d: float, h: float) -> void:  # piecyk: small iron stove with a pipe
	_b(c, 0.0, w, 0.0, d, 0.0, h, "steel")
	_col(c, 0.0, w, 0.0, d, h)
	_b(c, -0.02, w + 0.02, -0.02, d + 0.02, h, h + 0.04, "sootBlack")
	_b(c, w * 0.5 - 0.05, w * 0.5 + 0.05, d * 0.5 - 0.05, d * 0.5 + 0.05, h + 0.04, 2.8, "steel")
	_b(c, w * 0.5 - 0.1, w * 0.5 + 0.1, d, d + 0.015, 0.3, 0.6, "sootBlack")  # fire door
	_b(c, -0.05, w + 0.05, -0.05, d + 0.25, 0.0, 0.012, "sootBlack")  # sheet on the floor

static func _heater(c: Dictionary, w: float, d: float, h: float) -> void:  # old electric heater, visual only
	_b(c, 0.02, w - 0.02, 0.0, d, 0.0, 0.06, "steel")
	_b(c, 0.0, w, 0.0, 0.04, 0.06, h, "alu")
	_b(c, 0.1, w - 0.1, 0.04, d - 0.04, 0.12, 0.2, "copper")

static func _board(c: Dictionary, w: float, rng: RandomNumberGenerator) -> void:  # notice board with pinned sheets
	_b(c, 0.0, w, 0.0, 0.04, 1.2, 1.9, "woodDark")
	_b(c, 0.04, w - 0.04, 0.04, 0.05, 1.24, 1.86, "wood")
	for i in 4:
		var u := 0.08 + (w - 0.4) * float(i) / 3.0
		var y := 1.3 + rng.randf_range(0.0, 0.35)
		_b(c, u, u + 0.16 + rng.randf_range(0.0, 0.06), 0.05, 0.056, y, y + 0.2, "paper")

static func _calendar(c: Dictionary, w: float) -> void:
	_b(c, 0.0, w, 0.0, 0.012, 1.3, 1.62, "paper")
	_b(c, 0.0, w, 0.0, 0.016, 1.55, 1.62, "rug")

static func _counter(c: Dictionary, w: float, d: float, h: float) -> void:
	_b(c, 0.0, w, 0.0, d, 0.0, h - 0.05, "varnish")
	_b(c, -0.03, w + 0.03, -0.03, d + 0.1, h - 0.05, h, "varnishLight")
	_col(c, 0.0, w, 0.0, d, h)

static func _drawing(c: Dictionary, w: float, d: float, h: float) -> void:  # technical department drawing table with a stool
	for lu in [0.04, w - 0.1]:
		for lv in [0.04, d - 0.1]:
			_b(c, lu, lu + 0.06, lv, lv + 0.06, 0.0, h - 0.07, "steel")
	_b(c, 0.0, w, 0.0, d, h - 0.07, h, "varnishLight")
	_b(c, 0.15, w - 0.15, 0.1, d - 0.1, h, h + 0.01, "paper")
	_col(c, 0.0, w, 0.0, d, h)
	_b(c, w * 0.5 - 0.15, w * 0.5 + 0.15, d + 0.2, d + 0.5, 0.0, 0.55, "wood")

static func _bookcase(c: Dictionary, w: float, d: float, h: float, rng: RandomNumberGenerator) -> void:
	_b(c, 0.0, w, 0.0, d, 0.0, h, "varnish")
	_col(c, 0.0, w, 0.0, d, h)
	var books := ["rug", "guardDark", "paper", "woodDark", "brassDark"]
	for i in 5:
		var y := 0.25 + 0.36 * i
		var u := 0.06
		while u < w - 0.14:
			var bw := rng.randf_range(0.04, 0.09)
			_b(c, u, u + bw, d, d + 0.02, y, y + rng.randf_range(0.2, 0.3), String(books[rng.randi() % books.size()]))
			u += bw + 0.01

static func _safe(c: Dictionary, w: float, d: float, h: float) -> void:  # dark steel safe with a brass dial
	_b(c, 0.0, w, 0.0, d, 0.0, h, "steel")
	_col(c, 0.0, w, 0.0, d, h)
	_b(c, 0.05, w - 0.05, d, d + 0.02, 0.05, h - 0.05, "sootBlack")
	_b(c, w * 0.5 - 0.08, w * 0.5 + 0.08, d + 0.02, d + 0.04, 0.45, 0.61, "yellow")  # brass dial
	_b(c, w * 0.5 - 0.01, w * 0.5 + 0.01, d + 0.04, d + 0.05, 0.5, 0.62, "coal")
	_b(c, w - 0.2, w - 0.16, d + 0.02, d + 0.06, 0.3, 0.5, "yellow")  # handle

static func _rug(c: Dictionary, w: float, d: float) -> void:  # faded rug on the boards, visual only
	_b(c, 0.0, w, 0.0, d, 0.0, 0.012, "rugEdge")
	_b(c, 0.1, w - 0.1, 0.1, d - 0.1, 0.0, 0.016, "rug")

static func _planboard(c: Dictionary, w: float) -> void:  # plan of the works: coloured rectangles, no text
	_b(c, 0.0, w, 0.0, 0.05, 1.2, 2.4, "woodDark")
	_b(c, 0.05, w - 0.05, 0.05, 0.06, 1.25, 2.35, "paper")
	var rects := [[0.15, 0.9, 1.9, 2.25, "yellow"], [1.05, 1.5, 1.6, 2.25, "locoGreen"], [1.65, 2.05, 1.9, 2.25, "wagon"],
		[0.15, 0.6, 1.35, 1.75, "brickLight"], [0.75, 1.3, 1.3, 1.5, "guard"], [1.45, 2.05, 1.3, 1.7, "locoGreen"]]
	for r in rects:
		_b(c, minf(float(r[0]) * w / 2.2, w - 0.1), minf(float(r[1]) * w / 2.2, w - 0.06), 0.06, 0.066, float(r[2]), float(r[3]), String(r[4]))

static func _keyboard(c: Dictionary, w: float) -> void:  # board of keys on hooks (gatehouse)
	_b(c, 0.0, w, 0.0, 0.04, 1.3, 1.8, "woodDark")
	for row in 2:
		for i in 4:
			var u := 0.08 + float(i) * (w - 0.2) / 4.0
			_b(c, u, u + 0.05, 0.04, 0.06, 1.38 + 0.2 * row, 1.5 + 0.2 * row, "brassDark")

# --- #618: changing room, waiting room and WC --------------------------------------------------------------------

static func _bench(c: Dictionary, w: float, d: float, h: float) -> void:  # plank bench on two steel legs, changing room
	_b(c, 0.1, 0.16, 0.05, d - 0.05, 0.0, h - 0.04, "steel")
	_b(c, w - 0.16, w - 0.1, 0.05, d - 0.05, 0.0, h - 0.04, "steel")
	_b(c, 0.0, w, 0.0, d, h - 0.04, h, "woodDark")
	_col(c, 0.0, w, 0.0, d, h)

static func _locker(c: Dictionary, w: float, d: float, h: float) -> void:  # guard-green steel locker, vent slits at the top
	_b(c, 0.0, w, 0.0, d, 0.0, h, "guard")
	_col(c, 0.0, w, 0.0, d, h)
	_b(c, 0.02, w - 0.02, d, d + 0.01, 0.0, 0.03, "guardDark")
	for i in 3:
		_b(c, 0.08, w - 0.08, d, d + 0.01, h - 0.3 + 0.07 * i, h - 0.3 + 0.07 * i + 0.025, "sootBlack")
	_b(c, w - 0.1, w - 0.06, d, d + 0.03, 0.95, 1.1, "steel")

static func _sofa(c: Dictionary, w: float, d: float, h: float) -> void:  # worn waiting-room sofa, back at v 0
	_b(c, 0.0, w, 0.0, d, 0.0, 0.2, "woodDark")
	_b(c, 0.05, w - 0.05, 0.12, d, 0.2, 0.45, "rug")
	_b(c, 0.0, w, 0.0, 0.2, 0.2, h, "rug")
	_b(c, 0.0, 0.14, 0.0, d, 0.45, 0.65, "rug")
	_b(c, w - 0.14, w, 0.0, d, 0.45, 0.65, "rug")
	_col(c, 0.0, w, 0.0, d, h)

static func _toilet(c: Dictionary, w: float, d: float, h: float) -> void:  # porcelain pan on the floor, cistern high on the wall
	_b(c, 0.05, w - 0.05, 0.12, d, 0.0, h, "plaster")
	_b(c, 0.0, w, 0.0, 0.2, 0.0, 0.04, "concrete")
	_b(c, 0.04, w - 0.04, 0.0, 0.18, 1.05, 1.4, "plaster")  # cistern
	_b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.05, 0.09, 0.45, 1.05, "steel")  # flush pipe
	_col(c, 0.0, w, 0.0, d, h)

static func _sink(c: Dictionary, w: float, d: float, h: float) -> void:  # wall basin with one brass tap
	_b(c, 0.0, w, 0.0, d, h - 0.15, h, "plaster")
	_b(c, 0.05, w - 0.05, 0.04, d - 0.04, h - 0.01, h + 0.01, "alu")
	_b(c, w * 0.5 - 0.02, w * 0.5 + 0.02, 0.02, 0.06, h, h + 0.2, "brassDark")
	_b(c, w * 0.5 - 0.03, w * 0.5 + 0.03, 0.04, 0.16, h + 0.17, h + 0.2, "brassDark")
	_b(c, w * 0.5 - 0.03, w * 0.5 + 0.03, 0.05, 0.09, 0.0, h - 0.15, "steel")  # drain pipe
	_col(c, 0.0, w, 0.0, d, h)

static func _stall(c: Dictionary, w: float, d: float, h: float) -> void:  # a cubicle divider, off the floor
	_b(c, 0.0, w, 0.0, d, 0.15, h, "guardDark")
	_col(c, 0.0, w, 0.0, d, h)

# --- #789: first-aid cabinet ---------------------------------------------------------------------------------------

# White-enamel wall cabinet with a faded red cross, and a small shelf under it where the finds lie (data/depot6/loot.json:
# shelf top 1.02 m, 0.22 m deep, low enough that the spawner's look down from 0.3 m above starts under the cabinet). Visual only, no collider. Every face gets worn colours plus chips and rust streaks.
static func _medkit(c: Dictionary, w: float) -> void:
	_b(c, 0.0, w, 0.0, 0.13, 1.36, 1.84, "plaster")
	_b(c, 0.025, w - 0.025, 0.13, 0.142, 1.385, 1.815, "plaster")  # the door, a step proud of the frame
	var mid := w * 0.5
	_b(c, mid - 0.03, mid + 0.03, 0.142, 0.149, 1.56, 1.76, "rug")
	_b(c, mid - 0.1, mid + 0.1, 0.142, 0.15, 1.63, 1.69, "rug")
	for chip in [[mid - 0.09, 1.665, 0.035, 0.025], [mid - 0.005, 1.56, 0.03, 0.04]]:  # paint flaked off the cross
		_b(c, chip[0], chip[0] + chip[2], 0.15, 0.156, chip[1], chip[1] + chip[3], "plaster")
	for u in [0.0, w - 0.07]:  # rust where the enamel chipped at the corners
		_b(c, u, u + 0.07, 0.13, 0.137, 1.36, 1.382, "rust")
		_b(c, u, u + 0.018, 0.13, 0.137, 1.82, 1.84, "rust")
	_b(c, 0.05, 0.068, 0.142, 0.149, 1.39, 1.45, "rust")
	for y in [1.43, 1.73]:  # hinges and the hasp
		_b(c, 0.012, 0.035, 0.13, 0.15, y, y + 0.06, "steel")
	_b(c, w - 0.06, w - 0.035, 0.142, 0.165, 1.58, 1.63, "steel")
	_b(c, -0.05, w + 0.05, 0.0, 0.22, 1.0, 1.02, "plaster")  # the shelf with a rusty lip, hung from the cabinet on two straps
	_b(c, -0.05, w + 0.05, 0.22, 0.228, 0.995, 1.022, "rust")
	for u in [0.0, w - 0.02]:
		_b(c, u, u + 0.02, 0.0, 0.012, 0.93, 1.36, "steel")
		_b(c, u, u + 0.02, 0.012, 0.16, 0.98, 1.0, "steel")
