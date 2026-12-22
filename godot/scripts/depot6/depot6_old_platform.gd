# Depot 6 platform furniture (#554): plank benches along the station wall and sodium lamp posts, as in the JS station
# (src/raid/depot2/parts.js bench(), lamps.js addLamps()). Positions and sizes: shells.json oldParts.platform (benches) and
# lamps.json "platform" (lamps). The JS platform is shorter, so one bench and two lamps are added on the 16 m east extension.
# One lamp works (#648): a stronger downward SpotLight3D with hard shadows (lamps.json platform.light), no fake ground pool;
# dead ones are dark, flickering ones are an own node (Depot6LampFlicker) that drags its light with it.
class_name Depot6OldPlatform
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const WOOD := "WOOD_DARK"
const STEEL := "STEEL_DARK"
const DEAD := "flat:CAB_GLASS"  # dark glass of a dead lamp
const GLOW := "SODIUM_LAMP@glow"

# Returns {"benches": [{x, z, y}], "lamps": [{x, z, y, dead, flicker}]} for the tests.
static func build(zone: Depot6Zone, cfg: Dictionary, lamps: Dictionary) -> Dictionary:
	var op: Dictionary = cfg["oldParts"]
	var top := float((op["items"] as Dictionary)["peron"]["h"])
	var out := {"benches": [], "lamps": []}
	var mg := Depot6OldSkin.open("platform")  # benches and posts: one mesh from photos (#713)
	var b: Dictionary = op["bench"]
	var hl := float(b["len"]) / 2.0
	var hd := float(b["halfDepth"])
	for p in b["list"]:
		var x := float(p["x"])
		var z := float(p["z"])
		mg.box(x - hl, x + hl, top + float(b["seatY"][0]), top + float(b["seatY"][1]), z - hd, z + hd, WOOD)
		for s in [-1.0, 1.0]:  # two legs
			var cx: float = x + s * (hl - float(b["legInset"]))
			mg.box(cx - float(b["legHalf"][0]), cx + float(b["legHalf"][0]), top, top + float(b["seatY"][0]), z - float(b["legHalf"][1]), z + float(b["legHalf"][1]), STEEL)
		var bz: float = z + float(b["back"]) * float(b["backOff"])  # back rest towards the building wall (-z)
		mg.box(x - hl, x + hl, top + float(b["backY"][0]), top + float(b["backY"][1]), bz - float(b["backT"]), bz + float(b["backT"]), WOOD)
		zone.collider(x - hl, x + hl, top, top + float(b["colliderH"]), z - hd, z + hd)  # low box: walk round it or hop over
		out["benches"].append({"x": x, "z": z, "y": top})
	var pl: Dictionary = lamps["platform"]
	var light: Dictionary = (pl["light"] as Dictionary).merged({"platform": true})  # make_light tags it, so the cobra count stays the wall lamps
	var m: Dictionary = pl["model"]
	var height := float(m["height"])
	var pw := float(m["poleHalf"])
	var hw := float(m["headHalf"])
	var gw := float(m["glassHalf"])
	for l in pl["lamps"]:
		var x := float(l["x"])
		var z := float(l["z"])
		var dead := bool(l.get("dead", false))
		var flick := bool(l.get("flicker", false))
		mg.box(x - pw, x + pw, top, top + height, z - pw, z + pw, STEEL)
		mg.box(x - hw, x + hw, top + height, top + height + float(m["headT"]), z - hw, z + hw, STEEL)
		zone.collider(x - pw, x + pw, top, top + height, z - pw, z + pw)  # thin pole
		var g0 := top + height - float(m["glassT"])
		if dead:
			zone.merge.box(x - gw, x + gw, g0, top + height, z - gw, z + gw, DEAD)
		elif flick:
			zone.lamp_nodes.append({"pos": Vector3(x, g0 + float(m["glassT"]) / 2.0, z), "size": Vector3(gw * 2.0, float(m["glassT"]), gw * 2.0), "flicker": lamps["flicker"],
				"seed": Depot6HallLamps.hash01(x + 0.3, z),
				"opts": {"lit": (Pal.SODIUM_LAMP as Color).darkened(0.35), "warm": (Pal.BRICK as Color).darkened(0.35), "warmupFor": float(lamps["flicker"]["warmupFor"]), "light": light}})
		else:
			zone.merge.box(x - gw, x + gw, g0, top + height, z - gw, z + gw, GLOW)
			zone.lights.append({"pos": Vector3(x, g0 - 0.03, z), "cfg": light})
		out["lamps"].append({"x": x, "z": z, "y": top, "dead": dead, "flicker": flick})
	Depot6OldSkin.finish(mg, zone, "platform", "PlatformFurniture")
	return out
