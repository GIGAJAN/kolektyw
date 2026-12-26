# Depot 6 (#478): sodium "cobra" street lamps bolted to building walls: wall plate, bent pipe arm, an elongated cobra housing and a
# glowing glass underneath, plus a real SpotLight3D with hard shadows, tilted towards its own wall (#693, DEPOT6_BUILD.md 3.7).
# Most lamps are merged into the zone of their building; the few 'alive' ones keep their glass as an own node (Depot6LampFlicker:
# stutter, drop-out, slow warm-up from brick pink), and so do the "wake" ones, dead until the depot wakes up (#1131). Numbers and the lamp list: data/depot6/lamps.json. Reference: src/raid/depotLamp.js.
class_name Depot6CobraLamps
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const STEEL := "STEEL_DARK"
const HOUSING := "CONCRETE_DARK"
const GLOW := "SODIUM_LAMP@glow"
const POOL_Y := 0.1  # above ground patches 0.05, roads 0.07, paths 0.09 (depot6_ground.gd)

# Wall side -> the way the lamp looks (out of the wall), as (x, z).
static func out_of(side: String) -> Vector2:
	match side:
		"W": return Vector2(-1, 0)
		"E": return Vector2(1, 0)
		"S": return Vector2(0, -1)
		_: return Vector2(0, 1)

# The point of the rect's wall face where the plate sits.
static func wall_point(r: Dictionary, side: String, at: float) -> Vector2:
	match side:
		"W": return Vector2(float(r["x0"]), at)
		"E": return Vector2(float(r["x1"]), at)
		"S": return Vector2(at, float(r["z0"]))
		_: return Vector2(at, float(r["z1"]))

# Builds every lamp of lamps.json. rects = the wall rectangles (Depot6Walls.rects_of), zone_of(id) -> Depot6Zone.
# Returns one record per lamp: {id, side, x, z (plate point on the wall face), y, out, dead, flicker, wake (alertness level that lights it, 0 = never)}.
static func build(lamps: Dictionary, rects: Array, zone_of: Callable) -> Array:
	var recs: Array = []
	var m: Dictionary = lamps["model"]
	for l in lamps["lamps"]:
		var r := _rect(rects, String(l["id"]), int(l.get("part", 0)))
		if r.is_empty():
			push_warning("depot6 cobra lamp: no rect for " + String(l["id"]))
			continue
		var side := String(l["side"])
		var p := wall_point(r, side, float(l["at"]))
		var fk := bool(l.get("flicker", false))
		var wake := int(l.get("wake", 0))  # starts dead whatever the hash says
		var dead := wake > 0 or not fk and Depot6HallLamps.hash01(p.x, p.y) < float(lamps["dead"])
		var zone: Depot6Zone = zone_of.call(String(l["id"]))
		_lamp(zone, p, out_of(side), float(l["y"]), m, lamps, dead, fk, light_of(l, lamps["light"]), wake)
		recs.append({"id": l["id"], "side": side, "x": p.x, "z": p.y, "y": float(l["y"]), "out": out_of(side), "dead": dead, "flicker": fk, "wake": wake})
	return recs

# A lamp's light: its own numbers over the common ones. A lamp hung low reaches less far, in proportion to its height.
static func light_of(lamp: Dictionary, common: Dictionary) -> Dictionary:
	var own: Dictionary = lamp.get("light", {})
	var cfg := own.merged(common).merged({"wall": -out_of(String(lamp["side"]))})
	if not own.has("range"):
		cfg["range"] = maxf(float(common["minRange"]), float(common["range"]) * minf(1.0, float(lamp["y"]) / float(common["fullHeight"])))
	return cfg

static func _rect(rects: Array, id: String, part: int) -> Dictionary:
	for r in rects:
		if r["id"] == id and int(r["idx"]) == part:
			return r
	return {}

static func _lamp(zone: Depot6Zone, p: Vector2, out: Vector2, y: float, m: Dictionary, lamps: Dictionary, dead: bool, flicker: bool, light: Dictionary, wake: int) -> void:
	var along := Vector2(out.y, out.x)
	var mg := zone.merge
	# local frame: a along the wall, o out from the wall
	var box := func(a0: float, a1: float, o0: float, o1: float, y0: float, y1: float, col: String) -> void:
		var p0 := p + out * o0 + along * a0
		var p1 := p + out * o1 + along * a1
		mg.box(minf(p0.x, p1.x), maxf(p0.x, p1.x), y0, y1, minf(p0.y, p1.y), maxf(p0.y, p1.y), col)
	var pw := float(m["plateW"]) / 2.0
	var ph := float(m["plateH"]) / 2.0
	var pt := float(m["plateT"])
	var pipe := float(m["pipe"]) / 2.0
	var out_len := float(m["armOut"])
	var rise := float(m["rise"])
	box.call(-pw, pw, 0.0, pt, y - ph, y + ph, STEEL)  # wall plate
	var knee := out_len * 0.8
	box.call(-pipe, pipe, pt, knee, y - pipe, y + pipe, STEEL)  # bent pipe: out, up, out again
	box.call(-pipe, pipe, knee - pipe * 2.0, knee, y - pipe, y + rise + pipe, STEEL)
	box.call(-pipe, pipe, knee - pipe * 2.0, out_len, y + rise - pipe, y + rise + pipe, STEEL)
	var h0 := out_len - 0.2  # cobra head: long housing along the arm, lid on top, glass underneath
	var hl := float(m["headL"])
	var hw := float(m["headW"]) / 2.0
	var hy0 := y + rise - 0.12
	var hy1 := hy0 + float(m["headH"])
	box.call(-hw, hw, h0, h0 + hl, hy0, hy1, HOUSING)
	box.call(-hw + 0.02, hw - 0.02, h0 + 0.03, h0 + hl - 0.03, hy1, hy1 + 0.04, STEEL)
	var gw := float(m["glassW"]) / 2.0
	var gl := float(m["glassL"])
	var gt := float(m["glassT"])
	var g0 := h0 + (hl - gl) / 2.0
	var centre := p + out * (g0 + gl / 2.0)
	if dead and wake == 0:
		box.call(-gw, gw, g0, g0 + gl, hy0 - gt, hy0, STEEL)  # dull dead glass
		return
	if flicker or wake > 0:  # own mesh: toggled by Depot6LampFlicker
		var timing: Dictionary = lamps["waking"] if wake > 0 else lamps["flicker"]
		var sz := Vector3(gl, gt, gw * 2.0) if absf(out.x) > 0.5 else Vector3(gw * 2.0, gt, gl)
		zone.lamp_nodes.append({"pos": Vector3(centre.x, hy0 - gt / 2.0, centre.y), "size": sz, "flicker": timing, "seed": Depot6HallLamps.hash01(p.x + 0.3, p.y),
			"opts": {"lit": (Pal.SODIUM_LAMP as Color).darkened(0.35), "warm": (Pal.BRICK as Color).darkened(0.35), "warmupFor": float(timing["warmupFor"]), "wake": wake}})
	else:
		box.call(-gw, gw, g0, g0 + gl, hy0 - gt, hy0, GLOW)
	# the real light starts just under the glass, so the lamp's own housing cannot shade it
	var lp := Vector3(centre.x, hy0 - gt - 0.03, centre.y)
	if flicker or wake > 0:
		if wake > 0:  # not counted among the working wall lamps ("cobra") while it sleeps
			light["tag"] = "waking_lamp"
		zone.lamp_nodes[zone.lamp_nodes.size() - 1]["opts"]["light"] = light
	else:
		zone.lights.append({"pos": lp, "cfg": light})

# An orange spot (hard shadows if cfg "shadow") looking down (-Z turned to -Y), leaning towards the wall by cfg "tilt". cfg = lamps.json "light". Fades out with distance.
static func make_light(cfg: Dictionary) -> SpotLight3D:
	var sl := SpotLight3D.new()
	sl.set_meta(String(cfg.get("tag", "platform_lamp" if cfg.get("platform", false) else "cobra")), true)  # the test finds the lights by this (sibling names get renamed); platform lamps (#554) are counted apart
	sl.rotation_degrees = Vector3(-90, 0, 0)
	var tilt := deg_to_rad(float(cfg.get("tilt", 0.0)))
	if tilt > 0.0:  # turned from straight down towards its wall (#660); wall = (x, z) direction to it
		var w: Vector2 = cfg.get("wall", Vector2(0, 1))
		sl.basis = Basis.looking_at(Vector3(w.x * sin(tilt), -cos(tilt), w.y * sin(tilt)), Vector3(w.x, 0, w.y))
	sl.light_color = cfg.get("color", Pal.SODIUM_LAMP)  # mercury hall lamps bring their own (#637)
	sl.light_energy = float(cfg["energy"])
	sl.spot_range = float(cfg["range"])
	sl.spot_angle = float(cfg["angle"])
	sl.spot_attenuation = float(cfg["attenuation"])
	sl.spot_angle_attenuation = float(cfg["angleAttenuation"])
	sl.shadow_enabled = bool(cfg.get("shadow", false))
	sl.shadow_blur = 0.0  # hard shadow edges
	sl.distance_fade_enabled = true
	sl.distance_fade_begin = float(cfg["fadeBegin"])
	sl.distance_fade_length = float(cfg["fadeLength"])
	sl.distance_fade_shadow = float(cfg.get("fadeShadow", sl.distance_fade_shadow))
	return sl
