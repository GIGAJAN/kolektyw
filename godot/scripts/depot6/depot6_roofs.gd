# Depot 6 roofs: flat slab, gable (ridge along the longer side) and sawtooth (one extruded mesh per hall).
# Roofs have no collider, except the flat ones listed in shells.json roofWalk (#607) and the groups with "walk" (depot6_roof_walk.gd). Port of the JS roofs6.js (PR #377).
class_name Depot6Roofs
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PHOTOS := ["roof_tar", "rolling_rust", "rolling_steel", "rolling_green", "rolling_red"]  # four states each, the order in shaders/roof_wear.gdshader (#714)

static var _mats := {}  # "tar" / "rust" -> shared ShaderMaterial (#553)

# Tar paper and rusty sheet roofs use the roof shader: photo pictures laid out by its maths (#714); any other colour is left alone.
static func key(zone: Depot6Zone, color: String) -> String:
	var p := zone.palette_name(color)
	return "roof:tar" if p == "TAR" else ("roof:rust" if p == "RUST" else p)

# Tell the merge which roof the next shapes belong to: its footprint and the eave/ridge heights of the slope (per-vertex data for the shader).
static func aim(zone: Depot6Zone, x0: float, z0: float, x1: float, z1: float, y_low: float, y_high: float) -> void:
	zone.merge.roof_rect = Vector4(x0, z0, x1, z1)
	zone.merge.roof_y = Vector2(y_low, y_high)

static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/roof_wear.gdshader") as Shader
		m.set_shader_parameter("pics", Depot6Sheds.quarters(PHOTOS))
		var d: Dictionary = GameData.load_data("depot6/roofs")
		for k in d["shader"]:
			if not String(k).begins_with("_"):
				m.set_shader_parameter(k, d["shader"][k])
		m.set_shader_parameter("rust_roof", 1.0 if kind == "rust" else 0.0)
		var chim := PackedVector3Array()
		for c in GameData.load_data("depot6/buildings")["CHIMNEYS"]:
			chim.append(Vector3(float(c[0]), float(c[1]), 0.0))
		m.set_shader_parameter("chimney_n", mini(chim.size(), 4))
		chim.resize(4)
		m.set_shader_parameter("chimneys", chim)
		_mats[kind] = m
	return _mats[kind]

# One roof per wall rectangle, by the item's kind in shells.json (default: flat 0.25 m slab).
static func roof_for(zone: Depot6Zone, r: Dictionary, cfg: Dictionary) -> void:
	var kind: Variant = Depot6Walls.lookup(cfg["roof"], r["id"])
	if kind == null:
		kind = "saw" if r["item"].get("roof", "") == "saw" else "flat"
	var ck: Variant = Depot6Walls.lookup(cfg["roofColor"], r["id"])
	var color: String = String(ck) if ck != null else String(cfg["roofColorDefault"])
	color = key(zone, color)
	match kind:
		"saw": _saw(zone, r, color, cfg)
		"gable": _gable(zone, r, color, cfg)
		"none": pass  # the item builds its own roofs (odlewnia: depot6_foundry.gd)
		_:
			aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], r["h"], r["h"] + float(cfg["roofFlatT"]))
			# roofWalk (#607): a flat roof people walk on (the annex roof route) is a collider; every other roof is not
			var walk: bool = (cfg.get("roofWalk", []) as Array).has(r["id"])
			zone.box(r["x0"], r["x1"], r["h"], r["h"] + float(cfg["roofFlatT"]), r["z0"], r["z1"], color, walk)
			if walk and (cfg.get("roofKerb", {}) as Dictionary).has(r["id"]):
				_kerb(zone, r, cfg)

# Low parapet (kerb) on the open edges of a walkable flat roof (#607): sits on the roof inside its edge, solid. It is
# higher than the player's step-up (player.json stepHeight 0.4), so you must jump over it to fall. shells.json roofKerb:
# {id: {sides: ["x0","z1",...], gaps: [{side, a, b}]}, h, t, color}; a gap is the span a..b along its side (a stair lands there).
static func _kerb(zone: Depot6Zone, r: Dictionary, cfg: Dictionary) -> void:
	var k: Dictionary = cfg["roofKerb"]
	var e: Dictionary = k[r["id"]]
	var y0: float = r["h"] + float(cfg["roofFlatT"])
	var y1: float = y0 + float(k["h"])
	var t := float(k["t"])
	var col := String(k["color"])
	var x0: float = r["x0"]
	var x1: float = r["x1"]
	var z0: float = r["z0"]
	var z1: float = r["z1"]
	for side in e["sides"]:
		var lo: float = z0 if side in ["x0", "x1"] else x0
		var hi: float = z1 if side in ["x0", "x1"] else x1
		var cuts := []  # open spans along the side, sorted
		for g in e.get("gaps", []):
			if g["side"] == side:
				cuts.append([float(g["a"]), float(g["b"])])
		cuts.sort_custom(func(a, b): return a[0] < b[0])
		var pos := lo
		cuts.append([hi, hi])
		for c in cuts:
			if c[0] - pos > 0.005:
				match side:
					"x0": zone.box(x0, x0 + t, y0, y1, pos, c[0], col)
					"x1": zone.box(x1 - t, x1, y0, y1, pos, c[0], col)
					"z0": zone.box(pos, c[0], y0, y1, z0, z0 + t, col)
					"z1": zone.box(pos, c[0], y0, y1, z1 - t, z1, col)
			pos = c[1]

# Is this item under a shared group roof (shells.json roofGroups)? Then it gets no roof of its own.
static func in_group(id: String, cfg: Dictionary) -> bool:
	for g in cfg.get("roofGroups", []):
		if (g["ids"] as Array).has(id):
			return true
	return false

# Group roofs: the items' outer rects (not their parts) merged into strips that share x0/x1 and touch in z, each strip
# one roof of the group's kind at the group's height. Returns the merged rects (for the tests).
static func group_roofs(items: Array, zone_of: Callable, cfg: Dictionary) -> Array:
	var out := []
	for g in cfg.get("roofGroups", []):
		var rs := []
		var zone: Depot6Zone = null
		for it in items:
			if (g["ids"] as Array).has(it["id"]):
				var q: Dictionary = it["rect"]
				rs.append({"x0": float(q["x0"]), "x1": float(q["x1"]), "z0": float(q["z0"]), "z1": float(q["z1"])})
				if zone == null:
					zone = zone_of.call(it["id"])
		rs.sort_custom(func(a, b): return a["z0"] < b["z0"])
		var merged := []
		for q in rs:
			var hit := false
			for m in merged:
				if is_equal_approx(m["x0"], q["x0"]) and is_equal_approx(m["x1"], q["x1"]) and absf(m["z1"] - q["z0"]) < 0.01:
					(m["cuts"] as Array).append(q["z0"])  # where two items meet inside the strip (#578)
					m["z1"] = q["z1"]
					hit = true
					break
			if not hit:
				var qd: Dictionary = q.duplicate()
				qd["cuts"] = []
				merged.append(qd)
		var ck: Variant = Depot6Walls.lookup(cfg["roofColor"], String(g["id"]))
		var color: String = key(zone, String(ck) if ck != null else String(cfg["roofColorDefault"]))
		for m in merged:
			var r := {"id": g["id"], "item": {}, "h": float(g["h"]), "T": float(cfg["wallT"]),
				"x0": m["x0"], "x1": m["x1"], "z0": m["z0"], "z1": m["z1"]}
			match String(g["kind"]):
				"saw":
					var pw := float(g.get("pitch", cfg["saw"]["pitch"]))
					_saw(zone, r, color, cfg, pw, Depot6RoofWalk.hatches(g))
					var tt := teeth(r["z1"] - r["z0"], cfg, pw)
					if g.has("walk"):
						Depot6RoofWalk.colliders(zone, r, tt, cfg, Depot6RoofWalk.hatches(g))
					for zw in m["cuts"]:
						partition_fill(zone, r, float(zw), tt, cfg)
					Depot6HallSkin.shell(zone, r, float(tt["pitch"]))  # photo surfaces on the inside of the halls (#698, #648)
				"gable": _gable(zone, r, color, cfg)
				_:
					aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], r["h"], r["h"] + float(cfg["roofFlatT"]))
					zone.box(r["x0"], r["x1"], r["h"], r["h"] + float(cfg["roofFlatT"]), r["z0"], r["z1"], color, false)
			out.append(r)
	return out

# Number of teeth and their true pitch for a saw roof over a rect of depth `length`.
static func teeth(length: float, cfg: Dictionary, pitch_wanted := -1.0) -> Dictionary:
	var n := maxi(1, roundi(length / (pitch_wanted if pitch_wanted > 0.0 else float(cfg["saw"]["pitch"]))))
	return {"n": n, "pitch": length / n}

# Middle lines of the glazing bars of a saw roof from x0 to x1.
static func mullions(x0: float, x1: float, T: float, cfg: Dictionary) -> Array[float]:
	var xs: Array[float] = []
	var xm := x0 + T
	while xm < x1 - T - 0.3:
		xs.append(xm)
		xm += float(cfg["saw"]["mullionEvery"])
	xs.append(x1 - T)
	return xs

static func _hash01(a: int, b: int, c: int, seed: int) -> float:
	return float(absi(((a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (seed * 2654435)) * 1274126177 >> 7) % 1000) / 1000.0

# Teeth ridges run along x, the glazed vertical face looks to +z (north). The roof is a thin shell (#578): a sloped
# tar-paper skin, a steel-framed glazing on every north face (see-through, own mesh without shadows so the moon
# shines in), open to the sky from inside. Pane hash: some panes broken (hole), some patched with rusty sheet.
static func _saw(zone: Depot6Zone, r: Dictionary, color: String, cfg: Dictionary, pitch_wanted := -1.0, hatches := []) -> void:
	var sw: Dictionary = cfg["saw"]
	var tt := teeth(r["z1"] - r["z0"], cfg, pitch_wanted)
	var n: int = tt["n"]
	var pitch: float = tt["pitch"]
	var t := float(cfg["roofFlatT"])
	var h: float = r["h"]
	var rise := float(sw["rise"])
	var T: float = r["T"]
	var x0: float = r["x0"]
	var x1: float = r["x1"]
	var kerb_h := float(sw["kerbH"])
	var gy0 := h + t + kerb_h
	var gy1 := h + rise - t
	var gmid := (gy0 + gy1) * 0.5
	var gt := float(sw["glassT"])
	var mw := float(sw["mullionW"])
	var md := float(sw["mullionD"])
	var bh := float(sw["beamH"])
	var tr_h := float(sw["transomH"])
	var pal := zone.palette_name(color)
	var rust := key(zone, "rust")
	aim(zone, x0, r["z0"], x1, r["z1"], h + t, h + rise)
	var gv := PackedVector3Array()  # glass triangles (world coordinates, centred later)
	var gc := PackedColorArray()
	var gcol: Color = Palette.GLASS_DIRTY
	var galpha := float(sw["glassAlpha"])
	var seed := int(sw["seed"])
	for i in range(1, n + 1):
		var za: float = r["z0"] + (i - 1) * pitch
		var zb: float = r["z0"] + i * pitch
		zone.merge.extrude(PackedVector2Array([Vector2(za, h), Vector2(zb, h + rise - t), Vector2(zb, h + rise), Vector2(za, h + t)]), "x", x0, x1, pal)
		zone.box(x0, x1, h, h + t + kerb_h, zb - 0.15, zb + 0.15, color, false)  # gutter kerb
		for ends in [[x0, x0 + T], [x1 - T, x1]]:  # gable ends: tar-coloured caps like before
			zone.merge.extrude(PackedVector2Array([Vector2(za, h), Vector2(zb, h), Vector2(zb, h + rise - t)]), "x", ends[0], ends[1], pal)
		# steel (photo look, #648): head beam, valley beam under the kerb, transom, mullions
		zone.box(x0, x1, gy1 - bh, gy1, zb - 0.05, zb + 0.10, "prop:beam", false)
		zone.box(x0 + T, x1 - T, h - float(sw["valleyBeamH"]), h, zb - 0.15, zb + 0.15, "prop:beam", false)
		var xs := mullions(x0, x1, T, cfg)
		var open := Depot6RoofWalk.open_spans(hatches, zb, xs)  # skylights that stand open: no pane and no transom there (#612)
		var bar := x0 + T
		for o: Vector2 in open:
			zone.box(bar, o.x, gmid - tr_h * 0.5, gmid + tr_h * 0.5, zb - 0.03, zb + 0.07, "prop:beam", false)
			bar = o.y
		zone.box(bar, x1 - T, gmid - tr_h * 0.5, gmid + tr_h * 0.5, zb - 0.03, zb + 0.07, "prop:beam", false)
		for m in xs:
			zone.box(m - mw * 0.5, m + mw * 0.5, gy0, gy1, zb - 0.03, zb - 0.03 + md, "prop:beam", false)
		# panes between the mullions, a lower and an upper row
		for k in range(xs.size() - 1):
			var pa: float = xs[k] + mw * 0.5
			var pb: float = xs[k + 1] - mw * 0.5
			if pb - pa < 0.05:
				continue
			if open.has(Vector2(xs[k], xs[k + 1])):
				_open_sash(zone, gv, gc, Vector2(pb + mw, pb + mw + pb - pa), Vector2(gy0, gy1 - bh), zb + md + 0.02, gcol, galpha)
				continue
			for row in 2:
				var ya := (gy0 if row == 0 else gmid + tr_h * 0.5)
				var yb := (gmid - tr_h * 0.5 if row == 0 else gy1 - bh)
				var hv := _hash01(roundi(xs[k] * 10.0), roundi(zb * 10.0), row, seed)
				if hv < float(sw["brokenShare"]):
					continue  # a missing pane
				if hv < float(sw["brokenShare"]) + float(sw["sheetShare"]):
					zone.box(pa, pb, ya, yb, zb, zb + gt, rust, false)  # patched with rusty sheet
					continue
				# grime: lower row dirtier (rain runs down), a smear near the kerb, per-pane variation, edges on the 2.5 cm grid
				var v := 0.85 + 0.25 * _hash01(roundi(xs[k] * 10.0), roundi(zb * 10.0), row + 7, seed)
				var base_a := galpha * (1.35 if row == 0 else 1.0)
				var base_c := gcol * (0.75 if row == 0 else 1.0) * v
				base_c.a = minf(base_a, 0.95)
				_quad(gv, gc, pa, pb, ya, yb, zb + gt * 0.5, base_c)
				if _hash01(roundi(xs[k] * 10.0), roundi(zb * 10.0), row + 13, seed) < 0.3:  # a dark smear running down from the top of the pane
					var sx := snappedf(pa + (pb - pa) * _hash01(roundi(xs[k] * 10.0), i, row + 3, seed) * 0.7, 0.025)
					var sl := snappedf((yb - ya) * (0.4 + 0.5 * _hash01(roundi(xs[k] * 10.0), i, row + 5, seed)), 0.025)
					var sc := gcol * 0.5
					sc.a = 0.5
					_quad(gv, gc, sx, minf(sx + 0.2, pb), yb - sl, yb, zb + gt * 0.5 + 0.01, sc)
	if not gv.is_empty():
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for p in gv:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		var nrm := PackedVector3Array()
		for j in gv.size():
			gv[j] -= centre
			nrm.append(Vector3(0, 0, 1))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_COLOR] = gc
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, glass_material())
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": gv.size() / 3, "shadow": false, "name": "SawGlass_%d_%d" % [roundi(centre.x), roundi(centre.z)]})  # no shadow: the moon shines through

# The sash of an open skylight (#612), swung right round on its hinges: it lies flat on the outside of the next pane.
# xr, yr = its span along x and y, z = its inner face.
static func _open_sash(zone: Depot6Zone, gv: PackedVector3Array, gc: PackedColorArray, xr: Vector2, yr: Vector2, z: float, glass: Color, alpha: float) -> void:
	var w := 0.05
	var z1 := z + 0.04
	for y: float in [yr.x, (yr.x + yr.y - w) * 0.5, yr.y - w]:
		zone.box(xr.x, xr.y, y, y + w, z, z1, "prop:beam", false)
	for x: float in [xr.x, xr.y - w]:
		zone.box(x, x + w, yr.x, yr.y, z - 0.002, z1 + 0.002, "prop:beam", false)
	var c := glass * 0.85
	c.a = alpha
	_quad(gv, gc, xr.x + w, xr.y - w, yr.x + w, yr.y - w, z + 0.02, c)

static func _quad(v: PackedVector3Array, c: PackedColorArray, xa: float, xb: float, ya: float, yb: float, z: float, col: Color) -> void:
	v.append_array([Vector3(xa, ya, z), Vector3(xb, ya, z), Vector3(xb, yb, z), Vector3(xa, ya, z), Vector3(xb, yb, z), Vector3(xa, yb, z)])
	for j in 6:
		c.append(col)

static var _glass: StandardMaterial3D

# Dirty glass: see-through, seen from both sides, no gloss and no reflections.
static func glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glass.vertex_color_use_as_albedo = true
		_glass.vertex_color_is_srgb = true
		_glass.roughness = 0.9
		_glass.metallic = 0.0
		_glass.metallic_specular = 0.0
	return _glass

# A plain partition wall between two items under one sawtooth roof reaches up to the slope's underside.
static func partition_fill(zone: Depot6Zone, r: Dictionary, zw: float, tt: Dictionary, cfg: Dictionary) -> void:
	var t := float(cfg["roofFlatT"])
	var rise := float(cfg["saw"]["rise"])
	var p: float = tt["pitch"]
	var f := (zw - float(r["z0"])) / p
	var i := clampi(floori(f + 0.02), 0, int(tt["n"]) - 1)
	var za: float = float(r["z0"]) + i * p
	var yu: float = float(r["h"]) + (rise - t) * clampf((zw - za) / p, 0.0, 1.0)
	if f - roundf(f) < 0.02 and absf(f - roundf(f)) < 0.02 and roundi(f) > 0:  # exactly under a glazing line: the lower tooth's full height
		yu = float(r["h"]) + rise - t
	if yu - float(r["h"]) < 0.1:
		return
	var T: float = r["T"]
	zone.box(float(r["x0"]) + T, float(r["x1"]) - T, float(r["h"]), yu - 0.02, zw - T * 0.5, zw + T * 0.5, "concrete", false)

static func _gable(zone: Depot6Zone, r: Dictionary, color: String, cfg: Dictionary) -> void:
	var w: float = r["x1"] - r["x0"]
	var d: float = r["z1"] - r["z0"]
	var y: float = r["h"]
	var up := y + float(cfg["gableRise"])
	aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], y, up)
	if d >= w:
		zone.merge.extrude(PackedVector2Array([Vector2(r["x0"], y), Vector2(r["x1"], y), Vector2((r["x0"] + r["x1"]) * 0.5, up)]), "z", r["z0"], r["z1"], zone.palette_name(color))
	else:
		zone.merge.extrude(PackedVector2Array([Vector2(r["z0"], y), Vector2(r["z1"], y), Vector2((r["z0"] + r["z1"]) * 0.5, up)]), "x", r["x0"], r["x1"], zone.palette_name(color))
