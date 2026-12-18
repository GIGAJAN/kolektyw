# Depot 6 stage 6d (#508): the loco shed interior (benches, oil drums, jacks, a removed bogie, workshop annexes; the props come
# from data/depot6/yard.json, zone "shed", placed by Depot6Yard.props with the hall keep-out rules) and the sand tower by the
# sand house (piaskownica): a steel hopper on four legs with a ladder and a swinging chute pointing north to the shed.
# Only the four legs collide. Call before the zones are finished.
class_name Depot6Shed
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# Returns Depot6Yard.props() for the shed zone plus {tower: [Rect2 of each leg], tower_top: y of the lid}.
static func build(zone: Depot6Zone, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array, cfg: Dictionary, old_models: Dictionary) -> Dictionary:
	var res := Depot6Yard.props(zone, "shed", tracks, lv, lh, doors, cfg, old_models)
	var legs := tower(zone, GameData.load_data("depot6/yard")["tower"])
	res["tower"] = legs
	return res

# The sand tower. Returns the leg footprints (the colliders).
static func tower(zone: Depot6Zone, t: Dictionary) -> Array:
	var cx := float(t["x"])
	var cz := float(t["z"])
	var h := float(t["half"])
	var lg := float(t["leg"])
	var top := float(t["legTop"])
	var legs := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = cx + sx * h
			var z: float = cz + sz * h
			zone.box(x - lg / 2.0, x + lg / 2.0, 0.0, top, z - lg / 2.0, z + lg / 2.0, "steel")
			legs.append(Rect2(x - lg / 2.0, z - lg / 2.0, lg, lg))
	for y in [2.0, 4.2]:  # cross braces on all four faces
		zone.box(cx - h, cx + h, y, y + 0.1, cz - h - 0.05, cz - h + 0.05, "steel", false)
		zone.box(cx - h, cx + h, y, y + 0.1, cz + h - 0.05, cz + h + 0.05, "steel", false)
		zone.box(cx - h - 0.05, cx - h + 0.05, y, y + 0.1, cz - h, cz + h, "steel", false)
		zone.box(cx + h - 0.05, cx + h + 0.05, y, y + 0.1, cz - h, cz + h, "steel", false)
	zone.box(cx - h - 0.15, cx + h + 0.15, top, top + 0.15, cz - h - 0.15, cz + h + 0.15, "steel", false)  # ring beam under the hopper
	var hy := top + 0.15
	for layer in t["hopper"]:  # funnel: octagonal prisms, narrow at the bottom (the outlet)
		var y0: float = float(layer[0]) + 0.15
		var y1: float = float(layer[1]) + 0.15
		Depot6HallParts.cyl(zone, cx, cz, y0, y1, float(layer[2]) * 1.08, "STEEL_DARK")
		hy = y1
	Depot6HallParts.cyl(zone, cx, cz, hy - 0.08, hy + 0.04, 1.62, "RUST")  # rusty rim round the top
	zone.box(cx - 0.5, cx + 0.5, hy + 0.04, hy + 0.04 + float(t["lid"]), cz - 0.5, cz + 0.5, "rust", false)  # filler hatch
	# outlet pipe and the swinging chute, pointing north (+z) to the shed
	var ch: Dictionary = t["chute"]
	Depot6HallParts.cyl(zone, cx, cz, float(ch["y0"]) - 0.1, top + 0.25, 0.17, "STEEL_DARK", 6)
	var len := float(ch["len"])
	var w := float(ch["w"]) / 2.0
	var th := float(ch["t"])
	zone.merge.extrude(PackedVector2Array([Vector2(cz, float(ch["y0"])), Vector2(cz + len, float(ch["y1"])), Vector2(cz + len, float(ch["y1"]) - th), Vector2(cz, float(ch["y0"]) - th)]), "x", cx - w, cx + w, zone.palette_name("rust"))
	zone.merge.extrude(PackedVector2Array([Vector2(cz, float(ch["y0"]) + 0.12), Vector2(cz + len, float(ch["y1"]) + 0.12), Vector2(cz + len, float(ch["y1"])), Vector2(cz, float(ch["y0"]))]), "x", cx - w, cx - w + 0.04, zone.palette_name("steel"))
	zone.merge.extrude(PackedVector2Array([Vector2(cz, float(ch["y0"]) + 0.12), Vector2(cz + len, float(ch["y1"]) + 0.12), Vector2(cz + len, float(ch["y1"])), Vector2(cz, float(ch["y0"]))]), "x", cx + w - 0.04, cx + w, zone.palette_name("steel"))
	# ladder on the south face (rails + rungs; visual, not climbable)
	var ld: Dictionary = t["ladder"]
	var lz := cz - h - 0.12
	var hw := float(ld["width"]) / 2.0
	var rl := float(ld["rail"])
	for sx in [-1.0, 1.0]:
		zone.box(cx + sx * hw - rl / 2.0, cx + sx * hw + rl / 2.0, 0.0, float(ld["top"]), lz - rl / 2.0, lz + rl / 2.0, "steel", false)
	var y := 0.4
	while y < float(ld["top"]):
		zone.box(cx - hw, cx + hw, y, y + float(ld["rung"]), lz - 0.015, lz + 0.015, "steel", false)
		y += float(ld["step"])
	return legs
