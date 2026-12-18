# Depot 6 roofs: flat slab, gable (ridge along the longer side) and sawtooth (one extruded mesh per hall).
# Roofs have no collider. Port of the JS roofs6.js (PR #377).
class_name Depot6Roofs
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const COLORS := {"c_base": "", "c_moss": "MOSS", "c_moss_light": "MOSS_LIGHT", "c_paint": "PAINT_GREEN_FADED", "c_oxide": "OXIDE_RED", "c_dust": "FENCE_GREY"}

static var _mats := {}  # "tar" / "rust" -> shared ShaderMaterial (#553)

# Tar paper and rusty sheet roofs use the procedural roof shader (no tile texture); any other colour is left alone.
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
		var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
		for k in COLORS:
			m.set_shader_parameter(k, pal["TAR" if kind == "tar" else "RUST"] if k == "c_base" else pal[COLORS[k]])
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
			zone.box(r["x0"], r["x1"], r["h"], r["h"] + float(cfg["roofFlatT"]), r["z0"], r["z1"], color, false)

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
					m["z1"] = q["z1"]
					hit = true
					break
			if not hit:
				merged.append(q.duplicate())
		var ck: Variant = Depot6Walls.lookup(cfg["roofColor"], String(g["id"]))
		var color: String = key(zone, String(ck) if ck != null else String(cfg["roofColorDefault"]))
		for m in merged:
			var r := {"id": g["id"], "item": {}, "h": float(g["h"]), "T": float(cfg["wallT"]),
				"x0": m["x0"], "x1": m["x1"], "z0": m["z0"], "z1": m["z1"]}
			match String(g["kind"]):
				"saw": _saw(zone, r, color, cfg, float(g.get("pitch", cfg["saw"]["pitch"])))
				"gable": _gable(zone, r, color, cfg)
				_:
					aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], r["h"], r["h"] + float(cfg["roofFlatT"]))
					zone.box(r["x0"], r["x1"], r["h"], r["h"] + float(cfg["roofFlatT"]), r["z0"], r["z1"], color, false)
			out.append(r)
	return out

# Teeth ridges run along x, the glazed vertical face looks to +z (north).
static func _saw(zone: Depot6Zone, r: Dictionary, color: String, cfg: Dictionary, pitch_wanted := -1.0) -> void:
	var sw: Dictionary = cfg["saw"]
	var length: float = r["z1"] - r["z0"]
	var n := maxi(1, roundi(length / (pitch_wanted if pitch_wanted > 0.0 else float(sw["pitch"]))))
	var pitch := length / n
	var t := float(cfg["roofFlatT"])
	var h: float = r["h"]
	var rise := float(sw["rise"])
	aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], h + t, h + rise)
	var pts := PackedVector2Array([Vector2(r["z0"], h + t)])
	for i in range(1, n + 1):
		var z: float = r["z0"] + i * pitch
		pts.append(Vector2(z, h + rise))
		pts.append(Vector2(z, h + t) if i < n else Vector2(z, h))
	pts.append(Vector2(r["z0"], h))
	zone.merge.extrude(pts, "x", r["x0"], r["x1"], zone.palette_name(color))
	for i in range(1, n + 1):  # glass strip on each vertical face
		var z: float = r["z0"] + i * pitch
		zone.box(r["x0"] + r["T"], r["x1"] - r["T"], h + t, h + rise, z, z + float(sw["glassT"]), "glass", false)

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
