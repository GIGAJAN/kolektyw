# See-through steel windows of the depot 6 foundry, in the look of the other halls (depot6_steel_windows.gd): a real hole in the wall
# MESH (the collider stays whole: glass is hard), a recessed steel frame, dirty glass that lets the moon in. Only the windows named in
# shells.json "foundry" -> "seeThrough" are built here; the others are still the painted ones of Depot6Foundry._window.
# The arch is two straight slopes: the hole is a rectangle up to the arch top and its two upper corners are filled with wall again.
# Numbers: shells.json "foundry" -> "glass", which overrules "steelWindow".
class_name Depot6FoundryGlass
extends RefCounted

const ID := "odlewnia"

static var records: Array = []  # what was built, for the test: {side, axis, c, out, a0, a1, y0, yt, rise, nc, nr, broken, painted, sash}

# Is this entry of "foundry".windows a see-through one?
static func is_open(f: Dictionary, wd: Array) -> bool:
	return _named(f.get("seeThrough", []), wd)

static func _named(list: Array, wd: Array) -> bool:
	for k: Array in list:
		# E has two walls with windows at the same z: there the third number is the wall face
		if k[0] == wd[0] and absf(float(k[1]) - float(wd[2])) < 0.05 and (k.size() < 3 or absf(float(k[2]) - float(wd[1])) < 0.05):
			return true
	return false

static func _open_ones(f: Dictionary) -> Array:
	return (f["windows"] as Array).filter(func(wd: Array) -> bool: return is_open(f, wd))

static func _rise(f: Dictionary, wd: Array) -> float:
	if int(wd[6]) != 1:
		return 0.0
	return float(wd[7]) if wd.size() > 7 else float(f["window"]["archRise"])

# The holes of one wall segment, in the shape of Depot6Facade.plan_windows (kind "steel" = cut out of the wall).
static func plan(s: Dictionary, cfg: Dictionary) -> Array:
	if s["r"]["id"] != ID or not s["kind"] in ["outer", "step"]:
		return []
	var f: Dictionary = cfg["foundry"]
	var out := []
	for wd: Array in _open_ones(f):
		var hw := float(wd[3]) * 0.5
		if s["axis"] == ("z" if wd[0] in ["W", "E"] else "x") and absf(float(wd[1]) - float(s["c"])) < 0.3 and (s["kind"] != "outer" or s["side"] == wd[0]) \
				and float(wd[2]) - hw > float(s["a0"]) and float(wd[2]) + hw < float(s["a1"]):
			out.append({"a0": float(wd[2]) - hw, "a1": float(wd[2]) + hw, "y0": float(wd[4]), "y1": float(wd[5]) + _rise(f, wd), "kind": "steel", "foundry": true})
	return out

# Points on the wall line: near them the hall behind the glass must be drawn (Depot6Cells).
static func openings(cfg: Dictionary, id: String) -> Array:
	if id != ID:
		return []
	return _open_ones(cfg["foundry"]).map(func(wd: Array) -> Vector2:
		return Vector2(wd[1], wd[2]) if wd[0] in ["W", "E"] else Vector2(wd[2], wd[1]))

static func build(zone: Depot6Zone, cfg: Dictionary, wd: Array) -> void:
	var f: Dictionary = cfg["foundry"]
	var old: Dictionary = f["window"]
	var SW: Dictionary = (cfg["steelWindow"] as Dictionary).merged(f["glass"], true)
	SW["brokenShare"] = 0.0  # here a fixed small number of panes is broken, never one of the sash
	var fr := Depot6Foundry._frame(String(wd[0]), float(wd[1]))
	var s := {"side": wd[0], "axis": "z" if wd[0] in ["W", "E"] else "x", "c": float(wd[1]), "T": float(cfg["wallT"])}
	var a0 := float(wd[2]) - float(wd[3]) * 0.5
	var a1 := float(wd[2]) + float(wd[3]) * 0.5
	var am := float(wd[2])
	var y0 := float(wd[4])
	var yt := float(wd[5])
	var rise := _rise(f, wd)
	var top := func(a: float) -> float: return yt + rise * (1.0 - absf(a - am) / (am - a0))  # the arch line
	var brick := Depot6Foundry._brick(String(wd[0]), float(wd[1]), am)
	_masonry(zone, fr, s, cfg, old, brick, a0, a1, am, y0, yt, rise)

	# pane grid: columns in threes, so the thick bars can stand at the thirds
	var nc := 3 * maxi(1, roundi((a1 - a0) / (3.0 * float(SW["paneW"]))))
	var nr := maxi(1, roundi((yt - y0) / float(SW["paneH"])))
	if nc * nr < int(SW["small"]["under"]):  # few panes: as many broken ones as in a big window would be half of it
		SW.merge(SW["small"], true)
	var pw := (a1 - a0) / nc
	var ph := (yt - y0) / nr
	var third := nc / 3
	var thick_rows := int(SW["thickEvery"])
	var rc := float(SW["recess"])
	var fw := float(SW["frameW"])
	var fd := float(SW["frameD"])
	var bd := float(SW["barD"])
	var td := float(SW["thickD"])
	var oc := -(rc + fd * 0.5)  # glass plane
	var steel := "steel"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(SW["seed"]), wd[0], roundi(float(wd[1]) * 10.0), roundi(am * 10.0)])

	# the tilted sash: middle third, hinged on the lower thick bar, so its top stays clear of the walkway inside (deck at 7 m)
	var sr := int(SW["sashRows"])
	SW["sashCols"] = third
	var sash := Rect2i()
	if third >= 2 and nr >= 2 * thick_rows + 1 and rng.randf() < float(SW["sashShare"]) and not _named(SW["shut"], wd):
		sash = Rect2i(third, thick_rows, third, sr)

	# ---- frame: two posts, the foot and the head that follows the arch ----
	Depot6Foundry._ext(zone, fr, PackedVector2Array([Vector2(a0, y0), Vector2(a0 + fw, y0), Vector2(a0 + fw, top.call(a0 + fw) - fw), Vector2(a0, yt - fw)]), -rc, -rc - fd, steel)
	Depot6Foundry._ext(zone, fr, PackedVector2Array([Vector2(a1, y0), Vector2(a1 - fw, y0), Vector2(a1 - fw, top.call(a1 - fw) - fw), Vector2(a1, yt - fw)]), -rc, -rc - fd, steel)
	Depot6Facade._b(zone, s, a0 + fw, a1 - fw, y0, y0 + fw, -rc, -rc - fd, steel)
	Depot6Foundry._ext(zone, fr, PackedVector2Array([Vector2(a0, yt - fw), Vector2(am, yt + rise - fw), Vector2(am, yt + rise), Vector2(a0, yt)]), -rc, -rc - fd, steel)
	Depot6Foundry._ext(zone, fr, PackedVector2Array([Vector2(a1, yt - fw), Vector2(am, yt + rise - fw), Vector2(am, yt + rise), Vector2(a1, yt)]), -rc, -rc - fd, steel)
	# ---- bars: [half width, depth], thick at the thirds and every few rows ----
	for i in range(1, nc):
		var x := a0 + i * pw
		var heavy := i % third == 0
		var hw := float(SW["thickW"] if heavy else SW["barW"]) * 0.5
		var d := td if heavy else bd
		var o0 := oc + d * 0.5
		var head: float = top.call(x) - fw * 0.5  # its end is hidden in the head of the frame
		if sash.has_area() and i > sash.position.x and i < sash.end.x:
			Depot6Facade._b(zone, s, x - hw, x + hw, y0 + fw, y0 + sash.position.y * ph, o0, o0 - d, steel)
			Depot6Facade._b(zone, s, x - hw, x + hw, y0 + sash.end.y * ph, head, o0, o0 - d, steel)
		else:
			Depot6Facade._b(zone, s, x - hw, x + hw, y0 + fw, head, o0, o0 - d, steel)
	for j in range(1, nr):
		var y := y0 + j * ph
		var heavy := j % thick_rows == 0
		var hw := float(SW["thickW"] if heavy else SW["barW"]) * 0.5
		var d := td if heavy else bd
		var o0 := oc + d * 0.5
		if sash.has_area() and j > sash.position.y and j < sash.end.y:
			Depot6Facade._b(zone, s, a0 + fw, a0 + sash.position.x * pw, y - hw, y + hw, o0, o0 - d, steel)
			Depot6Facade._b(zone, s, a0 + sash.end.x * pw, a1 - fw, y - hw, y + hw, o0, o0 - d, steel)
		else:
			Depot6Facade._b(zone, s, a0 + fw, a1 - fw, y - hw, y + hw, o0, o0 - d, steel)

	# ---- glass ----
	var broken := {}
	var painted := {}
	var n_broken := rng.randi_range(int(SW["brokenPanes"][0]), int(SW["brokenPanes"][1]))
	var n_painted := rng.randi_range(int(SW["paintedPanes"][0]), int(SW["paintedPanes"][1]))
	while broken.size() + painted.size() < n_broken + n_painted:
		var c := Vector2i(rng.randi_range(0, nc - 1), rng.randi_range(0, nr - 2))  # not the row under the arch: its panes are not square
		if sash.has_point(c) or broken.has(c) or painted.has(c):
			continue
		if broken.size() < n_broken:
			broken[c] = true
		else:
			painted[c] = true
	var g := Depot6SteelWindows._bucket(zone, Depot6SteelWindows.META_GLASS)
	var out := Depot6SteelWindows._out_normal(s)
	var glass: Color = Palette.GLASS_DIRTY
	var wid := absi(rng.seed) % 100003
	var seed := int(SW["seed"])
	for j in nr:
		for i in nc:
			var cell := Vector2i(i, j)
			var pa := a0 + i * pw
			var pb := pa + pw
			var ya := y0 + j * ph
			var yb := ya + ph
			if sash.has_point(cell):
				continue  # _sash draws these
			if broken.has(cell):
				if rng.randf() < float(SW["shardShare"]):
					_shard(g, s, SW, rng, glass, out, pa, pb, ya, yb, oc)
				continue
			if painted.has(cell):
				Depot6Facade._b(zone, s, pa, pb, ya, yb, oc + 0.005, oc - 0.005, "plaster" if rng.randf() < float(SW["paintPlasterShare"]) else "paintGreen")
				continue
			Depot6SteelWindows._glass_pane(g, s, SW, glass, wid, i, j, nr, pa, pb, ya, yb, oc, out, seed)
			if j == nr - 1 and rise > 0.0:  # the same pane runs on up to the arch, in two parts where the peak is over its middle
				var col := Depot6SteelWindows._pane_color(SW, glass, wid, i, j, nr, seed)
				var cuts := [pa, am, pb] if am > pa + 0.01 and am < pb - 0.01 else [pa, pb]
				for k in cuts.size() - 1:
					var p := func(a: float, y: float) -> Vector3: return Depot6SteelWindows._p(s, a, oc, y)
					Depot6SteelWindows._quad(g, p.call(cuts[k + 1], yt), p.call(cuts[k + 1], top.call(cuts[k + 1])), p.call(cuts[k], top.call(cuts[k])), p.call(cuts[k], yt), out, col)
	if sash.has_area():
		var deg := rng.randf_range(float(SW["sashMinDeg"]), float(SW["sashMaxDeg"]))
		Depot6SteelWindows._sash(zone, s, SW, a0 + sash.position.x * pw, a0 + sash.end.x * pw, y0 + sash.position.y * ph, y0 + sash.end.y * ph, deg, rc + fd * 0.5, out, wid)
	_face_out(g)
	records.append({"side": wd[0], "axis": s["axis"], "c": s["c"], "out": fr["n"], "a0": a0, "a1": a1, "y0": y0, "yt": yt, "rise": rise,
		"nc": nc, "nr": nr, "broken": broken.keys(), "painted": painted.keys(), "sash": sash})

# The glass is drawn from both sides, and Godot turns the normal round on the back of a triangle: with the corners in the wrong order the
# torch lights a pane only from the side it does not stand on (west and north walls), and the glass is black. So the order follows the normal.
static func _face_out(g: Dictionary) -> void:
	var v: Array = g["v"]
	for i in range(0, v.size(), 3):
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(g["n"][i]) > 0.0:
			var keep: Vector3 = v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = keep

# Sills, the brick band over the arch, and the two corners of the hole over the arch line: photo brick outside, the hall's old brick inside.
static func _masonry(zone: Depot6Zone, fr: Dictionary, s: Dictionary, cfg: Dictionary, old: Dictionary, brick: String, a0: float, a1: float, am: float, y0: float, yt: float, rise: float) -> void:
	var SW: Dictionary = (cfg["steelWindow"] as Dictionary).merged(cfg["foundry"]["glass"], true)
	var rc := float(SW["recess"])
	var inner := rc + float(SW["frameD"])
	var T := float(s["T"])
	Depot6Foundry._b(zone, fr, a0 - 0.1, a1 + 0.1, y0 - float(old["sillH"]), y0, 0.0, float(old["sillOut"]), brick)
	var so := float(SW["sillOut"])
	var st := float(SW["sillT"])
	Depot6Facade._b(zone, s, a0 - 0.04, a1 + 0.04, y0, y0 + st, -rc, so, String(SW["sillColor"]))
	Depot6Facade._b(zone, s, a0 - 0.04, a1 + 0.04, y0 - 0.03, y0, so - 0.015, so, String(SW["sillColor"]))
	Depot6Facade._b(zone, s, a0, a1, y0, y0 + float(SW["innerSillH"]), -inner, -(T + float(SW["innerSillOut"])), "concrete")
	if rise <= 0.0:
		return
	var up := float(old["archBand"])
	Depot6Foundry._ext(zone, fr, PackedVector2Array([Vector2(a0, yt), Vector2(am, yt + rise), Vector2(a1, yt),
		Vector2(a1, yt + up), Vector2(am, yt + rise + up), Vector2(a0, yt + up)]), 0.0, float(old["glassOut"]), brick)
	var inside := WallPhoto.INSIDE
	for w: Dictionary in WallPhoto.walls:
		if w["id"] == ID and w["side"] == s["side"] and absf(float(w["c"]) - float(s["c"])) < 0.5 and am > float(w["a0"]) and am < float(w["a1"]):
			inside = w["inside"]
			zone.merge.wall_data = Vector2(float(w["h"]), float(hash(ID) % 1000) / 1000.0)  # the wall's own top and building seed: its dirt runs on over the corner
	for a: float in [a0, a1]:
		var tri := PackedVector2Array([Vector2(a, yt), Vector2(a, yt + rise), Vector2(am, yt + rise)])
		Depot6Foundry._ext(zone, fr, tri, 0.0, -(T - WallPhoto.SKIN), brick)
		Depot6Foundry._ext(zone, fr, tri, -(T - WallPhoto.SKIN), -T, inside)
	zone.merge.wall_data = Vector2(INF, 0.5)

# A piece of glass left in one corner of a broken pane.
static func _shard(g: Dictionary, s: Dictionary, SW: Dictionary, rng: RandomNumberGenerator, glass: Color, out: Vector3, pa: float, pb: float, ya: float, yb: float, oc: float) -> void:
	var left := rng.randf() < 0.5
	var low := rng.randf() < 0.7
	var a := pa if left else pb
	var y := ya if low else yb
	var col := glass
	col.a = float(SW["glassAlphaLow"])
	Depot6SteelWindows._tri(g, Depot6SteelWindows._p(s, a, oc, y), Depot6SteelWindows._p(s, a + (pb - pa) * (0.6 if left else -0.6), oc, y),
		Depot6SteelWindows._p(s, a, oc, y + (yb - ya) * (0.5 if low else -0.5)), out, col)
