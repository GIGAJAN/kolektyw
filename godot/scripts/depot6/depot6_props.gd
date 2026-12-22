# Depot 6 yard props: ground patches, loading dock, bund wall, tanks, chimneys, shelter, containers, transformer.
# Port of the JS props6.js (PR #377). Boxes and 12-sided cylinders only.
class_name Depot6Props
extends RefCounted

const SIDES := 12

# A cylinder standing (axis "y") or lying along x, with a square collider.
static func cylinder(zone: Depot6Zone, cx: float, cy: float, cz: float, r: float, length: float, axis: String, colour: String) -> void:
	var ring := PackedVector2Array()
	for i in SIDES:
		var a := TAU * i / SIDES
		ring.append(Vector2(cos(a) * r, sin(a) * r))
	if axis == "y":
		var pts := PackedVector2Array()
		for p in ring:
			pts.append(Vector2(cx + p.x, cz + p.y))
		zone.merge.prism(pts, cy - length / 2.0, cy + length / 2.0, zone.palette_name(colour))
		zone.collider(cx - r, cx + r, cy - length / 2.0, cy + length / 2.0, cz - r, cz + r)
	else:  # lying along x: the ring is the profile in (z, y)
		var prof := PackedVector2Array()
		for p in ring:
			prof.append(Vector2(cz + p.x, cy + p.y))
		zone.merge.extrude(prof, "x", cx - length / 2.0, cx + length / 2.0, zone.palette_name(colour))
		zone.collider(cx - length / 2.0, cx + length / 2.0, cy - r, cy + r, cz - r, cz + r)

# A flat patch on the ground, no collider.
static func patch(zone: Depot6Zone, rect: Dictionary, colour: String, cfg: Dictionary) -> void:
	zone.box(rect["x0"], rect["x1"], 0.0, float(cfg["patchH"]), rect["z0"], rect["z1"], colour, false)

# Props by item id; zone = the item's zone.
static func prop_for(zone: Depot6Zone, it: Dictionary, cfg: Dictionary) -> void:
	var r: Dictionary = it["rect"]
	match String(it["id"]):
		"rampa":
			zone.box(r["x0"], r["x1"], 0.0, float(cfg["dockH"]), r["z0"], r["z1"], "rampConcrete")
		"bund":  # concrete wall round the rect, a 1.5 m gap in the middle of the south side
			var bd: Dictionary = cfg["bund"]
			var h := float(bd["h"])
			var t := float(bd["t"])
			var m: float = (r["x0"] + r["x1"]) * 0.5
			var gap := float(bd["gap"])
			zone.wall("x", r["x0"], r["x1"], r["z0"], r["z0"] + t, h, "concrete", [{"a": m - gap / 2.0, "b": m + gap / 2.0, "top": h}])
			zone.wall("x", r["x0"], r["x1"], r["z1"] - t, r["z1"], h, "concrete")
			zone.wall("z", r["z0"] + t, r["z1"] - t, r["x0"], r["x0"] + t, h, "concrete")
			zone.wall("z", r["z0"] + t, r["z1"] - t, r["x1"] - t, r["x1"], h, "concrete")
		"tankH":
			var tr := float(cfg["tankHR"])
			cylinder(zone, (r["x0"] + r["x1"]) * 0.5, tr, (r["z0"] + r["z1"]) * 0.5, tr, r["x1"] - r["x0"], "x", "rust")
		"wiata":  # a roof on six posts, no walls; (the wheelset track at x -77 is gone since #606, the posts stay)
			var w: Dictionary = cfg["wiata"]
			var y := float(w["y"])
			var inset := float(w["inset"])
			var post := float(w["post"])
			Depot6Roofs.aim(zone, r["x0"], r["z0"], r["x1"], r["z1"], y, y + float(w["t"]))
			zone.box(r["x0"], r["x1"], y, y + float(w["t"]), r["z0"], r["z1"], Depot6Roofs.key(zone, "tar"), false)
			var rows := int(w["rows"])
			for i in rows:
				var z: float = r["z0"] + inset + i * (r["z1"] - r["z0"] - 2.0 * inset) / (rows - 1)
				for x in [r["x0"] + inset, r["x1"] - inset]:
					zone.box(x - post / 2.0, x + post / 2.0, 0.0, y, z - post / 2.0, z + post / 2.0, "steel")
		"kontenery":  # two old ribbed containers side by side
			var mx: float = (r["x0"] + r["x1"]) * 0.5
			var ch := float(cfg["containerH"])
			zone.box(r["x0"], mx - 0.15, 0.0, ch, r["z0"], r["z1"], "prop:container")
			zone.box(mx + 0.15, r["x1"], 0.0, ch, r["z0"], r["z1"], "prop:container")
		"dystr":
			zone.box(r["x0"], r["x1"], 0.0, float(cfg["dystrH"]), r["z0"], r["z1"], "steel")
		"trafo":  # a transformer box inside a fence with a 1.2 m gap in the east side
			var tf: Dictionary = cfg["trafo"]
			var ins := float(tf["inset"])
			var ft := float(tf["fenceT"])
			var fh := float(tf["fenceH"])
			var mz: float = (r["z0"] + r["z1"]) * 0.5
			var gate := float(tf["gate"])
			zone.box(r["x0"] + ins, r["x1"] - ins, 0.0, float(tf["box"]), r["z0"] + ins, r["z1"] - ins, "steel")
			var fk := Depot6Sheds.key("fence")  # concrete fence shader (#555): each side is its own object for the shader
			Depot6Sheds.aim(zone, r["x0"], r["z0"], r["x1"], r["z0"] + ft, fh)
			zone.wall("x", r["x0"], r["x1"], r["z0"], r["z0"] + ft, fh, fk)
			Depot6Sheds.aim(zone, r["x0"], r["z1"] - ft, r["x1"], r["z1"], fh)
			zone.wall("x", r["x0"], r["x1"], r["z1"] - ft, r["z1"], fh, fk)
			Depot6Sheds.aim(zone, r["x0"], r["z0"] + ft, r["x0"] + ft, r["z1"] - ft, fh)
			zone.wall("z", r["z0"] + ft, r["z1"] - ft, r["x0"], r["x0"] + ft, fh, fk)
			Depot6Sheds.aim(zone, r["x1"] - ft, r["z0"] + ft, r["x1"], r["z1"] - ft, fh)
			zone.wall("z", r["z0"] + ft, r["z1"] - ft, r["x1"] - ft, r["x1"], fh, fk, [{"a": mz - gate / 2.0, "b": mz + gate / 2.0, "top": fh}])
		_:
			pass  # wegiel is a patch (handled by the caller)

# The three vertical tanks in the bund.
static func tanks(zone: Depot6Zone, tank_list: Array, cfg: Dictionary) -> void:
	for t in tank_list:
		cylinder(zone, t[0], float(cfg["tankVH"]) / 2.0, t[1], t[2], float(cfg["tankVH"]), "y", "rust")

# One brick chimney (0 = boiler house, 1 = foundry cupola), photo bricks running round it (#691).
static func chimney(zone: Depot6Zone, chimneys: Array, i: int, cfg: Dictionary) -> void:
	var c: Array = chimneys[i]
	var h: float = cfg["chimneyH"][i]
	cylinder(zone, c[0], h / 2.0, c[1], c[2], h, "y", WallPhoto.round_skin(c[0], c[1], c[2], h))
