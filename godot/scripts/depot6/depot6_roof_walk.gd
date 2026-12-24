# Depot 6: the sawtooth roof over the halls as a place you walk on. depot6_roofs.gd draws it; this file makes it solid and puts a
# short steel ladder on the glazed face of every tooth, so from the top of drHal (halls/warsztaty/levels.json) you can cross all of it.
# Only roof groups with "walk" in shells.json roofGroups: {ladderX: x of the row of ladders, foot: from the glazing line to the
# climbing line, exit: from the glazing line back onto the slope, where you step off}. Test: test/depot6_roof_walk_test.gd.
# "hatches" [[x, z of the glazing line], ...]: skylights that stand open, the way up from the crane walkways (#612). The ladder and
# the landing under each are data too: drSwW / podSwW and drSwL / podSwL in halls/halaWag and halaLok levels.json.
class_name Depot6RoofWalk
extends RefCounted

# Height of the walked surface at z, for a tooth that starts (valley) at za.
static func slope_y(h: float, za: float, z: float, pitch: float, cfg: Dictionary) -> float:
	var t := float(cfg["roofFlatT"])
	return h + t + (float(cfg["saw"]["rise"]) - t) * (z - za) / pitch

static func hatches(group: Dictionary) -> Array:
	return (group.get("walk", {}) as Dictionary).get("hatches", [])

# xs = the glazing bars (mullions) of the line at zb. Returns the spans [bar, next bar] that stand open there, from west to east.
static func open_spans(list: Array, zb: float, xs: Array[float]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in range(xs.size() - 1):
		for q in list:
			if absf(float(q[1]) - zb) < 0.3 and float(q[0]) > xs[k] and float(q[0]) < xs[k + 1]:
				out.append(Vector2(xs[k], xs[k + 1]))
	return out

# Colliders of one roof strip: per tooth a tilted slab, the glazed face (solid also where a pane is missing, or you would
# drop 10 m into the hall) and the gutter kerb at its foot.
static func colliders(zone: Depot6Zone, r: Dictionary, tt: Dictionary, cfg: Dictionary, open := []) -> void:
	var t := float(cfg["roofFlatT"])
	var h: float = r["h"]
	var x0: float = r["x0"]
	var x1: float = r["x1"]
	var pitch: float = tt["pitch"]
	var up := float(cfg["saw"]["rise"]) - t
	var a := atan2(up, pitch)
	var length := Vector2(pitch, up).length()
	var thick := t * cos(a)  # the drawn skin is t thick measured upright
	for i in int(tt["n"]):
		var za: float = float(r["z0"]) + i * pitch
		var zb := za + pitch
		# middle of the walked surface, then half the thickness down along its normal
		var c := Vector2(za + pitch * 0.5, h + t + up * 0.5) + Vector2(sin(a), -cos(a)) * thick * 0.5
		zone.collider(x0, x1, c.y - thick * 0.5, c.y + thick * 0.5, c.x - length * 0.5, c.x + length * 0.5, 0.0, -a)
		var from := x0
		for o: Vector2 in open_spans(open, zb, Depot6Roofs.mullions(x0, x1, float(r["T"]), cfg)):  # an open skylight: free above the kerb and under the head beam
			zone.collider(from, o.x, h, h + t + up, zb - 0.05, zb + 0.07)
			zone.collider(o.x, o.y, h + float(cfg["saw"]["rise"]) - t - float(cfg["saw"]["beamH"]), h + t + up, zb - 0.05, zb + 0.07)
			from = o.y
		zone.collider(from, x1, h, h + t + up, zb - 0.05, zb + 0.07)
		zone.collider(x0, x1, h, h + t + float(cfg["saw"]["kerbH"]), zb - 0.05, zb + 0.15)

# A ladder on every glazed face that has roof on both sides. `strips` = what Depot6Roofs.group_roofs returned.
# The outer face at the north end has none: drHal comes up there.
static func ladders(parent: Node3D, strips: Array, cfg: Dictionary) -> Array:
	var out := []
	var holder := Node3D.new()
	holder.name = "RoofLadders"
	parent.add_child(holder)
	for g in cfg.get("roofGroups", []):
		if not g.has("walk"):
			continue
		var w: Dictionary = g["walk"]
		var x := float(w["ladderX"])
		var teeth := []  # [za, pitch, h] from south to north
		for r in strips:
			if r["id"] != g["id"] or x < float(r["x0"]) or x > float(r["x1"]):
				continue
			var tt := Depot6Roofs.teeth(float(r["z1"]) - float(r["z0"]), cfg, float(g.get("pitch", cfg["saw"]["pitch"])))
			for i in int(tt["n"]):
				teeth.append([float(r["z0"]) + i * float(tt["pitch"]), float(tt["pitch"]), float(r["h"])])
		teeth.sort_custom(func(a, b): return a[0] < b[0])
		for i in range(teeth.size() - 1):
			var lo: Array = teeth[i + 1]
			var hi: Array = teeth[i]
			var zb: float = lo[0]
			if absf(float(hi[0]) + float(hi[1]) - zb) > 0.01:
				continue  # a gap between two roofs
			var fz := zb + float(w["foot"])
			var ez := zb - float(w["exit"])
			var base := Vector3(x, slope_y(lo[2], zb, fz, lo[1], cfg), fz)
			var exit := Vector3(x, slope_y(hi[2], hi[0], ez, hi[1], cfg), ez)
			var top := slope_y(hi[2], hi[0], zb, hi[1], cfg)
			var l := Ladder.make(holder, base, top, Vector3(0, 0, -1), exit)
			Depot6GalleryPhoto.ladder(l)
			out.append({"base": base, "top": top, "exit": exit, "node": l})
	return out
