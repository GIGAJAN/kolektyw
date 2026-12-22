# The goods shed (magazyn, #714): its brick walls are flat faces of the old model with one painted picture each, see-through where the
# windows and gates are. The faces keep their place and their openings, but show the photo brick of the halls (shaders/warehouse_photo.gdshader):
# the pictures are only read as cut-outs, stacked into one sheet, so all walls and brick trims together are one draw call.
# Which pictures, openings and lettering: data/wall_photo.json "warehouse".
class_name Depot6WarehouseWalls
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/warehouse_photo.gdshader")

var _walls: Array = []  # {id, tex, v, n, uv} in the model's turned and stretched frame
var _trim := {"v": PackedVector3Array(), "n": PackedVector3Array()}

# Dresses the goods shed Depot6OldModels has already built under map: its wall and trim surfaces are swapped for one of ours.
static func dress(map: Node3D) -> void:
	var look := map.get_node_or_null("Old_magazyn/Look") as MeshInstance3D
	if look == null:
		return
	var old := look.mesh as ArrayMesh
	var fresh := ArrayMesh.new()
	var shed := Depot6WarehouseWalls.new()
	for s in old.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(old, s)
		st.deindex()
		var rest := shed._take(st.commit_to_arrays(), old.surface_get_material(s))
		if rest.is_empty():
			continue
		fresh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rest)
		fresh.surface_set_material(fresh.get_surface_count() - 1, old.surface_get_material(s))
	shed.commit(fresh, look.position)
	look.mesh = fresh

# Keeps what belongs to the brick and gives back the arrays that stay as they were (empty = all of it was brick).
func _take(a: Array, mat: Material) -> Array:
	var c: Dictionary = GameData.load_data("wall_photo")["warehouse"]
	if mat == Depot6OldModels._sooty(Depot6Merge.material(c["trim"])):
		(_trim["v"] as PackedVector3Array).append_array(a[Mesh.ARRAY_VERTEX])
		(_trim["n"] as PackedVector3Array).append_array(a[Mesh.ARRAY_NORMAL])
		return []
	var sm := mat as StandardMaterial3D
	if sm == null:
		return a
	if sm.albedo_texture == null:
		return _take_boxes(a) if sm.albedo_color.to_html(false) == c["trimColour"] else a
	var id := sm.albedo_texture.resource_path.get_slice("::", 1)
	if not (c["walls"] as Dictionary).has(id):
		return a
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		uv[i] = uv[i] * Vector2(sm.uv1_scale.x, sm.uv1_scale.y) + Vector2(sm.uv1_offset.x, sm.uv1_offset.y)
	_walls.append({"id": id, "tex": sm.albedo_texture, "v": a[Mesh.ARRAY_VERTEX], "n": a[Mesh.ARRAY_NORMAL], "uv": uv})
	return []

# The brick colour is also the colour of the roof: upright and level faces (cornice, reveals) are brick, the slopes stay a roof.
func _take_boxes(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var rv := PackedVector3Array()
	var rn := PackedVector3Array()
	for i in range(0, v.size(), 3):
		var q := n[i].abs()
		var brick := maxf(q.x, maxf(q.y, q.z)) > 0.99
		for k in 3:
			(_trim["v"] if brick else rv).append(v[i + k])
			(_trim["n"] if brick else rn).append(n[i + k])
	if rv.is_empty():
		return []
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = rv
	out[Mesh.ARRAY_NORMAL] = rn
	return out

# One surface with everything taken, added to the building's mesh, which stands at pos.
func commit(mesh: ArrayMesh, pos: Vector3) -> void:
	if _walls.is_empty():
		return
	var c: Dictionary = GameData.load_data("wall_photo")["warehouse"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var rows := PackedVector2Array()
	var pics: Array[Image] = []
	var wide := 0
	var tall := 4  # the first lines are solid wall, for the trims
	for w: Dictionary in _walls:
		var img := (w["tex"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		pics.append(img)
		wide = maxi(wide, img.get_width())
		tall += img.get_height() + 4
	var cut := Image.create_empty(wide, tall, false, Image.FORMAT_RGBA8)
	cut.fill(Color.RED)
	var y0 := 4
	var top := 0.0
	for i in _walls.size():
		var w: Dictionary = _walls[i]
		var size := pics[i].get_size()
		var bytes := pics[i].get_data()
		for k in range(0, bytes.size(), 4):  # red = there is wall here; green = lettering
			bytes[k] = 255 if bytes[k + 3] > 127 else 0
			bytes[k + 1] = 0
			bytes[k + 2] = 0
			bytes[k + 3] = 255
		var mask := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes)
		if w["id"] == c["letters"]["wall"]:
			_letters(mask, c["letters"])
		cut.blit_rect(mask, Rect2i(Vector2i.ZERO, size), Vector2i(0, y0))
		var bb := AABB((w["v"] as PackedVector3Array)[0], Vector3.ZERO)
		for p: Vector3 in w["v"]:
			bb = bb.expand(p)
		top = maxf(top, bb.end.y)
		var out: Vector3 = w["n"][0]
		var along_z := absf(out.x) > 0.5
		var a0 := (bb.position.z + pos.z) if along_z else (bb.position.x + pos.x)
		var a1 := (bb.end.z + pos.z) if along_z else (bb.end.x + pos.x)
		var turn := (a1 if out.x > 0.0 else a0) + (pos.x + bb.position.x if along_z else pos.z + bb.position.z) if out.x > 0.5 or out.z < -0.5 else -1000.0
		# the picture runs along the wall or against it
		var from_left := true
		for k in range(1, (w["v"] as PackedVector3Array).size()):
			var du: float = w["uv"][k].x - w["uv"][0].x
			var d: Vector3 = w["v"][k] - w["v"][0]
			if absf(du) > 0.1:
				from_left = du * (d.z if along_z else d.x) > 0.0
		var holes: Array = []
		for h: Array in c["walls"][w["id"]]:
			var u0 := float(h[0]) if from_left else 1.0 - float(h[1])
			var u1 := float(h[1]) if from_left else 1.0 - float(h[0])
			holes.append(Vector4(lerpf(a0, a1, u0), lerpf(a0, a1, u1), bb.position.y + bb.size.y * float(h[2]), WallPhoto.NO_LINTEL))
		var row := WallPhoto.add_row(WallPhoto.RED, along_z, a0, a1, bb.position.y, bb.end.y, turn, holes, Vector2.ZERO, float(c["foot"]), float(size.y) / float(tall) / bb.size.y)
		v.append_array(w["v"])
		n.append_array(w["n"])
		for q: Vector2 in w["uv"]:
			uv.append(Vector2(q.x * size.x / float(wide), (y0 + q.y * size.y) / float(tall)))
			rows.append(Vector2(row, 0.0))
		y0 += size.y + 4
	var trim := WallPhoto.add_row(WallPhoto.RED, false, 0.0, 0.0, 0.0, top, -1000.0, [])
	v.append_array(_trim["v"])
	n.append_array(_trim["n"])
	for i in (_trim["v"] as PackedVector3Array).size():
		uv.append(Vector2(0.5, 1.5 / float(tall)))
		rows.append(Vector2(trim, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = rows
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := WallPhoto.shared(SHADER, "warehouse")
	m.set_shader_parameter("sheet", WallPhoto.sheet())
	m.set_shader_parameter("cut", ImageTexture.create_from_image(cut))
	mesh.surface_set_material(mesh.get_surface_count() - 1, m)

# Dots of the lettering into the green channel. Row 0 of the text is its top; the pictures stand on their head (v = 0 at the ground).
func _letters(mask: Image, t: Dictionary) -> void:
	var dot := int(t["dot"])
	var x0 := int(float(t["at"][0]) * mask.get_width())
	var y0 := int(float(t["at"][1]) * mask.get_height())
	var rows: Array = t["rows"]
	for r in rows.size():
		var line := String(rows[r])
		for i in line.length():
			if line[i] == "#":
				mask.fill_rect(Rect2i(x0 + i * dot, y0 + (rows.size() - 1 - r) * dot, dot, dot), Color(1, 1, 0))
