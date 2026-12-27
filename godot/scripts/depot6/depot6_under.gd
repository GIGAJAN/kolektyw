# The corridors under the works (#1164): from the old tunnel under the halls to the warehouse, the office cellar and the foot of the
# annex stairs. Numbers: data/depot6/works_tunnel.json (how to read it: its _comment). Test: test/depot6_under_test.gd.
# The old tunnel, pits and cellars stay in depot6_levels.gd; they only get an opening where these corridors join them.
class_name Depot6Under
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const WALL := "js:js_concrete_wall"
const SLAB := "darkConcrete"

static func data() -> Dictionary:
	return GameData.load_data("depot6/works_tunnel")

static func r2(r: Array) -> Rect2:
	return Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2])

static func rects(key: String) -> Array:
	return (data()[key] as Array).map(func(e: Dictionary) -> Rect2: return r2(e["rect"]))

# Free space of every corridor, room and niche.
static func space() -> Array:
	return rects("rooms") + rects("niches")

# The ground taken out for it. It is closed again by the ceiling slab (which wears the ground on top) except over the stairs.
static func ground_holes() -> Array:
	var t := float(data()["wallT"])
	return space().map(func(r: Rect2) -> Rect2: return r.grow(t)) + rects("open")

# Doorways into an old dug-out room (levels.json UNDER) of this id.
static func joins_of(id: String) -> Array:
	return (data()["joins"] as Array).filter(func(j: Dictionary) -> bool: return j["old"] == id).map(func(j: Dictionary) -> Rect2: return r2(j["rect"]))

static func build(parent: Node3D, z: Depot6Zone, old: Array, cfg: Dictionary) -> Dictionary:
	var d := data()
	var t := float(d["wallT"])
	var st := float(d["slabT"])
	var depth := float(d["depth"])
	var free := space()
	var open := rects("open")
	var ways: Array = free + open + rects("joins")
	var walls := []   # what already stands, so two rooms side by side do not draw one wall twice
	var floors := []
	var lids := old.duplicate()
	for r: Rect2 in free:
		z.box_cut(r.position.x, r.end.x, -depth - st, -depth, r.position.y, r.end.y, SLAB, floors)
		floors.append(r)
		var g := r.grow(t)
		for s: Rect2 in [Rect2(g.position, Vector2(g.size.x, t)), Rect2(g.position.x, r.end.y, g.size.x, t), Rect2(g.position.x, r.position.y, t, r.size.y), Rect2(r.end.x, r.position.y, t, r.size.y)]:
			z.box_cut(s.position.x, s.end.x, -depth - st, -st, s.position.y, s.end.y, WALL, ways + walls)
			walls.append(s)
		z.box_cut(g.position.x, g.end.x, -st, -st + 0.05, g.position.y, g.end.y, SLAB, lids + open, false)
		z.box_cut(g.position.x, g.end.x, -st + 0.05, 0.0, g.position.y, g.end.y, Depot6Ground.GROUND, lids + open, false)
		z.box_cut(g.position.x, g.end.x, -st, 0.0, g.position.y, g.end.y, "", lids + open)
		lids.append(g)
	for r: Rect2 in open:  # the edge of the slab round a hole
		z.box_cut(r.position.x - 0.01, r.end.x + 0.01, -st, -0.01, r.position.y - 0.01, r.end.y + 0.01, SLAB, [r], false)
	for l: Dictionary in d["lintels"]:
		var r := r2(l["rect"])
		z.box(r.position.x, r.end.x, float(l["y"]), -st, r.position.y, r.end.y, WALL)
	var info := {"stairs": [], "shut": []}
	for s: Dictionary in d["stairs"]:
		info["stairs"].append(Depot6Levels._stairs(z, s["id"], r2(s["rect"]), s["up"], -depth, 0.0, true, cfg["levels"]))
	for q: Dictionary in d["rails"]:
		Depot6Works._rail(z, q, Depot6Works.data())
	var holder := Node3D.new()
	holder.name = "UnderLocked"
	parent.add_child(holder)
	for q: Dictionary in d["shut"]:
		var door := SwingDoor.new()
		door.name = "Shut_" + String(q["id"])
		door.setup(q["axis"], q["a"], q["b"], q["c"], -depth, float(d["shutTop"]), q["kind"], false, float(GameData.load_data("doors")["DOORS"]["drawIndoor"]))
		holder.add_child(door)
		door.interactable.prompt_text = String(Depot6Works.data()["lockText"])
		info["shut"].append(door)
	return info
