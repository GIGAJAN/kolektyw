# Depot 6 pipes (#506 stage B): insulated pipe runs on steel portal supports (the pipe bridges of areas.json "PIPES"), round pipe
# pieces, valve wheels and visual-only ladders. Numbers are in data/depot6/foundry_zone.json "pipes". Only the portal posts are
# solid, and only when depot6_yard_props.gd's filter accepts them (never on a road, a door front, a ladder foot or the bund gap).
class_name Depot6Pipes
extends RefCounted

# A round pipe piece (8 sides) along `axis` ("x" or "z") from a to b at fixed c, centre height y. Visual only.
static func pipe(zone: Depot6Zone, axis: String, a: float, b: float, c: float, y: float, r: float, pal: String) -> void:
	var prof := PackedVector2Array()
	for i in 8:
		var an := TAU * i / 8.0
		prof.append(Vector2(c + cos(an) * r, y + sin(an) * r))
	zone.merge.extrude(prof, axis, minf(a, b), maxf(a, b), pal)

# A valve wheel standing on a pipe: a small disc whose axle runs along `norm`.
static func valve(zone: Depot6Zone, x: float, y: float, z: float, norm: String) -> void:
	Depot6HallParts.disc(zone, x, y, z, norm, 0.22, 0.05, "OXIDE_RED")
	zone.merge.box(x - 0.03, x + 0.03, y - 0.3, y, z - 0.03, z + 0.03, "STEEL_DARK")

# Underside of the lowest part of a route (beam or pipe), for the clearance rule.
static func underside(route: Dictionary, k: Dictionary) -> float:
	var beam := 0.0 if (route["posts"] as Array).is_empty() else float(k["beam"])
	return float(route["top"]) - 2.0 * float(route["r"]) - beam

# The plan rectangle a route covers (pipes + a little), for road crossing tests.
static func footprint(route: Dictionary) -> Rect2:
	var lanes: Array = route["lanes"]
	var lo := 1e9
	var hi := -1e9
	for l in lanes:
		lo = minf(lo, float(l))
		hi = maxf(hi, float(l))
	var r := float(route["r"])
	var a := minf(float(route["a"]), float(route["b"]))
	var b := maxf(float(route["a"]), float(route["b"]))
	var c := float(route["c"])
	if route["axis"] == "x":
		return Rect2(a, c + lo - r, b - a, hi - lo + 2.0 * r)
	return Rect2(c + lo - r, a, hi - lo + 2.0 * r, b - a)

# One route: pipes with insulation bands, and a steel portal (beam + two posts) at each `posts` position.
# `accept` is a Callable(rect: Rect2, id: String) -> bool from the yard filter; a refused post is dropped (and counted there).
static func route(zone: Depot6Zone, rt: Dictionary, k: Dictionary, accept: Callable) -> int:
	var axis := String(rt["axis"])
	var a := float(rt["a"])
	var b := float(rt["b"])
	var c := float(rt["c"])
	var r := float(rt["r"])
	var yc := float(rt["top"]) - r
	var n := 0
	for l in rt["lanes"]:
		pipe(zone, axis, a, b, c + float(l), yc, r, String(rt["pal"]))
		var t := minf(a, b) + 0.8
		while t < maxf(a, b) - 0.4:  # a band of darker insulation every bandEvery m
			pipe(zone, axis, t, t + 0.18, c + float(l), yc, r + 0.03, String(rt["band"]))
			t += float(k["bandEvery"])
		if rt.has("down"):  # its end `a` bends down into the roof below, with a collar where it goes in
			var at := Vector2(a, c + float(l)) if axis == "x" else Vector2(c + float(l), a)
			var ring := PackedVector2Array()
			for i in 8:
				ring.append(at + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * (r + 0.02))
			zone.merge.prism(ring, float(rt["down"]), yc + r + 0.02, String(rt["pal"]))
		n += 1
	var beam_t := float(k["beam"])
	var y_beam1 := float(rt["top"]) - 2.0 * r
	var y_beam0 := y_beam1 - beam_t
	var hw := float(rt["halfW"])
	var post := float(k["post"])
	var lo := 1e9
	var hi := -1e9
	for l in rt["lanes"]:
		lo = minf(lo, float(l))
		hi = maxf(hi, float(l))
	for p in rt["posts"]:
		var pp := float(p)
		# posts stand beside the outer pipes: at c + lo - hw .. and c + hi + hw
		var sides := [c + lo - hw, c + hi + hw]
		var rects: Array[Rect2] = []
		for sd in sides:
			if axis == "x":
				rects.append(Rect2(pp - post / 2.0, float(sd) - post / 2.0, post, post))
			else:
				rects.append(Rect2(float(sd) - post / 2.0, pp - post / 2.0, post, post))
		var ok := true
		for q in rects:
			if not accept.call(q, "%s post" % String(rt["id"])):
				ok = false
		if not ok:
			continue
		for q in rects:
			zone.box(q.position.x, q.end.x, 0.0, y_beam0, q.position.y, q.end.y, "steel")
		if axis == "x":
			zone.merge.box(pp - 0.15, pp + 0.15, y_beam0, y_beam1, rects[0].position.y, rects[1].end.y, "STEEL_DARK")
		else:
			zone.merge.box(rects[0].position.x, rects[1].end.x, y_beam0, y_beam1, pp - 0.15, pp + 0.15, "STEEL_DARK")
		n += 1
	return n

# A ladder drawn only (rails + rungs, no collider): rungs span z, the ladder faces +x; its plane is at x = plane.
static func ladder_visual(zone: Depot6Zone, rect: Dictionary, to: float, plane: float, wall_x: float) -> void:
	var z0 := float(rect["z0"]) + 0.05
	var z1 := float(rect["z1"]) - 0.05
	var rail := 0.05
	zone.merge.box(plane - 0.04, plane + 0.04, 0.0, to, z0 - rail, z0 + rail, "STEEL_DARK")
	zone.merge.box(plane - 0.04, plane + 0.04, 0.0, to, z1 - rail, z1 + rail, "STEEL_DARK")
	var y := 0.3
	while y < to:
		zone.merge.box(plane - 0.025, plane + 0.025, y - 0.02, y + 0.02, z0, z1, "RUST")
		y += 0.3
	var wx := wall_x
	if absf(wx - plane) > 0.1:  # stand-off brackets to the wall, every 3 m
		var by := 1.0
		while by < to:
			for zz in [z0, z1]:
				zone.merge.box(minf(plane, wx), maxf(plane, wx), by - 0.03, by + 0.03, float(zz) - 0.03, float(zz) + 0.03, "STEEL_DARK")
			by += 3.0
