# Depot 6 wagon graveyard (#558): the old rolling-stock yard is overgrown, not paved. Dead grass, thorny bushes and tall weeds as crossed
# see-through cards cut out of photos (#713), one mesh per cell, the same material as the groves (depot6_trees.gd). No colliders:
# you wade through it. Nothing grows inside a wagon, the loco skeleton or a wheelset / sleeper stack; between the rails it is
# lower and sparser. Every number is in shells.json "graveyardGrowth".
class_name Depot6GraveyardGrowth
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
static var _trk: Array = []

static func build(zone: Depot6Zone, areas: Dictionary, gy: Dictionary, cfg: Dictionary) -> Dictionary:
	var g: Dictionary = cfg["graveyardGrowth"]
	var rc := Rect2()
	for a in areas["AREAS"]:
		if a["kind"] == "cemetery":
			var q: Dictionary = a["rect"]
			rc = Rect2(float(q["x0"]), float(q["z0"]), float(q["x1"]) - float(q["x0"]), float(q["z1"]) - float(q["z0"]))
	if rc.size == Vector2.ZERO:
		return {}
	var out := generate(rc, gy, g, Depot6WildPlots.blocked(areas))
	var wild := Depot6WildPlots.grow(out["cards"], areas, gy, g)  # it goes on over the old allotments, thinner and thinner (#1147)
	var cell := float(g["cell"])
	var tris := 0
	var meshes := 0
	for key in out["cards"]:
		var m := (out["cards"][key] as Depot6Trees.Batch).mesh()
		if m.is_empty():
			continue
		m["shadow"] = false  # thousands of thin blades: no shadow pass, hardly visible at night anyway
		zone.custom_meshes.append(m)
		tris += int(m["tris"])
		meshes += 1
	return {"tufts": out["tufts"], "bushes": out["bushes"], "weeds": out["weeds"], "meshes": meshes, "tris": tris, "cell": cell, "tuft_list": out["tuft_list"], "wild": wild}

# Plans and grows everything: {cards: {key: Batch}, tufts: n, bushes: n, tuft_list: [[x, z]]}.
# clear.call(x, z, margin) = nothing may stand there (a path, a dead crane). Such a plant is grown and thrown away, so all the others stay where they were.
static func generate(rc: Rect2, gy: Dictionary, g: Dictionary, clear := Callable()) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var solids := _solids(gy, g)
	var cards := {}
	var away := {}
	var shut := func(x: float, z: float, by: float) -> bool: return clear.is_valid() and clear.call(x, z, by)
	var cell := float(g["cell"])
	var t: Dictionary = g["tufts"]
	var tufts := 0
	var tuft_list: Array = []
	var tries := 0
	while tufts < int(t["count"]) and tries < int(t["count"]) * 6:
		tries += 1
		var x := rc.position.x + r.randf() * rc.size.x
		var z := rc.position.y + r.randf() * rc.size.y
		if _blocked(solids, x, z, float(t["margin"])):
			continue
		var scale := 1.0
		if _between_rails(gy, x, z, float(t["railHalf"])):
			if r.randf() > float(t["railChance"]):
				continue
			scale = float(t["railScale"])
		var h := lerpf(float(t["h"][0]), float(t["h"][1]), r.randf()) * scale
		var gone: bool = shut.call(x, z, 0.3)
		_tuft(_cards(away if gone else cards, x, z, cell), x, z, h, r.randf() < float(t["dry"]), int(t["blades"][0]) + int(r.randf() * (int(t["blades"][1]) - int(t["blades"][0]) + 1)), r)
		if not gone:
			tuft_list.append([x, z])
		tufts += 1
	var bu: Dictionary = g["bushes"]
	var bushes := 0
	var bush_list: Array = []
	tries = 0
	while bushes < int(bu["count"]) and tries < int(bu["count"]) * 20:
		tries += 1
		var bx := rc.position.x + r.randf() * rc.size.x
		var bz := rc.position.y + r.randf() * rc.size.y
		var size := _bush_size(bu, r)  # [width, height]: drawn first, so a big bush keeps a bigger distance
		var half := size.x * 0.5
		if _blocked(solids, bx, bz, half + float(bu["margin"])) or _near_track(gy, bz, bx, half + float(bu["trackClear"])):
			continue
		var gone: bool = shut.call(bx, bz, half)
		_bush(_cards(away if gone else cards, bx, bz, cell), bx, bz, size, bu, r)
		if not gone:
			bush_list.append([bx, bz, size.x, size.y])
		bushes += 1
	var wd: Dictionary = g["weeds"]
	var weed_list: Array = []
	var wn := 0
	tries = 0
	while wn < int(wd["count"]) and tries < 1200:
		tries += 1
		var tr: Array = _tracks()[tries % 3]
		var wx := float(tr[1]) + 1.0 + r.randf() * (rc.end.x - float(tr[1]) - 1.0)
		var wz := float(tr[0]) + (r.randf() - 0.5) * (float(wd["narrow"]) if r.randf() < 0.5 else float(wd["wide"]))
		if not rc.has_point(Vector2(wx, wz)):
			continue
		if _blocked(solids, wx, wz, float(wd["margin"])) and absf(wz - float(tr[0])) > float(wd["railHalf"]):
			continue  # between the rails even under a wagon, otherwise clear of the solids
		var dry := r.randf() >= float(wd["green"])
		var gone: bool = shut.call(wx, wz, 0.3)
		_weed(_cards(away if gone else cards, wx, wz, cell), wx, wz, wd, dry, r)
		if not gone:
			weed_list.append([wx, wz, dry])
		wn += 1
	return {"cards": cards, "tufts": tufts, "bushes": bushes, "tuft_list": tuft_list, "bush_list": bush_list, "weeds": wn, "weed_list": weed_list}

static func _cards(cells: Dictionary, x: float, z: float, cell: float) -> Depot6Trees.Batch:
	var key := "%d,%d" % [floori(x / cell), floori(z / cell)]
	if not cells.has(key):
		cells[key] = Depot6Trees.Batch.new()
	return cells[key]

# One bush: three upright cards crossed at 60 degrees (random yaw, size, a little lean, one of the atlas tiles) and
# sometimes a tilted one on top; the bottom edge sits a hand below the ground, in the grass.
# Width and height of one bush: a size class by share (small / medium / big in shells.json "sizes"), a height inside
# the class, and a width = height x aspect, so low bushes are squat and big ones are tall clumps.
static func _bush_size(bu: Dictionary, r: RandomNumberGenerator) -> Vector2:
	var sizes: Array = bu["sizes"]
	var pick := r.randf()
	var cls: Dictionary = sizes[sizes.size() - 1]
	for sc in sizes:
		pick -= float(sc["share"])
		if pick < 0.0:
			cls = sc
			break
	var h := lerpf(float(cls["height"][0]), float(cls["height"][1]), r.randf())
	return Vector2(h * lerpf(float(cls["aspect"][0]), float(cls["aspect"][1]), r.randf()), h)

static func _bush(c: Depot6Trees.Batch, x: float, z: float, size: Vector2, bu: Dictionary, r: RandomNumberGenerator) -> void:
	var w := size.x
	var h := size.y
	var tile := Depot6Trees.BUSH + int(r.randf() * 4.0)
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * float(bu["lean"]) * h
	var foot := Vector3(x, Depot6Relief.at(x, z) - float(bu["sink"]), z)
	for k in 3:
		var a := yaw + k * PI / 3.0
		var along := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var ck := lerpf(float(bu["cardHeight"][0]), float(bu["cardHeight"][1]), r.randf())  # each card its own height: a ragged top
		var up := Vector3(0.0, h * ck, 0.0) + lean * (0.6 + r.randf() * 0.8)
		c.card(foot, along, up, Depot6Trees.BUSH + (tile + k) % 4, k == 1)
	if r.randf() < float(bu["capChance"]):
		# a card leaning over the top, hinged at about 60 % of the height
		var a2 := r.randf() * TAU
		var side := Vector3(cos(a2), 0.0, sin(a2))
		var fwd := Vector3(-side.z, 0.0, side.x)
		c.card(foot + Vector3(0.0, h * 0.45, 0.0), side * w * 0.4, fwd * h * 0.4 + Vector3(0.0, h * 0.4, 0.0), tile, true)

# One weed: two narrow upright cards crossed at 90 degrees, random yaw, a slight lean, the foot a hand below the ground.
static func _weed(c: Depot6Trees.Batch, x: float, z: float, wd: Dictionary, dry: bool, r: RandomNumberGenerator) -> void:
	var w := lerpf(float(wd["width"][0]), float(wd["width"][1]), r.randf())
	var h := lerpf(float(wd["height"][0]), float(wd["height"][1]), r.randf())
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * float(wd["lean"]) * h
	var foot := Vector3(x, Depot6Relief.at(x, z) - float(wd["sink"]), z)
	for k in 2:
		var a := yaw + k * PI * 0.5
		c.card(foot, Vector3(cos(a), 0.0, sin(a)) * w * 0.5, Vector3(0.0, h, 0.0) + lean, Depot6Trees.WEED + (2 if dry else 0) + k, yaw > 1.5)

# Footprints as [cx, cz, yaw, halfX, halfZ] (turned rectangles: the leaning wagon is not axis-aligned).
static func _solids(gy: Dictionary, g: Dictionary) -> Array:
	var out: Array = []
	var wg: Dictionary = g["wagon"]
	for w in gy["wagons"]:
		out.append([float(w["x"]), float(w["z"]), float(w.get("ry", 0.0)), float(wg["halfLen"]), float(wg["halfW"])])
	var lo: Dictionary = gy["loco"]
	var pad: Array = g["locoPad"]
	out.append([(float(lo["x0"]) + float(lo["x1"])) * 0.5, float(lo["z"]), 0.0, (float(lo["x1"]) - float(lo["x0"])) * 0.5 + float(pad[0]), float(pad[2])])
	var sg: Dictionary = g["stack"]
	for s in gy["wheelStacks"]:
		var d: Array = sg["wheel"]
		out.append([float(s[0]), float(s[1]), 0.0, float(d[1]) if int(s[2]) == 1 else float(d[0]), float(d[0]) if int(s[2]) == 1 else float(d[1])])
	for s in gy["sleeperStacks"]:
		var d2: Array = sg["sleeper"]
		out.append([float(s[0]), float(s[1]), 0.0, float(d2[1]) if int(s[2]) == 1 else float(d2[0]), float(d2[0]) if int(s[2]) == 1 else float(d2[1])])
	return out

static func _blocked(solids: Array, x: float, z: float, margin: float) -> bool:
	for s in solids:
		var dx: float = x - s[0]
		var dz: float = z - s[1]
		var c := cos(s[2])
		var sn := sin(s[2])
		var lx := dx * c - dz * sn
		var lz := dx * sn + dz * c
		if absf(lx) < s[3] + margin and absf(lz) < s[4] + margin:
			return true
	return false

static func _between_rails(gy: Dictionary, x: float, z: float, half: float) -> bool:
	for tr in _tracks():
		if x >= float(tr[1]) and absf(z - float(tr[0])) < half:
			return true
	return false

static func _near_track(gy: Dictionary, z: float, x: float, clear: float) -> bool:
	for tr in _tracks():
		if x >= float(tr[1]) - 2.0 and absf(z - float(tr[0])) < clear:
			return true
	return false

# The three dead-end tracks of the yard: [z, fromX] (depot2.json TRACKS.graveyard).
static func _tracks() -> Array:
	if _trk.is_empty():
		for t in GameData.load_data("depot2")["TRACKS"]["graveyard"]:
			_trk.append([t["z"], t["fromX"]])
	return _trk

# One tuft of dead grass: two crossed cards, wider than the old spikes were apart. dry = straw, else damp dull green.
static func _tuft(b: Depot6Trees.Batch, x: float, z: float, h: float, dry: bool, blades: int, r: RandomNumberGenerator) -> void:
	var tile := Depot6Trees.GRASS + (2 if dry else 0)
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * 0.35 * h
	var w := h * (0.35 + 0.05 * blades)
	for i in blades * 6 - 2:
		r.randf()  # the old blades drew this many numbers: the bushes and weeds after them stay where they were
	for k in 2:
		var a := yaw + k * PI * 0.5
		b.card(Vector3(x, Depot6Relief.at(x, z) - 0.04, z), Vector3(cos(a), 0.0, sin(a)) * w, Vector3(0.0, h, 0.0) + lean * (1.0 - 1.6 * k), tile + (blades + k) % 2, yaw > 1.5)
