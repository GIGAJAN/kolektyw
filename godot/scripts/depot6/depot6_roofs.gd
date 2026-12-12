# Depot 6 roofs: flat slab, gable (ridge along the longer side) and sawtooth (one extruded mesh per hall).
# Roofs have no collider. Port of the JS roofs6.js (PR #377).
class_name Depot6Roofs
extends RefCounted

# One roof per wall rectangle, by the item's kind in shells.json (default: flat 0.25 m slab).
static func roof_for(zone: Depot6Zone, r: Dictionary, cfg: Dictionary) -> void:
	var kind: Variant = Depot6Walls.lookup(cfg["roof"], r["id"])
	if kind == null:
		kind = "saw" if r["item"].get("roof", "") == "saw" else "flat"
	var ck: Variant = Depot6Walls.lookup(cfg["roofColor"], r["id"])
	var color: String = String(ck) if ck != null else String(cfg["roofColorDefault"])
	match kind:
		"saw": _saw(zone, r, color, cfg)
		"gable": _gable(zone, r, color, cfg)
		_: zone.box(r["x0"], r["x1"], r["h"], r["h"] + float(cfg["roofFlatT"]), r["z0"], r["z1"], color, false)

# Teeth ridges run along x, the glazed vertical face looks to +z (north).
static func _saw(zone: Depot6Zone, r: Dictionary, color: String, cfg: Dictionary) -> void:
	var sw: Dictionary = cfg["saw"]
	var length: float = r["z1"] - r["z0"]
	var n := maxi(1, roundi(length / float(sw["pitch"])))
	var pitch := length / n
	var t := float(cfg["roofFlatT"])
	var h: float = r["h"]
	var rise := float(sw["rise"])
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
	if d >= w:
		zone.merge.extrude(PackedVector2Array([Vector2(r["x0"], y), Vector2(r["x1"], y), Vector2((r["x0"] + r["x1"]) * 0.5, up)]), "z", r["z0"], r["z1"], zone.palette_name(color))
	else:
		zone.merge.extrude(PackedVector2Array([Vector2(r["z0"], y), Vector2(r["z1"], y), Vector2((r["z0"] + r["z1"]) * 0.5, up)]), "x", r["x0"], r["x1"], zone.palette_name(color))
