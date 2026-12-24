# The VL10 (ВЛ10) electric locomotive under repair in the depot 6 loco hall (#494), numbers in data/depot6/vl10.json.
# Two identical sections on track t6. Section A (west) stands on its bogies with two side panels and a roof hatch taken off;
# section B (east) is lifted 0.5 m on four jacks, its east bogie rolled out onto the rails beside the pit end.
# Each section is one mesh of its real shape (depot6_vl10_body.gd, depot6_vl10_roof.gd), everything it stands on and what lies round it a
# third one (depot6_vl10_gear.gd). This file places them and adds the colliders.
# Colliders: NOT one box from the floor (that would close the inspection pit under the loco): one box per body from its
# underside up, one per bogie / jack, the motor stand and the trestles.
class_name Depot6VL10
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Atlas := preload("res://scripts/depot6/depot6_loco_atlas.gd")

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
	var b: Dictionary = d["sec"]
	var half := float(b["half"])
	var rects: Array[Rect2] = []
	var info := {"rt": rt, "bogies": [], "jacks": []}
	var cxb := c.x + half
	var gear := {"p": Pen.new(), "a": Pen.new(), "o": Vector3(cxb, rt, c.y)}   # bogies, jacks, motor and trestles: one mesh standing where B stands
	for sec in ["A", "B"]:
		var su := -1.0 if sec == "A" else 1.0
		var cx := c.x + su * half
		var lift := float(d["repair"]["lift"]) if sec == "B" else 0.0
		var made := Depot6VL10Body.model(d, sec == "A", sec == "A")   # B has no ladder under the door: the arm of a jack is there
		_place(zone, made, Vector3(cx, rt + lift, c.y), su * PI / 2.0, "VL10_" + sec)
		var pl: Dictionary = b["plate"]
		labels.append({"pos": Vector3(cx + su * float(pl["labelU"]), rt + lift + (float(pl["h"][0]) + float(pl["h"][1])) * 0.5, c.y), "yaw": su * PI / 2.0, "text": String(pl["text"]), "size": int(pl["fontSize"]), "pixel": float(pl["pixelSize"]), "colour": String(d["colour"]["plateText"])})
		var hw := float(b["w"]) / 2.0
		zone.collider(minf(cx + su * float(b["bodyBack"]), cx + su * float(b["bodyFront"])), maxf(cx + su * float(b["bodyBack"]), cx + su * float(b["bodyFront"])), rt + float(b["bottom"]) + lift, rt + float(b["top"]) + float(b["crown"]), c.y - hw, c.y + hw)
		# the front takes knocks: a collider for the buffer beam, the buffers stick out of the body box
		var bf: Dictionary = b["buffer"]
		var bv := float(bf["v"]) + float(bf["head"])
		var beam := [cx + su * float(b["bodyFront"]), cx + su * float(bf["tip"])]
		zone.collider(minf(beam[0], beam[1]), maxf(beam[0], beam[1]), rt + lift + float(bf["h"][0]) - 0.05, rt + lift + float(bf["h"][1]) + 0.05, c.y - bv, c.y + bv)
		info["body_" + sec] = rt + float(b["bottom"]) + lift
		rects.append(Rect2(cx - half, c.y - hw, half * 2.0, hw * 2.0))
		# bogies: both under A; under B only the west one (the east one is rolled out)
		for end in [-1.0, 1.0]:
			if sec == "B" and end == 1.0:
				continue
			_bogie_at(gear, zone, cx + su * end * float(d["bogie"]["pivot"]), c.y, rt, d, info, rects)
	var rep: Dictionary = d["repair"]
	_bogie_at(gear, zone, float(rep["rolledOutX"]), c.y, rt, d, info, rects)
	# four jacks under section B
	var top := float(b["bottom"]) + float(rep["lift"])
	var js := float(rep["jackSize"]) / 2.0
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			var u: float = su * float(rep["jackU"])
			var v: float = sv * float(rep["jackV"])
			Depot6VL10Gear.jack(gear["p"], -v, u, fl - rt, top, rep, 0.9 + 1.7 * su + 0.8 * sv)
			zone.collider(cxb + u - js, cxb + u + js, fl, rt + top, c.y + v - js, c.y + v + js)
			info["jacks"].append(Vector2(cxb + u, c.y + v))
			rects.append(Rect2(cxb + u - js, c.y + v - js, js * 2.0, js * 2.0))
	# floor props beside the track: motor on its stand, trestles with the removed side panels
	var m: Dictionary = rep["motor"]
	var mx := float(m["x"])
	var mz := float(m["z"])
	_stand(gear, Vector3(mx, fl, mz), 0.04)
	Depot6VL10Gear.motor_stand(gear["p"], gear["a"], m)
	var mhx := float(m["len"]) / 2.0 + float(m["windLen"])
	zone.collider(mx - mhx, mx + mhx, fl, fl + float(m["cradleH"]) + float(m["r"]) * 2.0, mz - float(m["cradleV"]) - 0.05, mz + float(m["cradleV"]) + 0.05)
	rects.append(Rect2(mx - mhx, mz - 0.45, mhx * 2.0, 0.9))
	info["motor"] = Vector2(mx, mz)
	var tx: Array = rep["trestles"]["x"]
	_stand(gear, Vector3(float(tx[0]), fl, float(rep["trestles"]["z"])))
	Depot6VL10Gear.trestles(gear["p"], rep)
	var pn: Dictionary = rep["panels"]
	for x: Array in pn["x"]:
		_stand(gear, Vector3(float(x[1]), fl, float(pn["footZ"]) + float(pn["t"])), PI, atan2(float(pn["lean"]), float(pn["h"])))
		Depot6VL10Gear.sheet(gear["p"], float(x[1]) - float(x[0]), rep, b)
	_place(zone, Kit.mesh([[gear["p"], Kit.paint_material("gear", d["gearLook"])], [gear["a"], Atlas.material()]]), gear["o"], PI / 2.0, "VL10_gear")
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

static func _place(zone: Depot6Zone, made: Dictionary, pos: Vector3, yaw: float, name: String) -> void:
	zone.custom_meshes.append({"mesh": made["mesh"], "pos": pos, "yaw": yaw, "radius": made["radius"], "tris": made["tris"], "name": name})

# What is drawn next stands at the world point `at`, its +z along the track (east) and +x to the south. turn = yaw; lean = tipped over
# its foot towards its back (rad).
static func _stand(gear: Dictionary, at: Vector3, turn := 0.0, lean := 0.0) -> void:
	var o: Vector3 = gear["o"]
	var xf := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, lean), Vector3(o.z - at.z, at.y - o.y, at.x - o.x))
	(gear["p"] as Pen).xf = xf
	(gear["a"] as Pen).xf = xf

static func _bogie_at(gear: Dictionary, zone: Depot6Zone, x: float, z: float, rt: float, d: Dictionary, info: Dictionary, rects: Array[Rect2]) -> void:
	var b: Dictionary = d["bogie"]
	_stand(gear, Vector3(x, rt, z))
	Depot6VL10Gear.bogie(gear["p"], b, roundi(x * 10.0))
	(gear["p"] as Pen).xf = Transform3D.IDENTITY
	zone.collider(x - float(b["collideU"]), x + float(b["collideU"]), rt, rt + float(b["top"]), z - float(b["collideV"]), z + float(b["collideV"]))
	info["bogies"].append(x)
	rects.append(Rect2(x - float(b["collideU"]), z - float(b["collideV"]), float(b["collideU"]) * 2.0, float(b["collideV"]) * 2.0))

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
