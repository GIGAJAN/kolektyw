# Depot 6 hall cells (DEPOT6_BUILD.md 3.3). The shell of the hall complex is always drawn with its zone; the INTERIOR of a
# cell (floor now, machines later) is a Node3D that is shown only while the player is inside the cell or within
# openRange of one of its doors/gates (foundry: also see-through windows). Colliders of an interior stay on when it is hidden (only drawing is switched).
# Port of the JS cells6.js (PR #377). update() is cheap but the builder calls it only a few times per second.
class_name Depot6Cells
extends RefCounted

var cells: Array = []  # [{ id, rect: Rect2, interior: Node3D, openings: [Vector2], zone: Depot6Zone }]
var open_range := 12.0

# Is this door in one of the rect's four walls?
static func _on_boundary(d: Dictionary, r: Dictionary) -> bool:
	if d["axis"] == "z":
		return (absf(d["c"] - r["x0"]) < 0.05 or absf(d["c"] - r["x1"]) < 0.05) and d["z"] >= r["z0"] - 0.02 and d["z"] <= r["z1"] + 0.02
	return (absf(d["c"] - r["z0"]) < 0.05 or absf(d["c"] - r["z1"]) < 0.05) and d["x"] >= r["x0"] - 0.02 and d["x"] <= r["x1"] + 0.02

# The zaplecze rooms: thin walls between the rooms and along the corridor row line, with the BACK.doors gaps.
static func _partitions(zone: Depot6Zone, back: Dictionary, cfg: Dictionary) -> void:
	var t := float(cfg["innerT"])
	var h := float(cfg["innerH"])
	var rooms: Array = back["rooms"]
	var row := float(back["row"])
	var xs := {}
	for rm in rooms:
		xs[float(rm[0])] = true
		xs[float(rm[1])] = true
	var first := float(rooms[0][0])
	var last := float(rooms[-1][1])
	for x in xs:
		if x > first and x < last:
			zone.wall("z", float(back["z0"]) + float(cfg["wallT"]) / 2.0, row, x - t / 2.0, x + t / 2.0, h, "silicate")
	for rm in rooms:  # a numbered room has a wall towards the corridor; a passage stays open
		if rm.size() < 3 or rm[2] == null or String(rm[2]) == "":
			continue
		var a := float(rm[0])
		var b := float(rm[1])
		var gaps := []
		for d in back["doors"]:
			if is_equal_approx(float(d[1]), row) and is_equal_approx(float(d[3]), row) and d[0] >= a - 0.01 and d[2] <= b + 0.01:
				gaps.append({"a": float(d[0]), "b": float(d[2]), "top": float(cfg["door"]["top"])})
		gaps.sort_custom(func(p, q): return p["a"] < q["a"])
		zone.wall("x", a - t / 2.0, b + t / 2.0, row - t / 2.0, row + t / 2.0, h, "silicate", gaps)

# One call for tests and simple callers: zones first, nodes straight after.
func build(parent: Node3D, rects_by_id: Dictionary, doors: Array, back: Dictionary, cfg: Dictionary) -> void:
	build_zones(rects_by_id, doors, back, cfg)
	finish(parent)

# The interior zone of a cell (tracks and wagons that stand inside a hall are added to it before finish()).
# Zone of a cell, by the cell id or by a building in it (a track host such as "halaLok" lives in cell "hale").
func zone_of(id: String) -> Variant:
	var c: Variant = get_cell(id)
	if c == null:
		c = cell_of_member(id)
	return c["zone"] if c != null else null

func cell_of_member(id: String) -> Variant:
	for c in cells:
		if (c["members"] as Array).has(id):
			return c
	return null

static func _bounds(rs: Array) -> Rect2:
	var q := Rect2()
	for i in rs.size():
		var r: Rect2 = Rect2(rs[i]["x0"], rs[i]["z0"], rs[i]["x1"] - rs[i]["x0"], rs[i]["z1"] - rs[i]["z0"])
		q = r if i == 0 else q.merge(r)
	return q

# One piece of the floor of the hall `area`. Its edge stops LIP short of the outer face of the walls: in the same plane the two flicker
# along the foot of the building. Where another building touches, the floor still reaches the line, or a slit would show in the doorway.
const LIP := 0.02

static func _slab(zone: Depot6Zone, p: Rect2, area: Rect2, others: Array, h: float, colour: String, holes: Array) -> void:
	var lo := p.position
	var hi := p.end
	var bits: Array[Rect2] = []  # the strips along the part of a side where a neighbour stands
	for ax in 2:
		var al := 1 - ax
		for top: bool in [false, true]:
			var c := p.end[ax] if top else p.position[ax]
			if absf(c - (area.end[ax] if top else area.position[ax])) > 0.001:
				continue
			var spans := []
			var length := 0.0
			for o: Rect2 in others:
				var a := maxf(p.position[al], o.position[al])
				var b := minf(p.end[al], o.end[al])
				if absf((o.position[ax] if top else o.end[ax]) - c) < 0.01 and b - a > 0.01:
					spans.append(Vector2(a, b))
					length += b - a
			if length > p.size[al] - 0.01:
				continue
			if top:
				hi[ax] = c - LIP
			else:
				lo[ax] = c + LIP
			for q: Vector2 in spans:
				var from := Vector2.ZERO
				var size := Vector2.ZERO
				from[ax] = c - LIP if top else c
				from[al] = q.x
				size[ax] = LIP
				size[al] = q.y - q.x
				bits.append(Rect2(from, size))
	for i in bits.size():  # a strip that runs to a corner of the building stops short there too
		var q := bits[i]
		var al := 1 if q.size.x < q.size.y else 0
		var from := maxf(q.position[al], lo[al])
		q.size[al] = minf(q.end[al], hi[al]) - from
		q.position[al] = from
		bits[i] = q
	bits.push_front(Rect2(lo, hi - lo))
	for b in bits:
		zone.box_cut(b.position.x, b.end.x, 0.0, h, b.position.y, b.end.y, colour, holes, false)

# Step 1: the zones with floors (and partitions). Nodes do not exist yet, so more can be added to the zones.
# rects_by_id: id -> [wall rectangles]; doors: normalised door list.
# floor_holes: pits and stairs down cut out of the hall floor; ceiling_holes: stairs up through the back rooms' ceiling.
# cellar_holes: those of floor_holes that cut only the floor they lie in, not a seam through every hall in line with them (#945).
func build_zones(rects_by_id: Dictionary, doors: Array, back: Dictionary, cfg: Dictionary, floor_holes: Array = [], ceiling_holes: Array = [], cellar_holes: Array = []) -> void:
	open_range = float(cfg["openRange"])
	var all := []
	for id in rects_by_id:
		all.append_array(rects_by_id[id])
	for id in cfg["cells"]:
		var rs := []
		var floor_of := []  # floor material per rectangle (cfg cellFloor by member, default concrete)
		var vary := []  # per rectangle: cfg hallFloor entry (bays with wear steps, #466) or null
		for m in cfg["cells"][id]:
			rs.append_array(rects_by_id.get(m, []))
			for _r in rects_by_id.get(m, []):
				floor_of.append(String(cfg.get("cellFloor", {}).get(m, "concrete")))
				vary.append(cfg.get("hallFloor", {}).get(m))
		if rs.is_empty():
			push_warning("depot6: cell %s has no rectangles" % id)
			continue
		var x0 := INF
		var x1 := -INF
		var z0 := INF
		var z1 := -INF
		for r in rs:
			x0 = minf(x0, r["x0"])
			x1 = maxf(x1, r["x1"])
			z0 = minf(z0, r["z0"])
			z1 = maxf(z1, r["z1"])
		var zone := Depot6Zone.new("cell_" + String(id), cfg, 0.0)
		for ri in rs.size():  # walls stand inside the rect; the floor covers it all
			var r: Dictionary = rs[ri]
			var area := Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
			var others := []
			for o in all:
				if o != r:
					others.append(Rect2(o["x0"], o["z0"], o["x1"] - o["x0"], o["z1"] - o["z0"]))
			var holes := floor_holes.filter(func(q: Rect2) -> bool: return not cellar_holes.has(q) or q.intersects(area))
			if vary[ri] != null:
				for pc in Depot6Floor.pieces(r, vary[ri]):
					_slab(zone, Rect2(pc[0], pc[2], pc[1] - pc[0], pc[3] - pc[2]), area, others, float(cfg["floorH"]), pc[4], holes)
			else:
				_slab(zone, area, area, others, float(cfg["floorH"]), floor_of[ri], holes)
		if (cfg["cells"][id] as Array).has("zaplecze"):
			_partitions(zone, back, cfg)
			var wt := float(cfg["wallT"])  # ceiling of the rooms = floor of the antresola (top at innerH, walkable, stage 5)
			var ih := float(cfg["innerH"])
			var q: Rect2 = _bounds(rects_by_id.get("zaplecze", []))
			zone.box_cut(q.position.x + wt, q.end.x - wt, ih - float(cfg["roofFlatT"]), ih, q.position.y + wt, q.end.y - wt, "concrete", ceiling_holes)
			Depot6BackSkin.rooms(zone)  # the halls' photo plaster and concrete on all of it (#897)
		var openings := []
		var seen := {}
		for d in doors:
			var on := false
			for r in rs:
				on = on or _on_boundary(d, r)
			if not on:
				continue
			var k := "%.2f,%.2f" % [d["x"], d["z"]]
			if not seen.has(k):
				seen[k] = true
				openings.append(Vector2(d["x"], d["z"]))
		for o: Array in (cfg["cellOpenings"] as Dictionary).get(id, []):
			openings.append(Vector2(o[0], o[1]))
		for m: String in cfg["cells"][id]:
			openings.append_array(Depot6FoundryGlass.openings(m))  # you look into the hall through these windows
		cells.append({"id": id, "rect": Rect2(x0, z0, x1 - x0, z1 - z0), "interior": null, "openings": openings, "zone": zone, "members": cfg["cells"][id],
			"range": float((cfg["cellRange"] as Dictionary).get(id, open_range))})

# Step 2: meshes and colliders become nodes under `parent`, hidden at first (update() shows them).
func finish(parent: Node3D) -> void:
	for c in cells:
		var zone: Depot6Zone = c["zone"]
		var node := zone.finish(parent, 0.0, 0.0, not (zone.cfg["streaming"]["noShadow"] as Array).has(zone.zone_name))
		node.visible = false
		c["interior"] = node
	Depot6WarehouseWalls.dress(parent)  # photo brick on the finished goods shed (#714); here because the walls' table is complete now
	MoonPatches.build(self, parent)  # moonlight through the skylights and windows of the wagon hall (#581)

func is_on(c: Dictionary, px: float, pz: float) -> bool:
	if (c["rect"] as Rect2).has_point(Vector2(px, pz)):
		return true
	for o in c["openings"]:
		if Vector2(px, pz).distance_to(o) < float(c["range"]):
			return true
	return false

# Switch every interior on/off for a player at (px, pz).
func update(px: float, pz: float) -> void:
	for c in cells:
		(c["interior"] as Node3D).visible = is_on(c, px, pz)

func get_cell(id: String) -> Variant:
	for c in cells:
		if c["id"] == id:
			return c
	return null
