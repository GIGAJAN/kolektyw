# Furniture of the warehouse rooms of sklad2 (#1278) from the existing prop kinds: hall / yard kinds (interiors.json and yard.json
# "defs"), lockers, bench and card cabinet of the depot's strip, and the issue counter. Data: "props" of a room in store_inside.json.
class_name Depot6StoreProps
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const STRIP_KINDS := ["locker", "lbench", "kartoteka"]

# Returns the boxes of the colliders it added to the zone.
static func build(zone: Depot6Zone, room: Dictionary) -> Array[AABB]:
	var inter := GameData.load_data("depot6/interiors")
	var defs: Dictionary = (inter["defs"] as Dictionary).merged(GameData.load_data("depot6/yard")["defs"])
	var strip := GameData.load_data("depot6/strip")
	var mg := zone.merge
	var fl := float(room["floor"])
	var first := zone.boxes.size()
	var rng := RandomNumberGenerator.new()  # for the strip kinds: the same goods every raid
	rng.seed = hash(room["id"])
	mg.remap = (inter["ps1"] as Dictionary).merged(Depot6PropPhoto.cfg()["remap"], true)  # painted steel and wood as in the halls
	for p: Dictionary in room["props"]:
		var kind := String(p["k"])
		mg.prop_pt = Vector2(float(p["x"]), float(p["z"]))
		mg.prop_family = ""  # left over from the prop before
		mg.prop_seed = -1.0
		mg.prop_floor = fl
		if STRIP_KINDS.has(kind):
			_strip(zone, p, strip["kinds"][kind], fl, rng)
		elif kind == "counter":
			_counter(zone, p, fl)
		else:
			Depot6YardParts.make(zone, p, defs, fl)
	mg.prop_pt = Vector2(INF, INF)
	mg.prop_family = ""
	mg.prop_seed = -1.0
	mg.prop_floor = INF
	mg.remap = {}
	var out: Array[AABB] = []
	for b: Array in zone.boxes.slice(first):
		out.append(AABB((b[0] as Vector3) - (b[1] as Vector3) * 0.5, b[1]))
	return out

# The strip's pieces are laid out from their back left corner; here x, z is the middle like everywhere else.
static func _strip(zone: Depot6Zone, p: Dictionary, k: Dictionary, fl: float, rng: RandomNumberGenerator) -> void:
	var vv: Vector2 = Depot6AnnexProps.FACES[p["face"]]
	var uv := Vector2(vv.y, -vv.x)
	var w := float(p.get("w", k["w"]))
	var d := float(p.get("d", k["d"]))
	var c := {"z": zone, "o": Vector2(float(p["x"]), float(p["z"])) - uv * w * 0.5 - vv * d * 0.5, "uv": uv, "vv": vv, "fy": fl, "cols": []}
	Depot6StripParts.make(c, String(p["k"]), p, k, rng)

# The issue counter of the material store (lada wydawcza): boards, a worn top and a grille with a hatch over it. The grille is
# seen through and has no box of its own.
static func _counter(zone: Depot6Zone, p: Dictionary, fl: float) -> void:
	var hl := float(p["l"]) / 2.0
	var hd := float(p["d"]) / 2.0
	Depot6HallParts.ab(zone, p, -hl, hl, -hd, hd, fl, fl + 0.9, "WOOD_DARK")
	Depot6HallParts.ab(zone, p, -hl - 0.03, hl + 0.03, -hd - 0.05, hd + 0.05, fl + 0.9, fl + 0.96, "WOOD")
	var bars := int(hl * 2.0 / 0.16)
	for i in bars + 1:
		var a := -hl + hl * 2.0 * float(i) / float(bars)
		var low := 1.35 if absf(a) < 0.35 else 0.96  # the hatch
		Depot6HallParts.ab(zone, p, a - 0.012, a + 0.012, -0.012, 0.012, fl + low, fl + 2.2, "STEEL_DARK")
	for y: float in [1.35, 2.2]:
		Depot6HallParts.ab(zone, p, -hl, hl, -0.025, 0.025, fl + y - 0.02, fl + y + 0.02, "STEEL_DARK")
	Depot6HallParts.solid(zone, p, -hl, hl, -hd, hd, fl, fl + 0.96)
