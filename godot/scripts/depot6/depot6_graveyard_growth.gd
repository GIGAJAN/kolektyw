# Depot 6 wagon graveyard (#558): the old rolling-stock yard is overgrown, not paved. Tall grass tufts (one vertex-coloured mesh per
# cell, same material and flat look as the groves, depot6_trees.gd) and PS1 bushes: crossed alpha-cutout cards from one atlas
# (foliage_atlas.gd), one more mesh per cell. No colliders:
# you wade through it. Nothing grows inside a wagon, the loco skeleton or a wheelset / sleeper stack; between the rails it is
# lower and sparser. Every number is in shells.json "graveyardGrowth".
class_name Depot6GraveyardGrowth
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
static var _trk: Array = []
static var _card_mat: StandardMaterial3D

# Bush cards: lit, both sides, hard alpha cut (no blending), nearest pixels. Normals point up so both faces light the same.
static func card_material() -> StandardMaterial3D:
	if _card_mat == null:
		_card_mat = StandardMaterial3D.new()
		_card_mat.albedo_texture = load(FoliageAtlas.PNG_PATH) as Texture2D
		_card_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_card_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_card_mat.alpha_scissor_threshold = 0.5
		_card_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_card_mat.roughness = 0.95
		_card_mat.metallic_specular = 0.1
	return _card_mat

class Cards:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	# a quad from its four corners (bottom-left, bottom-right, top-right, top-left); u0..u1 = the atlas tile
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float) -> void:
		v.append_array([a, b, c, a, c, d])
		uv.append_array([Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 1), Vector2(u1, 0), Vector2(u0, 0)])

static func build(zone: Depot6Zone, areas: Dictionary, gy: Dictionary, cfg: Dictionary) -> Dictionary:
	var g: Dictionary = cfg["graveyardGrowth"]
	var rc := Rect2()
	for a in areas["AREAS"]:
		if a["kind"] == "cemetery":
			var q: Dictionary = a["rect"]
			rc = Rect2(float(q["x0"]), float(q["z0"]), float(q["x1"]) - float(q["x0"]), float(q["z1"]) - float(q["z0"]))
	if rc.size == Vector2.ZERO:
		return {}
	var out := generate(rc, gy, g)
	var cell := float(g["cell"])
	var tris := 0
	var meshes := 0
	for key in out["cells"]:
		var b: Depot6Trees.Batch = out["cells"][key]
		if b.v.is_empty():
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for p in b.v:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		for i in b.v.size():
			b.v[i] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, Depot6Trees.material())
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": b.v.size() / 3, "shadow": false})  # thousands of thin blades: no shadow pass, hardly visible at night anyway
		tris += b.v.size() / 3
		meshes += 1
	for key in out["cards"]:
		var cd: Cards = out["cards"][key]
		var lo2 := Vector3(INF, INF, INF)
		var hi2 := Vector3(-INF, -INF, -INF)
		for p in cd.v:
			lo2 = lo2.min(p)
			hi2 = hi2.max(p)
		var c2 := (lo2 + hi2) * 0.5
		for i in cd.v.size():
			cd.v[i] -= c2
		var nrm := PackedVector3Array()
		nrm.resize(cd.v.size())
		nrm.fill(Vector3.UP)
		var arr2 := []
		arr2.resize(Mesh.ARRAY_MAX)
		arr2[Mesh.ARRAY_VERTEX] = cd.v
		arr2[Mesh.ARRAY_NORMAL] = nrm
		arr2[Mesh.ARRAY_TEX_UV] = cd.uv
		var m2 := ArrayMesh.new()
		m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
		m2.surface_set_material(0, card_material())
		zone.custom_meshes.append({"mesh": m2, "pos": c2, "radius": (hi2 - lo2).length() * 0.5, "tris": cd.v.size() / 3, "shadow": false})
		tris += cd.v.size() / 3
		meshes += 1
	return {"tufts": out["tufts"], "bushes": out["bushes"], "weeds": out["weeds"], "meshes": meshes, "tris": tris, "cell": cell, "tuft_list": out["tuft_list"]}

# Plans and grows everything: {cells: {key: Batch}, tufts: n, bushes: n, tuft_list: [[x, z]]}.
static func generate(rc: Rect2, gy: Dictionary, g: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var solids := _solids(gy, g)
	var cells := {}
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
		_tuft(_batch(cells, x, z, cell), x, z, h, r.randf() < float(t["dry"]), int(t["blades"][0]) + int(r.randf() * (int(t["blades"][1]) - int(t["blades"][0]) + 1)), r)
		tuft_list.append([x, z])
		tufts += 1
	var bu: Dictionary = g["bushes"]
	var bushes := 0
	var cards := {}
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
		_bush(_cards(cards, bx, bz, cell), bx, bz, size, bu, r)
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
		_weed(_cards(cards, wx, wz, cell), wx, wz, wd, int(bu["atlasTiles"]), dry, r)
		weed_list.append([wx, wz, dry])
		wn += 1
	return {"cells": cells, "cards": cards, "tufts": tufts, "bushes": bushes, "tuft_list": tuft_list, "bush_list": bush_list, "weeds": wn, "weed_list": weed_list}

static func _cards(cells: Dictionary, x: float, z: float, cell: float) -> Cards:
	var key := "%d,%d" % [floori(x / cell), floori(z / cell)]
	if not cells.has(key):
		cells[key] = Cards.new()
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

static func _bush(c: Cards, x: float, z: float, size: Vector2, bu: Dictionary, r: RandomNumberGenerator) -> void:
	var w := size.x
	var h := size.y
	var tiles := int(bu["tiles"])
	var tile := int(r.randf() * tiles) % tiles
	var at := int(bu["atlasTiles"])  # the atlas also holds the weed tiles
	var u0 := float(tile) / at
	var u1 := float(tile + 1) / at
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * float(bu["lean"]) * h
	var foot := Vector3(x, -float(bu["sink"]), z)
	for k in 3:
		var a := yaw + k * PI / 3.0
		var along := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var ck := lerpf(float(bu["cardHeight"][0]), float(bu["cardHeight"][1]), r.randf())  # each card its own height: a ragged top
		var up := Vector3(0.0, h * ck, 0.0) + lean * (0.6 + r.randf() * 0.8)
		c.quad(foot - along, foot + along, foot + along + up, foot - along + up, u0, u1)
	if r.randf() < float(bu["capChance"]):
		# a card leaning over the top, hinged at about 60 % of the height
		var a2 := r.randf() * TAU
		var side := Vector3(cos(a2), 0.0, sin(a2))
		var fwd := Vector3(-side.z, 0.0, side.x)
		var hinge := foot + Vector3(0.0, h * 0.6, 0.0)
		var run := fwd * h * 0.4 + Vector3(0.0, h * 0.35, 0.0)
		c.quad(hinge - side * w * 0.35, hinge + side * w * 0.35, hinge + side * w * 0.35 + run, hinge - side * w * 0.35 + run, u0, u1)

# One weed: two narrow upright cards crossed at 90 degrees, random yaw, a slight lean, the foot a hand below the ground.
# Atlas tiles: the weed tiles are the last two (green, dry).
static func _weed(c: Cards, x: float, z: float, wd: Dictionary, atlas_tiles: int, dry: bool, r: RandomNumberGenerator) -> void:
	var w := lerpf(float(wd["width"][0]), float(wd["width"][1]), r.randf())
	var h := lerpf(float(wd["height"][0]), float(wd["height"][1]), r.randf())
	var tile := atlas_tiles - (1 if dry else 2)
	var u0 := float(tile) / atlas_tiles
	var u1 := float(tile + 1) / atlas_tiles
	var yaw := r.randf() * PI
	var lean := Vector3(r.randf() - 0.5, 0.0, r.randf() - 0.5) * float(wd["lean"]) * h
	var foot := Vector3(x, -float(wd["sink"]), z)
	for k in 2:
		var a := yaw + k * PI * 0.5
		var along := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		var up := Vector3(0.0, h, 0.0) + lean
		c.quad(foot - along, foot + along, foot + along + up, foot - along + up, u0, u1)

static func _batch(cells: Dictionary, x: float, z: float, cell: float) -> Depot6Trees.Batch:
	var key := "%d,%d" % [floori(x / cell), floori(z / cell)]
	if not cells.has(key):
		cells[key] = Depot6Trees.Batch.new()
	return cells[key]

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

# One tuft: a few thin four-sided blades leaning out, dark at the foot and lighter at the tip.
static func _tuft(b: Depot6Trees.Batch, x: float, z: float, h: float, dry: bool, blades: int, r: RandomNumberGenerator) -> void:
	var cols: Array = [Palette.STRAW, Palette.GRASS_LIGHT] if dry else [Palette.GRASS_DULL, Palette.GUARD_GREEN, Palette.GRASS_DARK]
	var col: Color = cols[int(r.randf() * cols.size())]
	for i in blades:
		var a := r.randf() * TAU
		var lean := Vector3(cos(a), 0.0, sin(a)) * (0.05 + r.randf() * 0.28) * h
		var base := Vector3(x + (r.randf() - 0.5) * 0.25, 0.0, z + (r.randf() - 0.5) * 0.25)
		var bh := h * (0.65 + r.randf() * 0.35)
		var rad := 0.045 + r.randf() * 0.04
		var tip := base + Vector3(0.0, bh, 0.0) + lean
		var foot := Depot6Trees._k(col, 0.65)
		var top := Depot6Trees._k(col, 1.1)
		var ring: Array = []
		for k in 4:
			var th := TAU * k / 4.0 + a
			ring.append(base + Vector3(cos(th), 0.0, sin(th)) * rad)
		for k in 4:
			var p0: Vector3 = ring[k]
			var p1: Vector3 = ring[(k + 1) % 4]
			b.tri(p0, p1, tip, foot, foot, top, (p0 + p1) * 0.5 - base)
