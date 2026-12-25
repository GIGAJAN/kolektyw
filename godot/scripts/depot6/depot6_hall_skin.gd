# The inside of the wagon hall (#698), the loco hall and the workshops (#648) wears photo surfaces: floor, pits, inner walls, columns and
# the underside of the saw roof. The halls are listed in data/hall_photo.json "halls"; each has its own materials (layers/<id>_*.tres).
# The builders make their boxes as before; this pass only moves the triangles that look INTO the hall from their old material to a
# "layer:<hall>_*" one, so shapes, colliders and what the outside looks like stay as they are.
# shell() runs after the walls and roofs of the hall complex exist (depot6_roofs.gd), interior() after pits and floors (depot6_halls.gd),
# back_wall() after the rooms along the workshops are built (depot6_workshop_strip.gd).
class_name Depot6HallSkin
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const TEX := "res://textures/photo/"
const PICTURES := {  # surface -> {shader array: picture names}
	"floor": {"states": ["hall_floor_dry", "hall_floor_base", "hall_floor_grime", "hall_floor_oil", "hall_floor_soak"]},
	"wall": {"plaster": ["hall_plaster_pale", "hall_plaster_base", "hall_plaster_grime", "hall_plaster_soot", "hall_plaster_damp"],
		"paint": ["hall_paint_clean", "hall_paint_worn", "hall_paint_dirty"], "under": ["wall_brick_clean", "wall_brick_soot1", "wall_brick_soot3", "wall_brick_damp1"]},
	"column": {"plaster": ["hall_plaster_pale", "hall_plaster_base", "hall_plaster_grime", "hall_plaster_soot", "hall_plaster_damp"],
		"paint": ["hall_paint_clean", "hall_paint_worn", "hall_paint_dirty"], "under": ["hall_cast_base", "hall_cast_grime", "hall_cast_soot", "hall_cast_wet"]},
	"pit": {"states": ["hall_cast_pale", "hall_cast_base", "hall_cast_grime", "hall_cast_soot", "hall_cast_wet"]},
	"ceil": {"states": ["hall_cast_pale", "hall_cast_base", "hall_cast_grime", "hall_cast_soot", "hall_cast_wet"]},
	"roof": {"states": ["hall_cast_pale", "hall_cast_base", "hall_cast_grime", "hall_cast_soot", "hall_cast_wet"]},
}

# Walls, columns and roof. r = one roof strip of the hall complex (depot6_roofs.gd), pitch = length of one roof tooth along z.
static func shell(zone: Depot6Zone, r: Dictionary, pitch: float) -> void:
	for d in halls():
		var h := _rect(d)
		if not Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"])).grow(0.01).encloses(h):
			continue  # this hall stands under another roof strip
		var band := float(d["wallBand"])
		var half := float(d["columnHalf"])
		_dress("wall", d, {"brick": true})
		var eave := float(r["h"])
		if d["ownRoof"]:  # the loco hall lies under the same strip as the wagon hall: one roof, one material
			_dress("roof", d, {"roof": true, "valley_z": float(r["z0"]), "pitch": pitch})
			_move(zone, d, "roof", func(c: Vector3, n: Vector3) -> bool:
				return n.y < -0.3 and c.y > eave - 0.05 and c.x > float(r["x0"]) and c.x < float(r["x1"]) and c.z > float(r["z0"]) and c.z < float(r["z1"]))
		var ends := func(c: Vector3, n: Vector3) -> bool:  # which end of the hall the face belongs to, looking inwards
			return (n.x > 0.9 and c.x > h.position.x and c.x < h.position.x + band) or (n.x < -0.9 and c.x < h.end.x and c.x > h.end.x - band)
		if d.has("cutZ"):  # the end walls run on into the rooms behind the hall
			_cut(zone, d["from"]["wall"], float(d["cutZ"]), ends)
		var sides := func(c: Vector3, n: Vector3) -> bool:
			return (n.z > 0.9 and absf(c.z - h.position.y) < band) or (n.z < -0.9 and absf(c.z - h.end.y) < band)
		var jambs := func(c: Vector3, n: Vector3) -> bool:  # edges of the doors in the two long walls
			return n.y < 0.5 and absf(n.z) < 0.5 and minf(absf(c.z - h.position.y), absf(c.z - h.end.y)) < 0.1 and c.y < eave
		_move(zone, d, "wall", func(c: Vector3, n: Vector3) -> bool:
			if c.x < h.position.x or c.x > h.end.x or c.z < h.position.y - band or c.z > h.end.y + band:
				return false
			if d.has("doorEdges") and n.y < 0.5 and absf(n.x) < 0.5 and minf(c.x - h.position.x, h.end.x - c.x) < band and c.z > h.position.y + 0.3 and c.z < h.end.y - 0.3 and c.y < eave:
				return true
			return (ends.call(c, n) and c.z < float(d.get("cutZ", 1e9))) or sides.call(c, n) or jambs.call(c, n))
		var rows: Array = d["columnRows"]  # z of the lines of columns
		if rows.is_empty():
			continue
		_dress("column", d, {"brick": false})
		_move(zone, d, "column", func(c: Vector3, n: Vector3) -> bool:
			return c.x > h.position.x and c.x < h.end.x and absf(n.y) < 0.5 and rows.any(func(z: float) -> bool: return absf(c.z - z) < half))
	_strip_shell(zone, r)  # last: the end walls are already cut where the rooms begin
	Depot6BackSkin.shell(zone, r)  # the rooms between the wagon hall and the loco hall (#897)

# Floors and inspection pits (the pits lie below 0 between the rails). All halls of the list stand in one cell zone.
static func interior(zone: Depot6Zone, tracks: Array) -> void:
	for d in halls():
		var h := _rect(d)
		var tz: Array[float] = []
		for t in tracks:
			if t.get("host", "") == d["host"] and t.has("pit"):
				tz.append(float(t["pts"][0]["z"]))
		tz.sort()
		var at := Vector3.ZERO
		for i in mini(tz.size(), 3):
			at[i] = tz[i]
		_dress("floor", d, {"hall": Vector4(h.position.x, h.position.y, h.end.x, h.end.y), "track_z": at, "tracks": tz.size()})
		var level := func(c: Vector3, _n: Vector3) -> bool: return h.has_point(Vector2(c.x, c.z)) and c.y > -0.05 and c.y < 0.12
		if d.has("cutZ"):  # the slab runs on under the rooms behind the hall
			_cut(zone, d["from"]["floor"], float(d["cutZ"]), func(c: Vector3, n: Vector3) -> bool:
				return n.y > 0.9 and c.y > -0.05 and c.y < 0.12 and c.x > h.position.x and c.x < h.end.x)
			h.size.y = float(d["cutZ"]) - h.position.y  # up to the middle of the doorways
			level = func(c: Vector3, _n: Vector3) -> bool: return h.has_point(Vector2(c.x, c.z)) and c.y > -0.05 and c.y < 0.12
		_move(zone, d, "floor", level)
		for key: String in ["well", "machinePit"]:  # the stairs down, and the pit of the wheel lathe (#609)
			if not d.has(key):
				continue
			var well := Rect2(float(d[key][0]), float(d[key][2]), float(d[key][1]) - float(d[key][0]), float(d[key][3]) - float(d[key][2])).grow(0.01)
			_dress("pit", d, {"roof": false})
			_move(zone, d, "pit", func(c: Vector3, _n: Vector3) -> bool: return well.has_point(Vector2(c.x, c.z)) and c.y < 0.09, "pit" if key == "well" else key)
		if tz.is_empty():
			continue
		_dress("pit", d, {"roof": false})
		var deep := float(d["pit"]["bottom"]) - 0.2  # the tunnel below keeps its old walls
		_move(zone, d, "pit", func(c: Vector3, _n: Vector3) -> bool:
			return h.has_point(Vector2(c.x, c.z)) and c.y < 0.001 and c.y > deep and tz.any(func(z: float) -> bool: return absf(c.z - z) < 0.75))

# The wall between a hall and the rooms behind it (the service strip of the workshops), its hall side only.
static func back_wall(zone: Depot6Zone, host: String) -> void:
	for d in halls():
		if d["host"] != host or not d.has("backWall"):
			continue
		var h := _rect(d)
		var mid := float(d["cutZ"])
		_move(zone, d, "wall", func(c: Vector3, n: Vector3) -> bool:
			if c.x < h.position.x or c.x > h.end.x:
				return false
			return (n.z < -0.9 and absf(c.z - h.end.y) < 0.02) or (absf(n.z) < 0.5 and n.y < 0.5 and absf(c.z - mid) < 0.09), "backWall")

# --- the rooms along the workshops, three floors (#606) -----------------------------------------------------------------
# Each floor has its own three materials, so lamperia, soot and damp count from its own level and no stain runs on to the next floor.

# The floors as entries like those of halls(), plus h0, h1 (its heights), floor (where you walk) and rooms.
static func strip_floors() -> Array:
	var base := GameData.load_data("hall_photo")
	var own: Dictionary = base["strip"]
	var plan: Dictionary = GameData.load_data("depot6/buildings")["STRIP"]
	var out := []
	for i in (plan["floors"] as Array).size():
		var f: Dictionary = plan["floors"][i]
		var d := {"id": "strip_%d" % i, "rect": own["rect"], "from": own["from"], "h0": float(f["h0"]), "h1": float(f["h1"])}
		for k: String in ["wall", "floor", "ceil"]:
			d[k] = (base.get(k, {}) as Dictionary).merged(own[k], true)
			d[k]["aside"] = float(own["aside"][i])
		d["wall"]["foot"] = 0.1 if i == 0 else d["h0"]  # the ground floor's slab is 0.1 thick (shells.json floorH)
		d["wall"]["top"] = d["h1"]
		var xs := PackedVector2Array()
		var wear := PackedVector4Array()
		for room: Dictionary in f["rooms"]:
			var w: Array = own["rooms"].get(room["id"], [0, 0, 0, 0])
			xs.append(Vector2(float(room["x"][0]), float(room["x"][1])))
			wear.append(Vector4(float(w[0]), float(w[1]), float(w[2]), float(w[3])))
		d["rooms"] = xs.size()
		xs.resize(8)
		wear.resize(8)
		d["room_x"] = xs
		d["room_wear"] = wear
		out.append(d)
	return out

static func _dress_floor(what: String, d: Dictionary, extra: Dictionary) -> void:
	_dress(what, d, extra.merged({"rooms": d["rooms"], "room_x": d["room_x"], "room_wear": d["room_wear"]}))

# Which floor a height belongs to. A slab's own edge (0.2 thick) counts to the floor it carries, what hangs below it to the room under it.
static func _on_floor(y: float, i: int, floors: Array) -> bool:
	return (i == 0 or y > float(floors[i]["h0"]) - 0.2) and (i == floors.size() - 1 or y < float(floors[i + 1]["h0"]) - 0.2)

# Outer walls of the rooms, from inside: they stand in the zone of the halls and run through all floors, so they are cut first.
static func _strip_shell(zone: Depot6Zone, r: Dictionary) -> void:
	var floors := strip_floors()
	var h := _rect(floors[0])
	if not Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"])).grow(0.01).encloses(h):
		return
	var band := 0.45  # the outer walls are 0.4 thick; the back one stands on the border
	var z0 := h.position.y + 0.1
	var inward := func(c: Vector3, n: Vector3) -> bool:
		if c.z < z0 or c.z > h.end.y + 0.21 or c.x < h.position.x or c.x > h.end.x:
			return false
		if n.z < -0.9 and absf(c.z - (h.end.y - 0.2)) < 0.05:
			return true
		if c.z < h.end.y and ((n.x > 0.9 and c.x < h.position.x + band) or (n.x < -0.9 and c.x > h.end.x - band)):
			return true
		return n.y < 0.5 and c.y < 10.0 and ((absf(n.z) < 0.5 and c.z > h.end.y - 0.2) or (absf(n.x) < 0.5 and c.z < h.end.y - 0.2 and minf(c.x - h.position.x, h.end.x - c.x) < band))  # door and window edges
	for i in range(1, floors.size()):
		_cut(zone, floors[0]["from"]["shell"], float(floors[i]["h0"]) - 0.1, inward, 1)  # inside the slab
	for i in floors.size():
		var d: Dictionary = floors[i]
		var lo := -1e9 if i == 0 else float(d["h0"]) - 0.1
		var hi := 1e9 if i == floors.size() - 1 else float(floors[i + 1]["h0"]) - 0.1
		_dress_floor("wall", d, {"brick": true})
		_move(zone, d, "wall", func(c: Vector3, n: Vector3) -> bool: return c.y > lo and c.y < hi and inward.call(c, n), "shell")

# Partitions, floors, ceilings and the inner stairs. After back_wall(), which takes the hall side; before the furniture comes in.
static func strip_rooms(zone: Depot6Zone) -> void:
	var floors := strip_floors()
	var h := _rect(floors[0])
	var room := Rect2(h.position.x - 0.01, h.position.y + 0.1, h.size.x + 0.02, h.size.y - 0.11)
	for i in floors.size():
		var d: Dictionary = floors[i]
		_dress_floor("wall", d, {"brick": true})
		_move(zone, d, "wall", func(c: Vector3, _n: Vector3) -> bool: return room.has_point(Vector2(c.x, c.z)) and _on_floor(c.y, i, floors))
		_dress_floor("floor", d, {"hall": Vector4(h.position.x, h.position.y + 0.2, h.end.x, h.end.y - 0.2), "tracks": 0})
		_move(zone, d, "floor", func(c: Vector3, n: Vector3) -> bool: return n.y > -0.5 and room.has_point(Vector2(c.x, c.z)) and c.y > -0.05 and _on_floor(c.y, i, floors))
		if i == floors.size() - 1:
			continue  # open up to the saw roof
		_dress_floor("ceil", d, {"roof": true, "gutters": false, "valley_z": h.position.y, "pitch": h.size.y})
		_move(zone, d, "ceil", func(c: Vector3, n: Vector3) -> bool:
			return n.y < -0.5 and room.has_point(Vector2(c.x, c.z)) and c.y > float(d["h0"]) - 0.01 and c.y < float(floors[i + 1]["h0"]) - 0.01)

# Catches the plain painted boxes of the strip's wall props and gives them the photo steel, sheet, wood and paper of the foreman's gallery.
class Furniture extends Depot6GalleryPhoto.Pen:
	var wears: Dictionary
	var sheet := 0.24

	func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, colour: String) -> void:
		if not wears.has(colour):
			super.box(x0, x1, y0, y1, z0, z1, colour)
			return
		var kind := String(wears[colour])
		var s := [x1 - x0, y1 - y0, z1 - z0]
		s.sort()
		super.box(x0, x1, y0, y1, z0, z1, Depot6GalleryPhoto.PREFIX + ("cabinet" if kind == "post" and s[1] > sheet else kind))

static func furniture_pen(zone: Depot6Zone) -> Furniture:
	var pen := Furniture.new()
	pen.kinds = Depot6GalleryPhoto.cfg()["kinds"]
	pen.wears = GameData.load_data("hall_photo")["strip"]["furniture"]
	pen.sheet = float(GameData.load_data("hall_photo")["strip"]["sheet"])
	pen.under = zone.merge
	return pen

# One mesh of everything the pen caught.
static func furniture_done(zone: Depot6Zone, pen: Furniture) -> void:
	var box := AABB(pen.v[0], Vector3.ZERO)
	for p in pen.v:
		box = box.expand(p)
	var c := box.get_center()
	zone.custom_meshes.append({"mesh": pen.mesh(c), "pos": c, "radius": box.size.length() * 0.5, "tris": pen.v.size() / 3, "name": "StripFurniture"})

# Every hall of the list with its numbers: the common ones of hall_photo.json, overlaid with the hall's own.
static func halls() -> Array:
	var base := GameData.load_data("hall_photo")
	var out := []
	for own: Dictionary in base["halls"]:
		var d := base.duplicate(true)
		d.erase("halls")
		d.erase("strip")
		d.erase("back")
		d.erase("cast")
		for k: String in own:
			if own[k] is Dictionary:
				(d[k] as Dictionary).merge(own[k], true)
			else:
				d[k] = own[k]
		out.append(d)
	return out

static func _rect(d: Dictionary) -> Rect2:
	var r: Array = d["rect"]
	return Rect2(float(r[0]), float(r[2]), float(r[1]) - float(r[0]), float(r[3]) - float(r[2]))

static func _dress(what: String, d: Dictionary, extra: Dictionary) -> void:
	var m := Depot6Merge.material("layer:%s_%s" % [d["id"], what]) as ShaderMaterial
	for k: String in PICTURES[what]:
		m.set_shader_parameter(k, (PICTURES[what][k] as Array).map(func(n: String) -> Texture2D: return load(TEX + n + ".png")))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	m.set_shader_parameter("hall_masks", load(TEX + "hall_masks.png"))
	for k: String in d[what]:
		m.set_shader_parameter(k, float(d[what][k]))
	for k: String in extra:
		m.set_shader_parameter(k, extra[k])

# Cuts the listed materials' triangles along the plane z = at (axis 1: y = at), where take(centre, normal) says yes, so that one box can wear two materials.
static func _cut(zone: Depot6Zone, colours: Array, at: float, take: Callable, axis := 2) -> void:
	for b: Dictionary in zone.merge._b.values():
		if not colours.has(b["colour"]) or b.has("rd") or b.has("uv"):  # roofs and atlas props never cross such a line
			continue
		var parts: Array = ["v", "n", "uv2"].filter(func(k: String) -> bool: return b.has(k))
		var v: PackedVector3Array = (b["v"] as PackedVector3Array).duplicate()
		for i in range(0, v.size(), 3):
			var side := [v[i][axis] > at, v[i + 1][axis] > at, v[i + 2][axis] > at]
			if side[0] == side[1] and side[1] == side[2]:
				continue
			if minf(minf(v[i][axis], v[i + 1][axis]), v[i + 2][axis]) > at - 0.001 or maxf(maxf(v[i][axis], v[i + 1][axis]), v[i + 2][axis]) < at + 0.001:
				continue
			if not take.call((v[i] + v[i + 1] + v[i + 2]) / 3.0, b["n"][i]):
				continue
			var a := 0 if side[1] == side[2] else (1 if side[0] == side[2] else 2)  # the corner that is alone on its side
			var ia := i + a
			var ib := i + (a + 1) % 3
			var ic := i + (a + 2) % 3
			var tb := (at - v[ia][axis]) / (v[ib][axis] - v[ia][axis])
			var tc := (at - v[ia][axis]) / (v[ic][axis] - v[ia][axis])
			for k: String in parts:
				var arr: Variant = b[k]
				var pa: Variant = arr[ia]
				var pb: Variant = arr[ib]
				var pc: Variant = arr[ic]
				var p: Variant = lerp(pa, pb, tb)
				var q: Variant = lerp(pa, pc, tc)
				arr[ib] = p
				arr[ic] = q
				for c: Variant in [p, pb, pc, p, pc, q]:
					arr.append(c)
				b[k] = arr

# Moves every triangle of the listed materials for which take(centre, normal) says yes into one mesh with the surface's own material.
static func _move(zone: Depot6Zone, d: Dictionary, what: String, take: Callable, from_key := "") -> int:
	var name := "layer:%s_%s" % [d.get("id", "hall"), what]  # no id: Depot6OldSkin borrows this to pull triangles out
	var olds: Array = d["from"][what if from_key == "" else from_key]
	var out := {"colour": name, "v": PackedVector3Array(), "n": PackedVector3Array(), "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9)}
	var v2: PackedVector3Array = out["v"]
	var n2: PackedVector3Array = out["n"]
	for key: String in zone.merge._b:
		var b: Dictionary = zone.merge._b[key]
		if not olds.has(b["colour"]):
			continue
		var v: PackedVector3Array = b["v"]
		var n: PackedVector3Array = b["n"]
		var stay := PackedInt32Array()  # first corner of every triangle that stays
		for i in range(0, v.size(), 3):
			if take.call((v[i] + v[i + 1] + v[i + 2]) / 3.0, n[i]):
				for k in 3:
					v2.append(v[i + k])
					n2.append(n[i + k])
					out["lo"] = (out["lo"] as Vector3).min(v[i + k])
					out["hi"] = (out["hi"] as Vector3).max(v[i + k])
			else:
				stay.append(i)
		if stay.size() * 3 == v.size():
			continue
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := Vector3(-1e9, -1e9, -1e9)
		for part: Array in [["v", 1], ["n", 1], ["uv2", 1], ["lv", 1], ["rd", 4]]:  # per corner: 1 entry, roof rect: 4 numbers
			if not b.has(part[0]):
				continue
			var from: Variant = b[part[0]]
			var kept: Variant = from.duplicate()
			kept.clear()
			var step := 3 * int(part[1])
			for i in stay:
				kept.append_array(from.slice(i / 3 * step, i / 3 * step + step))
			b[part[0]] = kept
		for p: Vector3 in b["v"]:
			lo = lo.min(p)
			hi = hi.max(p)
		b["lo"] = lo
		b["hi"] = hi
	if not v2.is_empty():
		if zone.merge._b.has(name):  # a second place of the same surface: one mesh for both
			var old: Dictionary = zone.merge._b[name]
			v2.append_array(old["v"])
			n2.append_array(old["n"])
			out["lo"] = (out["lo"] as Vector3).min(old["lo"])
			out["hi"] = (out["hi"] as Vector3).max(old["hi"])
		zone.merge._b[name] = out
	return v2.size() / 3
