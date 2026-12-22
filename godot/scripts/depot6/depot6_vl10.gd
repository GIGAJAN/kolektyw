# The VL10 (ВЛ10) electric locomotive under repair in the depot 6 loco hall (#494), numbers in data/depot6/vl10.json.
# Two identical sections on track t6. Section A (west) stands on its bogies with two side panels and a roof hatch taken off;
# section B (east) is lifted 0.5 m on four jacks, its east bogie rolled out onto the rails beside the pit end.
# Colliders: NOT one box from the floor (that would close the inspection pit under the loco): one box per body from its
# underside up, one per bogie / jack, the motor stand and the trestles. Parts live in depot6_vl10_parts.gd.
class_name Depot6VL10
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Fr := Depot6VL10Parts.Fr

static var label_zone: Depot6Zone  # the hall zone the plates belong to
static var labels: Array = []  # number plates for Label3D: [{pos, yaw, text, size, pixel}], attached by attach_labels() after zone.finish()

# Builds the loco into the zone of the hall the track belongs to. Returns what the test needs.
static func build(zone_for: Callable, track_list: Array, cfg: Dictionary) -> Dictionary:
	labels = []
	var d := GameData.load_data("depot6/vl10")
	var tr: Variant = Depot6Tracks.find(track_list, String(d["track"]))
	if tr == null:
		push_error("depot6 vl10: no track %s" % d["track"])
		return {}
	var at := Depot6Tracks.at(Depot6Tracks.vec_pts(tr["pts"]), float(d["s"]))
	var c: Vector2 = at[0]
	var zone: Depot6Zone = zone_for.call(tr.get("host"))
	label_zone = zone
	var rt := float(cfg["tracks"]["railTop"])
	var fl := float(cfg["floorH"])
	var half := float(d["sec"]["half"])
	var col: Dictionary = d["colour"]
	var rects: Array[Rect2] = []
	var info := {"rt": rt, "bogies": [], "jacks": []}
	var gear := Depot6RollingLook.open(zone)  # the bogies, jacks, motor and trestles: one more mesh
	for sec in ["A", "B"]:
		var su := -1.0 if sec == "A" else 1.0
		var cx := c.x + su * half
		var lift := float(d["repair"]["lift"]) if sec == "B" else 0.0
		var own := Depot6RollingLook.open(zone)  # each section becomes one mesh with photo paint (#699)
		var f := Fr.new(own, cx, su, c.y, rt + lift)
		_body(own, f, d, col, sec == "A")
		_front(own, f, d, col, su, rt + lift)
		_roof(f, d, col, sec == "A")
		Depot6RollingLook.finish(own, zone, "vl10", Vector2(cx, c.y), Vector2(su, 0.0), rt + lift, "VL10_" + sec)
		var b: Dictionary = d["sec"]
		var hw := float(b["w"]) / 2.0
		zone.collider(minf(cx + su * float(b["bodyBack"]), cx + su * float(b["bodyFront"])), maxf(cx + su * float(b["bodyBack"]), cx + su * float(b["bodyFront"])), rt + float(b["bottom"]) + lift, rt + float(b["top"]) + float(b["crown"]), c.y - hw, c.y + hw)
		info["body_" + sec] = rt + float(b["bottom"]) + lift
		var span := Vector2(cx - half, cx + half)
		rects.append(Rect2(span.x, c.y - hw, half * 2.0, hw * 2.0))
		# bogies: both under A; under B only the west one (the east one is rolled out)
		for end in [-1.0, 1.0]:
			if sec == "B" and end == 1.0:
				continue
			_bogie_at(gear, cx + su * end * float(d["bogie"]["pivot"]), c.y, rt, d, col, info, rects)
	var rep: Dictionary = d["repair"]
	_bogie_at(gear, float(rep["rolledOutX"]), c.y, rt, d, col, info, rects)
	# four jacks under section B
	var cxb := c.x + half
	var g := Fr.new(gear, cxb, 1.0, c.y, rt)
	var top := float(d["sec"]["bottom"]) + float(rep["lift"])
	var js := float(rep["jackSize"]) / 2.0
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			var u: float = su * float(rep["jackU"])
			var v: float = sv * float(rep["jackV"])
			Depot6VL10Parts.jack(g, fl - rt, top, u, v, rep, col)
			g.solid(u - js, u + js, v - js, v + js, fl - rt, top)
			info["jacks"].append(Vector2(cxb + u, c.y + v))
			rects.append(Rect2(cxb + u - js, c.y + v - js, js * 2.0, js * 2.0))
	# floor props beside the track: motor on its stand, trestles with the removed side panels
	var m: Dictionary = rep["motor"]
	Depot6VL10Parts.motor_stand(gear, fl, m, col)
	var mx := float(m["x"])
	var mz := float(m["z"])
	var mhx := float(m["len"]) / 2.0 + float(m["windLen"])
	zone.collider(mx - mhx, mx + mhx, fl, fl + float(m["cradleH"]) + float(m["r"]) * 2.0, mz - float(m["cradleV"]) - 0.05, mz + float(m["cradleV"]) + 0.05)
	rects.append(Rect2(mx - mhx, mz - 0.45, mhx * 2.0, 0.9))
	info["motor"] = Vector2(mx, mz)
	Depot6VL10Parts.trestles_and_panels(gear, fl, rep, col)
	Depot6RollingLook.finish(gear, zone, "gear", Vector2(cxb, c.y), Vector2(1.0, 0.0), rt, "VL10_gear")
	var tx: Array = rep["trestles"]["x"]
	var pz := float(rep["panels"]["footZ"])
	var tz0 := pz - float(rep["panels"]["lean"])
	var px0 := float(rep["panels"]["x"][0][0])
	var px1 := float(rep["panels"]["x"][-1][1])
	zone.collider(px0, px1, fl, fl + float(rep["panels"]["h"]), tz0, pz + float(rep["panels"]["t"]))
	rects.append(Rect2(px0, tz0, px1 - px0, pz + float(rep["panels"]["t"]) - tz0))
	info["trestle"] = Vector2((px0 + px1) * 0.5, float(rep["trestles"]["z"]))
	var all := rects[0]
	for r in rects:
		all = all.merge(r)
	info["bounds"] = all
	info["centre"] = c
	return info

static func _bogie_at(zone: Depot6Zone, x: float, z: float, rt: float, d: Dictionary, col: Dictionary, info: Dictionary, rects: Array[Rect2]) -> void:
	var b: Dictionary = d["bogie"]
	var f := Fr.new(zone, x, 1.0, z, rt)
	Depot6VL10Parts.bogie(f, b, col)
	f.solid(-float(b["collideU"]), float(b["collideU"]), -float(b["collideV"]), float(b["collideV"]), 0.0, float(b["top"]))
	info["bogies"].append(x)
	rects.append(Rect2(x - float(b["collideU"]), z - float(b["collideV"]), float(b["collideU"]) * 2.0, float(b["collideV"]) * 2.0))

# Where the sloped cab front is at height h (u of its outer face).
static func _nose_u(s: Dictionary, h: float) -> float:
	return float(s["bodyFront"]) - float(s["noseLean"]) * (h - float(s["noseLowTop"])) / (float(s["top"]) - float(s["noseLowTop"]))

# The body shell: green box with the red band, the side stripe, doors, louvres; in section A (repaired) two panel openings
# on the north side with copper machines inside and a hatch hole in the roof.
static func _body(zone: Depot6Zone, f: Fr, d: Dictionary, col: Dictionary, repaired: bool) -> void:
	var s: Dictionary = d["sec"]
	var body := String(col["body"])
	var dark := String(col["dark"])
	var hw := float(s["w"]) / 2.0
	var b0 := float(s["bottom"])
	var t := float(s["top"])
	var back := float(s["bodyBack"])
	var front := float(s["bodyFront"])
	var nf := float(s["noseFrom"])
	var oh: Array = d["repair"]["openH"]
	var openings: Array = d["repair"]["openings"] if repaired else []
	var depth := float(d["repair"]["openDepth"])
	var core_v := float(d["repair"]["coreV"])
	# below and above the opening band the body is solid; the band is cut where panels are off
	f.box(back, nf, -hw, hw, b0, float(oh[0]), body)
	if repaired:
		var hole: Dictionary = d["roof"]["hatch"]
		var h0 := float(hole["u"][0])
		var h1 := float(hole["u"][1])
		var hv := float(hole["v"])
		f.box(back, h0, -hw, hw, float(oh[1]), t, body)
		f.box(h1, nf, -hw, hw, float(oh[1]), t, body)
		f.box(h0, h1, -hw, -hv, float(oh[1]), t, body)
		f.box(h0, h1, hv, hw, float(oh[1]), t, body)
		f.box(h0, h1, -hv, hv, float(oh[1]), float(hole["floor"]), dark)  # the open hatch: a dark shaft
	else:
		f.box(back, nf, -hw, hw, float(oh[1]), t, body)
	var u := back
	for o in openings:
		if float(o[0]) > u:
			f.box(u, float(o[0]), -hw, hw, float(oh[0]), float(oh[1]), body)
		f.box(float(o[0]), float(o[1]), -hw, core_v, float(oh[0]), float(oh[1]), body)
		f.box(float(o[0]), float(o[1]), core_v, hw - depth, float(oh[0]), float(oh[1]), String(col["black"]))  # dark recess back
		_machines(f, float(o[0]), float(o[1]), hw - depth, col)
		u = float(o[1])
	if u < nf:
		f.box(u, nf, -hw, hw, float(oh[0]), float(oh[1]), body)
	# cab nose: a wedge, its front leans back above the buffer beam
	var low := float(s["noseLowTop"])
	f.ext_uh([Vector2(nf, b0), Vector2(front, b0), Vector2(front, low), Vector2(_nose_u(s, t), t), Vector2(nf, t)], -hw, hw, body)
	# battery boxes hanging under the frame, between the bogies
	f.box(-2.5, 2.5, -0.9, 0.9, 0.7, b0, dark)
	# dark gangway bellows at the inner end
	var bh: Array = s["bellowsH"]
	f.box(-float(s["bellowsBack"]), back, -float(s["bellowsHalf"]), float(s["bellowsHalf"]), float(bh[0]), float(bh[1]), String(col["black"]))
	# red band wrapped round the frame, and the thin faded stripe on each side
	var bp := float(s["bandProud"])
	var band: Array = s["band"]
	f.box(back, front + bp, -hw - bp, hw + bp, float(band[0]), float(band[1]), String(col["band"]))
	var sp := float(s["stripeProud"])
	var st: Array = s["stripe"]
	for sd in [-1.0, 1.0]:
		var from := back
		var cuts: Array = []
		if sd > 0.0:
			cuts = openings
		for o in cuts:
			_side(f, sd, hw, from, float(o[0]), float(st[0]), float(st[1]), sp, String(col["stripe"]))
			from = float(o[1])
		_side(f, sd, hw, from, front - 0.15, float(st[0]), float(st[1]), sp, String(col["stripe"]))
		# one smooth sheet: no door outlines or handles, only the windows and louvres
		var dh: Array = s["doorH"]
		var dw: Array = s["doorWindow"]
		_side(f, sd, hw, float(dw[0]), float(dw[1]), float(dw[2]), float(dw[3]), float(s["doorProud"]) + 0.025, String(col["glass"]))
		var lv: Dictionary = s["louvres"]
		for lu in lv["u"]:
			_side(f, sd, hw, float(lu) - float(lv["size"]) / 2.0, float(lu) + float(lv["size"]) / 2.0, float(lv["h"][0]), float(lv["h"][1]), float(lv["proud"]), String(col["black"]))

# Machines in a stripped recess (u0..u1, back wall at v = vb): mostly dark gear, copper only in small accents.
static func _machines(f: Fr, u0: float, u1: float, vb: float, col: Dictionary) -> void:
	var dark := String(col["dark"])
	var black := String(col["black"])
	var cu := String(col["copperDark"])
	f.box(u0 + 0.15, u0 + 0.85, vb, vb + 0.3, 1.7, 2.3, dark)  # motor-compressor housing
	f.cyl_x(u0 + 0.2, u0 + 0.8, vb + 0.3, 2.0, 0.12, dark, 8)  # its drum
	f.box(u0 + 1.0, u1 - 0.12, vb, vb + 0.07, 1.95, 2.9, dark)  # contactor panel
	for h in [2.2, 2.45, 2.7]:
		f.box(u0 + 1.12, u1 - 0.24, vb + 0.07, vb + 0.11, h, h + 0.07, cu)
	for i in 3:  # short coil spools on the shelf above the housing
		f.cyl_x(u0 + 0.12 + 0.25 * i, u0 + 0.32 + 0.25 * i, vb + 0.2, 2.7, 0.13, cu, 8)
	f.box(u0 + 0.1, u1 - 0.1, vb + 0.3, vb + 0.36, 2.15, 2.21, black)  # cable runs
	f.box(u0 + 0.9, u0 + 0.96, vb, vb + 0.1, 1.6, 3.1, black)

# A thin plate on the outside of a side (sd = +1 north), from u0..u1, h0..h1, `proud` metres out of the body.
static func _side(f: Fr, sd: float, hw: float, u0: float, u1: float, h0: float, h1: float, proud: float, pal: String) -> void:
	if u1 - u0 < 0.01:
		return
	if sd > 0.0:
		f.box(u0, u1, hw, hw + proud, h0, h1, pal)
	else:
		f.box(u0, u1, -hw - proud, -hw, h0, h1, pal)

# The front of the cab: two windscreens, headlamp, two low lamps, the yellow V, the number plate, buffers and the coupler.
static func _front(zone: Depot6Zone, f: Fr, d: Dictionary, col: Dictionary, su: float, y0: float) -> void:
	var s: Dictionary = d["sec"]
	var dark := String(col["dark"])
	var front := float(s["bodyFront"])
	var gl: Dictionary = s["glass"]
	var g0 := float(gl["h"][0])
	var g1 := float(gl["h"][1])
	var p := float(gl["proud"])
	for sv in [-1.0, 1.0]:
		f.ext_uh([Vector2(_nose_u(s, g0), g0), Vector2(_nose_u(s, g1), g1), Vector2(_nose_u(s, g1) + p, g1), Vector2(_nose_u(s, g0) + p, g0)], sv * float(gl["v"][0]), sv * float(gl["v"][1]), String(col["glass"]))
	var hl: Dictionary = s["headlamp"]
	var hh: Array = hl["h"]
	var hx := float(hl["half"])
	f.box(_nose_u(s, float(hh[0])) - 0.02, float(hl["u"]), -hx, hx, float(hh[0]), float(hh[1]), dark)
	f.box(float(hl["u"]), float(hl["u"]) + 0.03, -hx + 0.05, hx - 0.05, float(hh[0]) + 0.05, float(hh[1]) - 0.05, String(col["glass"]))  # unlit lens
	var ll: Dictionary = s["lowLamp"]
	for sv in [-1.0, 1.0]:
		var lv: float = sv * float(ll["v"])
		var lh := float(ll["half"])
		f.box(front, front + 0.07, lv - lh, lv + lh, float(ll["h"][0]), float(ll["h"][1]), dark)
		f.box(front + 0.07, front + 0.09, lv - lh + 0.04, lv + lh - 0.04, float(ll["h"][0]) + 0.04, float(ll["h"][1]) - 0.04, String(col["glass"]))
	var vee: Array = []
	for q in s["vee"]["pts"]:
		vee.append(Vector2(float(q[0]), float(q[1])))
	f.ext_vh(vee, front, front + float(s["vee"]["proud"]), String(col["stripe"]))
	# number plate on the sloped face under the windscreens, with the number as a Label3D
	var pl: Dictionary = s["plate"]
	var ph0 := float(pl["h"][0])
	var ph1 := float(pl["h"][1])
	var pv := float(pl["v"])
	f.ext_uh([Vector2(_nose_u(s, ph0), ph0), Vector2(_nose_u(s, ph1), ph1), Vector2(_nose_u(s, ph1) + 0.03, ph1), Vector2(_nose_u(s, ph0) + 0.03, ph0)], -pv, pv, dark)
	var pm := (ph0 + ph1) * 0.5
	labels.append({"pos": Vector3(f.cx + su * (_nose_u(s, pm) + 0.045), y0 + pm, f.cz), "yaw": su * PI / 2.0, "text": String(pl["text"]), "size": int(pl["fontSize"]), "pixel": float(pl["pixelSize"]), "colour": String(col["plateText"])})
	# buffers, coupler
	var bf: Dictionary = s["buffer"]
	var hm := (float(bf["h"][0]) + float(bf["h"][1])) / 2.0
	for sv in [-1.0, 1.0]:
		var bv: float = sv * float(bf["v"])
		f.box(front, float(bf["headU"]), bv - float(bf["shaft"]), bv + float(bf["shaft"]), float(bf["h"][0]), float(bf["h"][1]), dark)
		f.box(float(bf["headU"]), float(bf["tip"]), bv - float(bf["head"]), bv + float(bf["head"]), hm - float(bf["head"]), hm + float(bf["head"]), dark)
	var cp: Dictionary = s["coupler"]
	f.box(front, float(cp["u"]), -float(cp["half"]), float(cp["half"]), float(cp["h"][0]), float(cp["h"][1]), dark)
	# the front takes knocks: a collider for the buffer beam, the buffers stick out of the body box
	f.solid(front, float(bf["tip"]), -float(bf["v"]) - float(bf["head"]), float(bf["v"]) + float(bf["head"]), float(bf["h"][0]) - 0.05, float(bf["h"][1]) + 0.05)

# Roof: slightly crowned top (with the hatch hole in A), narrow walkway, folded pantograph, long resistor box.
static func _roof(f: Fr, d: Dictionary, col: Dictionary, repaired: bool) -> void:
	var s: Dictionary = d["sec"]
	var r: Dictionary = d["roof"]
	var body := String(col["body"])
	var dark := String(col["dark"])
	var t := float(s["top"])
	var ct := t + float(s["crown"])
	var ch := float(s["crownHalf"])
	var hole: Dictionary = r["hatch"]
	var h0 := float(hole["u"][0])
	var h1 := float(hole["u"][1])
	var hv := float(hole["v"])
	var cb := float(s["bodyBack"]) + 0.2
	var cf := float(s["bodyFront"]) - 0.45
	if repaired:
		f.box(cb, h0, -ch, ch, t, ct, body)
		f.box(h1, cf, -ch, ch, t, ct, body)
		f.box(h0, h1, -ch, -hv, t, ct, body)
		f.box(h0, h1, hv, ch, t, ct, body)
		# the hatch plate lies on the roof next to the hole
		f.box(float(hole["plateU"][0]), float(hole["plateU"][1]), float(hole["plateV"][0]), float(hole["plateV"][1]), ct, ct + float(hole["plateT"]), body)
	else:
		f.box(cb, cf, -ch, ch, t, ct, body)
		f.box(h0, h1, -hv, hv, ct, ct + float(hole["plateT"]), body)  # the hatch is on
	# walkway (broken at the hatch hole in A)
	var w: Dictionary = r["walkway"]
	var wv := float(w["v"])
	var wh := float(w["h"])
	if repaired:
		f.box(float(w["u"][0]), h0 - 0.1, -wv, wv, ct, ct + wh, dark)
		f.box(h1 + 0.1, float(w["u"][1]), -wv, wv, ct, ct + wh, dark)
	else:
		f.box(float(w["u"][0]), float(w["u"][1]), -wv, wv, ct, ct + wh, dark)
	Depot6VL10Parts.pantograph(f, r["pantograph"], ct, col)
	# resistor box with a slatted grille on top
	var rs: Dictionary = r["resistor"]
	var ru0 := float(rs["u"][0])
	var ru1 := float(rs["u"][1])
	var rh := float(rs["h"])
	f.box(ru0, ru1, float(rs["v"][0]), float(rs["v"][1]), ct, ct + rh, dark)
	var n := int(rs["slats"])
	for i in n:
		var us := ru0 + 0.15 + (ru1 - ru0 - 0.3) * float(i) / float(n - 1)
		f.box(us - 0.05, us + 0.05, float(rs["v"][0]) + 0.05, float(rs["v"][1]) - 0.05, ct + rh, ct + rh + 0.04, String(col["black"]))

# Number plates are Label3D nodes (a mesh cannot hold text): added to the hall's interior node after it is made.
static func attach_labels(node: Node3D) -> void:
	for l in labels:
		var t := Label3D.new()
		t.text = l["text"]
		t.font_size = int(l["size"])
		t.pixel_size = float(l["pixel"])
		t.modulate = Palette.SAFETY_YELLOW_FADED
		t.outline_size = 0
		t.shaded = true
		t.double_sided = false
		t.position = l["pos"]
		t.rotation.y = l["yaw"]
		node.add_child(t)
