# Which floor is under a point of depot 6 (#323): the floor of the map is one slab, so the stones thrown to lure guards ask this
# node. Read from the map data: rails (metal), the ballast strip or the concrete bed (gravel / concrete), roads, paths and ground
# areas (areas.json), buildings (concrete), the rest is grass. Numbers and names: data/throwing.json DEPOT6_SURFACE.
# In the group "surface_map": Throwing.surface_of_hit() asks every node of that group `surface_at(Vector3) -> String`.
class_name Depot6Surface
extends Node

const GameData := preload("res://scripts/game_data.gd")

var _cfg: Dictionary
var _shell: Dictionary
var _tracks: Array = []      # [{pts: PackedVector2Array, bed: bool}]
var _areas: Array = []       # [{rect: Rect2, surface: String}]
var _roads: Array = []       # [{pts: PackedVector2Array, half: float}] or a rect
var _paths: Array = []
var _buildings: Array = []   # Rect2

func _ready() -> void:
	add_to_group("surface_map")
	_cfg = GameData.load_data("throwing")["DEPOT6_SURFACE"] as Dictionary
	_shell = (GameData.load_data("depot6/shells")["tracks"]) as Dictionary
	var trk := GameData.load_data("depot6/tracks")
	for tr in trk["TRACKS"]:
		_tracks.append({"pts": Depot6Tracks.vec_pts(tr["pts"]), "bed": tr.get("host") != null})
	var areas := GameData.load_data("depot6/areas")
	var by_kind := _cfg["area"] as Dictionary
	for a in areas["AREAS"]:
		if by_kind.has(a["kind"]):
			_areas.append({"rect": _rect(a["rect"]), "surface": String(by_kind[a["kind"]])})
	for rd in areas["ROADS"]:
		if rd.has("rect"):
			_areas.append({"rect": _rect(rd["rect"]), "surface": String(_cfg["road"])})
		else:
			_roads.append({"pts": _pts(rd["pts"]), "half": float(rd["w"]) * 0.5})
	for p in areas["PATHS"]:
		_paths.append({"pts": _pts(p["pts"]), "half": float(p["w"]) * 0.5})
	for it in GameData.load_data("depot6/buildings")["ITEMS"]:
		if String(it["kind"]) in ["hall", "new", "oldObj", "old", "dock", "platform"]:
			_buildings.append(_rect(it["rect"]))

static func _rect(r: Dictionary) -> Rect2:
	return Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"]))

static func _pts(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in a:
		out.append(Vector2(float(p[0]), float(p[1])))
	return out

## The floor name (a stealth.json SURFACES key) at world point `p`.
func surface_at(p: Vector3) -> String:
	var deep := Depot6Relief.water(p.x, p.z)
	if deep > 0.0 and p.y < Depot6Relief.at(p.x, p.z) + 0.3:  # wading, not on the jetty over it (#1155)
		return "water" if deep > 0.15 else "puddle"
	if p.y - Depot6Relief.at(p.x, p.z) > float(_cfg["upstairsHeight"]):
		return String(_cfg["upstairs"])   # a slab, a deck, a stair: indoors
	var q := Vector2(p.x, p.z)
	var half_gauge := float(_shell["gauge"]) * 0.5
	var reach := float(_cfg["railReach"])
	var on_strip := ""
	for t in _tracks:
		var d := _dist(q, t["pts"])
		if absf(d - half_gauge) <= reach:
			return String(_cfg["rail"])
		var w := float(_shell["bedW"]) if t["bed"] else float(_shell["ballastW"])
		if d <= w * 0.5:
			on_strip = String(_cfg["bed"] if t["bed"] else _cfg["ballast"])
	if on_strip != "":
		return on_strip
	for b in _buildings:
		if (b as Rect2).has_point(q):
			return String(_cfg["building"])
	var from_map := _from_map(q)
	if from_map != "":
		return from_map
	for pa in _paths:
		if _dist(q, pa["pts"]) <= float(pa["half"]):
			return String(_cfg["path"])
	for rd in _roads:
		if _dist(q, rd["pts"]) <= float(rd["half"]):
			return String(_cfg["road"])
	var found := String(_cfg["base"])
	for a in _areas:   # later areas sit on top of earlier ones
		if (a["rect"] as Rect2).has_point(q):
			found = String(a["surface"])
	return found

# The floor the ground map shows at q ("" without a map or a kind): what you see is what you hear.
func _from_map(q: Vector2) -> String:
	if not Depot6GroundMap.on:
		return ""
	var gm: Dictionary = _cfg["groundMap"]
	for kind in gm["order"]:
		if Depot6GroundMap.sample(kind, q.x, q.y) > float(gm["threshold"]):
			return String(gm["surface"][kind])
	return ""

# Shortest distance from `q` to a polyline.
static func _dist(q: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var ab := pts[i] - a
		var l2 := ab.length_squared()
		var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-9 else 0.0
		best = minf(best, q.distance_to(a + ab * t))
	return best
