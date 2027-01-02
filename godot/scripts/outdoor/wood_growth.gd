# The wood of dark_edge.gd while it is being put together (#1189). It counts its corners and remembers where every plant begins, so a wood that was
# already accepted can get a road cut through it afterwards: what would stand on the new road, or so near that its crown hangs over it, goes as a
# whole (crossed cards, stem and twigs), and everything else keeps its place, because no dice were thrown differently. Where nothing is cut
# (farm, car park, title screen) it is an ordinary SurfaceTool.
extends SurfaceTool

const WoodLine := preload("res://scripts/outdoor/wood_line.gd")

var trunks: Array[Vector3] = []  # x, z, radius at the foot: the thin birches keep clear of them
var birches: Array[Vector2] = []  # where each of those ended up
var _made := 0
var _plants: Array[Vector2] = []  # first corner, metres of wood that must lie between it and the road (0 = it may stand at the edge)

func put(v: Vector3) -> void:
	add_vertex(v)
	_made += 1

# Everything put from here on belongs to one plant.
func plant(deep := 0.0) -> void:
	_plants.append(Vector2(_made, deep))

# The finished mesh without what the road edge.more takes away. close = edge.day.close.
func cut_by(edge: Dictionary, close: Dictionary) -> ArrayMesh:
	var all := commit_to_arrays()
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var more: Dictionary = edge["more"]
	var left: Array[int] = []
	var over := Rect2(more["path"][0][0], more["path"][0][1], 0, 0)  # only what comes near the road is measured exactly
	for p: Array in more["path"]:
		over = over.expand(Vector2(p[0], p[1]))
	over = over.grow(14.0)
	for i in _plants.size():
		if _end(i) > int(_plants[i].x) and _free(at, int(_plants[i].x), _end(i), over, more, _plants[i].y if _plants[i].y > 0.0 else -float(close["wall"]) - float(close["over"])):
			left.append(i)
	return _only(all, left)

# The finished mesh in pieces along the road: a plant belongs to the first one whose z it stands before, so what lies behind you is not drawn.
func in_parts(before: Array) -> Array[ArrayMesh]:
	var all := commit_to_arrays()
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var who: Array = []
	for k in before.size() + 1:
		who.append([] as Array[int])
	for i in _plants.size():
		if _end(i) > int(_plants[i].x):
			var z := (at[int(_plants[i].x)].z + at[_end(i) - 1].z) * 0.5
			var k := 0
			while k < before.size() and z >= float(before[k]):
				k += 1
			who[k].append(i)
	var out: Array[ArrayMesh] = []
	for plants: Array[int] in who:
		out.append(_only(all, plants))
	return out

func _end(plant_no: int) -> int:
	return int(_plants[plant_no + 1].x) if plant_no + 1 < _plants.size() else _made

# A mesh of these plants alone.
func _only(all: Array, plants: Array[int]) -> ArrayMesh:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_MAX:
		if all[kind] != null:
			out[kind] = all[kind].slice(0, 0)
	for i in plants:
		for kind in Mesh.ARRAY_MAX:
			if all[kind] != null:
				var wide: int = all[kind].size() / _made
				out[kind].append_array(all[kind].slice(int(_plants[i].x) * wide, _end(i) * wide))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh

# Does this plant keep `room` metres (below 0: so far over the line) from the edge of the new road everywhere?
static func _free(at: PackedVector3Array, from: int, to: int, over: Rect2, more: Dictionary, room: float) -> bool:
	var box := Rect2(at[from].x, at[from].z, 0, 0)
	for i in range(from, to):
		box = box.expand(Vector2(at[i].x, at[i].z))
	if not box.grow(0.1).intersects(over):
		return true
	for i in range(from, to, 3):
		for k in 3:
			var p := at[i + k]
			var q := at[i + (k + 1) % 3]
			var a := Vector2(p.x, p.z)
			var b := Vector2(q.x, q.z)
			if WoodLine.to_road(a, b, more) < room:
				return false
	return true
