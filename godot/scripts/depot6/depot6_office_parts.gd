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
		"medkit": _medkit(c, p, w, d, h)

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
	for su in [-0.18, 0.18]:  # four steel legs, the back pair goes on up as the posts of the backrest
		_b(c, uc + su - 0.015, uc + su + 0.015, vc + sit * 0.18 - 0.015, vc + sit * 0.18 + 0.015, 0.0, 0.42, "steel")
		_b(c, uc + su - 0.015, uc + su + 0.015, vc - sit * 0.225 - 0.015, vc - sit * 0.225 + 0.015, 0.0, 0.9, "steel")
	_b(c, uc - 0.21, uc + 0.21, vc - 0.21, vc + 0.21, 0.42, 0.47, "wood")
	var b0 := vc - sit * 0.195
	_b(c, uc - 0.2, uc + 0.2, b0 - 0.015, b0 + 0.015, 0.64, 0.9, "wood")

# --- kinds --------------------------------------------------------------------------------------------------------

# Where a telephone really got drawn, for the ringing ones (#1150, depot6_phones.gd): {pos, floor, zone}. Cleared by
# Depot6OfficeProps.place before it furnishes, so it holds this depot's desks only.
static var phones: Array = []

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
		var r := _rect(c, 0.28, 0.52, 0.35, 0.53)
		phones.append({"pos": Vector3((r[0] + r[1]) * 0.5, float(c["fy"]) + h + 0.07, (r[2] + r[3]) * 0.5),
				"floor": float(c["fy"]), "zone": (c["z"] as Depot6Zone).zone_name})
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
	var rects := [[0.15, 0.9, 1.9, 2.25, "yellow"], [1.05, 1.5, 1.6, 2.25, "flat:LOCO_GREEN"], [1.65, 2.05, 1.9, 2.25, "flat:OXIDE_RED"],
		[0.15, 0.6, 1.35, 1.75, "brickLight"], [0.75, 1.3, 1.3, 1.5, "guard"], [1.45, 2.05, 1.3, 1.7, "flat:LOCO_GREEN"]]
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

# Its own sheet (tools/bake_med_cabinet.gd): every face has its own place in it, nothing tiles. Two looks, one above the other,
# so the two cabinets are not worn the same. Places in pixels: [x, y, width m, height m].
const MED_PX := 192.0  # sheet pixels per metre
const MED_SHEET := Vector2(256, 512)
const MED_LOOK_Y := 256.0
const MED := {"door": [2, 2, 0.4, 0.48], "doorBack": [84, 2, 0.4, 0.48], "back": [166, 2, 0.4, 0.5],
	"sideL": [2, 102, 0.16, 0.5], "sideR": [34, 102, 0.16, 0.5], "inL": [66, 102, 0.16, 0.5], "inR": [98, 102, 0.16, 0.5],
	"top": [132, 102, 0.4, 0.16], "under": [132, 135, 0.4, 0.16], "roof": [132, 168, 0.4, 0.16], "shelf": [132, 201, 0.4, 0.16],
	"steel": [2, 204, 0.5, 0.05], "glass": [2, 218, 0.3, 0.1]}

# A small sheet-metal wall cabinet, enamel gone yellow-grey. The door hangs ajar on its lower hinge; its glass (the lower part)
# is gone but for two shards, so the finds on the cabinet's floor are seen and reached (loot.json: the floor is 1.165 m up).
# One open space inside: the loot test looks down from 0.3 m above a find. Look only, no collider.
# p: look 0/1 (which wear), open and sag (door, degrees), tilt (the whole cabinet on its nail, degrees).
static func _medkit(c: Dictionary, p: Dictionary, w: float, d: float, top: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var look := int(p.get("look", 0))
	var h := 0.5
	var t := 0.014
	var hang := Transform3D(Basis(Vector3.BACK, deg_to_rad(float(p.get("tilt", 1.0)))), Vector3(w * 0.5, top - h, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5, 0.0, 0.0))
	# The case (its back stands clear of the oil-paint panel, which is proud of the wall). Each face: corner, its two edges (their cross product looks out of the face), place in the sheet, offset there.
	_med(st, hang, look, "back", Vector3(0, 0, 0.022), Vector3(w, 0, 0), Vector3(0, h, 0))
	_med(st, hang, look, "sideL", Vector3.ZERO, Vector3(0, 0, d), Vector3(0, h, 0))
	_med(st, hang, look, "sideR", Vector3(w, 0, d), Vector3(0, 0, -d), Vector3(0, h, 0))
	_med(st, hang, look, "inL", Vector3(t, 0, d), Vector3(0, 0, -d), Vector3(0, h, 0))
	_med(st, hang, look, "inR", Vector3(w - t, 0, 0), Vector3(0, 0, d), Vector3(0, h, 0))
	_med(st, hang, look, "top", Vector3(0, h, d), Vector3(w, 0, 0), Vector3(0, 0, -d))
	_med(st, hang, look, "under", Vector3.ZERO, Vector3(w, 0, 0), Vector3(0, 0, d))
	_med(st, hang, look, "roof", Vector3(0, h - t, 0), Vector3(w, 0, 0), Vector3(0, 0, d))
	_med(st, hang, look, "shelf", Vector3(0, t, d), Vector3(w, 0, 0), Vector3(0, 0, -d))
	for r in [[0.0, 0.0, t, h], [w - t, 0.0, t, h], [t, 0.0, w - 2.0 * t, t], [t, h - t, w - 2.0 * t, t]]:  # the rim
		_med(st, hang, look, "door", Vector3(r[0], r[1], d), Vector3(r[2], 0, 0), Vector3(0, r[3], 0), Vector2(r[0], minf(r[1], 0.466)))
	# The door, hinged on the left; its frame round the empty pane, the tin panel with the cross above.
	var dh := 0.48
	var door := hang * Transform3D(Basis(Vector3.UP, -deg_to_rad(float(p.get("open", 25.0)))) * Basis(Vector3.BACK, -deg_to_rad(float(p.get("sag", 2.0)))), Vector3(0.004, 0.01, d + 0.006))
	for r in [[0.0, 0.2, w, dh - 0.2], [0.0, 0.0, 0.032, 0.2], [w - 0.032, 0.0, 0.032, 0.2], [0.032, 0.0, w - 0.064, 0.03]]:
		_med(st, door, look, "door", Vector3(r[0], r[1], 0.012), Vector3(r[2], 0, 0), Vector3(0, r[3], 0), Vector2(r[0], r[1]))
		_med(st, door, look, "doorBack", Vector3(r[0] + r[2], r[1], 0.0), Vector3(-r[2], 0, 0), Vector3(0, r[3], 0), Vector2(w - r[0] - r[2], r[1]))
	for e in [[Vector3.ZERO, Vector3(0, 0, 0.012), Vector3(0, dh, 0)], [Vector3(w, 0, 0.012), Vector3(0, 0, -0.012), Vector3(0, dh, 0)],
			[Vector3(0, dh, 0.012), Vector3(w, 0, 0), Vector3(0, 0, -0.012)], [Vector3.ZERO, Vector3(w, 0, 0), Vector3(0, 0, 0.012)],
			[Vector3(0.032, 0.03, 0.012), Vector3(w - 0.064, 0, 0), Vector3(0, 0, -0.012)], [Vector3(0.032, 0.03, 0.012), Vector3(0, 0, -0.012), Vector3(0, 0.17, 0)],
			[Vector3(w - 0.032, 0.03, 0.0), Vector3(0, 0, 0.012), Vector3(0, 0.17, 0)]]:  # bare rusty edges of the tin
		_med(st, door, look, "steel", e[0], e[1], e[2])
	for sh in [[Vector3(0.032, 0.03, 0.006), Vector3(0.07, 0, 0), Vector3(0, 0.055, 0)], [Vector3(w - 0.032, 0.2, 0.006), Vector3(-0.05, 0, 0), Vector3(0, -0.075, 0)]]:  # shards left in the putty
		for back in [false, true]:
			var q := [sh[0], sh[0] + sh[2], sh[0] + sh[1]] if not back else [sh[0], sh[0] + sh[1], sh[0] + sh[2]]
			for v: Vector3 in q:
				st.set_normal(door.basis * (Vector3.FORWARD if back else Vector3.BACK))
				st.set_uv(_med_uv(look, "glass", Vector2(absf(v.x - sh[0].x), absf(v.y - sh[0].y))))
				st.add_vertex(door * v)
	_med_box(st, hang, look, Vector3(-0.007, 0.07, d - 0.012), Vector3(0.014, 0.06, 0.026))  # the hinge that still holds
	_med_box(st, hang, look, Vector3(-0.007, 0.395, d - 0.012), Vector3(0.014, 0.024, 0.02))  # half of the one that broke
	_med_box(st, door, look, Vector3(w - 0.03, 0.235, 0.012), Vector3(0.014, 0.05, 0.016))  # the pull
	var mesh := st.commit()
	mesh.surface_set_material(0, load("res://materials/depot6_props/med_cabinet.tres"))
	var o: Vector2 = c["o"]
	var vv: Vector2 = c["vv"]
	(c["z"] as Depot6Zone).custom_meshes.append({"mesh": mesh, "pos": Vector3(o.x, float(c["fy"]), o.y), "yaw": atan2(vv.x, vv.y),
		"radius": top + w, "tris": mesh.surface_get_array_len(0) / 3, "name": "MedCabinet_%d_%d" % [roundi(o.x), roundi(o.y)]})

static func _med_uv(look: int, part: String, at: Vector2) -> Vector2:  # `at`: metres from the lower left corner of the part
	var m: Array = MED[part]
	return Vector2(float(m[0]) + at.x * MED_PX, float(m[1]) + look * MED_LOOK_Y + (float(m[3]) - at.y) * MED_PX) / MED_SHEET

# One flat face a, a + e1, a + e1 + e2, a + e2, seen from the side where that runs anticlockwise.
static func _med(st: SurfaceTool, xf: Transform3D, look: int, part: String, a: Vector3, e1: Vector3, e2: Vector3, off := Vector2.ZERO) -> void:
	var n := (xf.basis * e1.cross(e2)).normalized()
	var s := Vector2(e1.length(), e2.length())
	var turned := part == "steel" and s.y > s.x  # the strip of bare steel lies along x
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := k * s
		st.set_normal(n)
		st.set_uv(_med_uv(look, part, off + (Vector2(at.y, at.x) if turned else at)))
		st.add_vertex(xf * (a + e1 * k.x + e2 * k.y))

static func _med_box(st: SurfaceTool, xf: Transform3D, look: int, a: Vector3, s: Vector3) -> void:
	var x := Vector3(s.x, 0, 0)
	var y := Vector3(0, s.y, 0)
	var z := Vector3(0, 0, s.z)
	for f in [[a + z, x, y], [a, z, y], [a + x + z, -z, y], [a + y + z, x, -z], [a, x, z]]:
		_med(st, xf, look, "steel", f[0], f[1], f[2])
