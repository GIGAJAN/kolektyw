# A finished elevator stage grows in front of you (#990): its parts come one after another, bottom to top, each dropping a few
# centimetres into place with a clank, and a dull bell closes it. A collider switches on only when what it stands for has
# landed (and you are not inside it). Both elevator sites use it through elevator_site.gd; timing: data/plots/elevator.json "grow".
# A part that is one mesh (the allotments) is cut into its separate pieces; one made of many meshes (the courtyard) goes mesh by
# mesh. When it is over only the original nodes are left, exactly as if the place had been loaded at this stage.
extends Node

const Sound := preload("res://scripts/elevator_sound.gd")

signal part_appeared(index: int)
signal sounded(kind: String)  # "clank", "clink" (a small part), "bell": once each, also where nothing can be heard
signal landed                 # the last part is down

var batches: Array[Dictionary] = []  # what comes together: { nodes, rest (their positions), box (world AABB), y, small }
var done := false

var _cfg: Dictionary
var _site: Node3D
var _split: Array[MeshInstance3D] = []   # originals hidden while their pieces stand in for them
var _copies: Array[MeshInstance3D] = []
var _held := {}                          # body -> the batch it waits for
var _t := 0.0
var _shown := 0

# parts = the top-level nodes new at this stage, bodies = the colliders new at this stage. Call add_child first.
func begin(site: Node3D, parts: Array, bodies: Array, cfg: Dictionary) -> void:
	_site = site
	_cfg = cfg
	var units: Array[Dictionary] = []  # { y, box, node } or { y, box, mi, tris }
	for part: Node3D in parts:
		if part is MeshInstance3D:
			_cut(part as MeshInstance3D, units)
		else:
			for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
				var box := mi.global_transform * mi.get_aabb()
				units.append({"y": box.position.y, "box": box, "node": mi})
	units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["y"] < b["y"])
	var step := float(cfg["step"])
	var most := int((float(cfg["total"]) - float(cfg["settle"])) / step) + 1
	var count := mini(most, units.size())
	for k in count:
		_add_batch(units.slice(k * units.size() / count, (k + 1) * units.size() / count))
	for body: Node3D in bodies:
		var box := _body_box(body)
		var last := -1
		for k in batches.size():
			if (batches[k]["box"] as AABB).intersects(box):
				last = k
		_held[body] = last if last >= 0 else batches.size() - 1
		_switch(body, false)
	_advance(0.0)

func holds(body: Node) -> bool:
	return _held.has(body)

# Everything in its place at once, without a sound (the next stage came, or somebody stepped to another one).
func finish() -> void:
	if not done:
		_shown = batches.size()
		_land()
	for body: Node3D in _held.keys():
		_release(body)
	queue_free()

func _process(delta: float) -> void:
	_advance(minf(delta, 0.1))  # a stutter must not throw several parts in at once

func _advance(delta: float) -> void:
	_t += delta
	var step := float(_cfg["step"])
	var settle := float(_cfg["settle"])
	if not done:
		while _shown < batches.size() and _t >= _shown * step:
			_appear(_shown)
			_shown += 1
		for k in _shown:
			var left := clampf(1.0 - (_t - k * step) / settle, 0.0, 1.0)
			_place(batches[k], float(_cfg["drop"]) * left * (2.0 - left))  # slow to start, quick to hit
		if _t >= (batches.size() - 1) * step + settle:
			_land()
			_sound("bell", _site.global_position + Vector3.UP * float(_cfg["bellHeight"]))
			landed.emit()
	for body: Node3D in _held.keys():
		if done or _t >= int(_held[body]) * step + settle:
			if not _player_in(body):
				_release(body)
	if done and _held.is_empty():
		queue_free()

func _appear(k: int) -> void:
	var b := batches[k]
	for n: MeshInstance3D in b["nodes"]:
		n.visible = true
	part_appeared.emit(k)
	var box: AABB = b["box"]
	var at := box.get_center()
	at.y = minf(at.y, _site.global_position.y + float(_cfg["bellHeight"]) * 2.0)  # the rope's middle is up in the sky
	_sound("clink" if b["small"] else "clank", at)

func _sound(kind: String, at: Vector3) -> void:
	sounded.emit(kind)
	Sound.play_at(get_tree(), kind, at, _cfg["sounds"])

func _place(batch: Dictionary, up: float) -> void:
	var nodes: Array = batch["nodes"]
	for i in nodes.size():
		var n: Node3D = nodes[i]
		n.position = batch["rest"][i] + (n.get_parent() as Node3D).global_basis.inverse() * Vector3(0, up, 0)

# The parts are all down: the originals come back, the stand-ins go.
func _land() -> void:
	done = true
	for b: Dictionary in batches:
		_place(b, 0.0)
		for n: MeshInstance3D in b["nodes"]:
			n.visible = true
	for mi in _split:
		mi.visible = true
	for c in _copies:
		c.visible = false
		c.queue_free()

func _add_batch(units: Array) -> void:
	var nodes: Array[MeshInstance3D] = []
	var box: AABB = units[0]["box"]
	var cut := {}  # original -> its triangles in this batch
	var biggest := 0.0
	for u: Dictionary in units:
		box = box.merge(u["box"])
		biggest = maxf(biggest, (u["box"] as AABB).get_longest_axis_size())
		if u.has("node"):
			nodes.append(u["node"])
		else:
			if not cut.has(u["mi"]):
				cut[u["mi"]] = []
			(cut[u["mi"]] as Array).append_array(u["tris"])
	for mi: MeshInstance3D in cut:
		var copy := _copy(mi, cut[mi])
		_copies.append(copy)
		nodes.append(copy)
	var rest: Array[Vector3] = []
	for n in nodes:
		rest.append(n.position)
		n.visible = false
	batches.append({"nodes": nodes, "rest": rest, "box": box, "y": float(units[0]["y"]), "small": biggest < float(_cfg["smallUnder"])})

# The separate pieces of one mesh: triangles that share a point (to a millimetre) belong together.
func _cut(mi: MeshInstance3D, units: Array[Dictionary]) -> void:
	var parent := {}  # point -> point
	var tris: Array = []  # [surface, i0, i1, i2, a point of it]
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
		for i in range(0, index.size(), 3):
			var keys: Array[Vector3i] = []
			for j in 3:
				var key := Vector3i((verts[index[i + j]] * 1000.0).round())
				if not parent.has(key):
					parent[key] = key
				keys.append(key)
			for j in [1, 2]:
				parent[_root_of(parent, keys[j])] = _root_of(parent, keys[0])
			tris.append([s, index[i], index[i + 1], index[i + 2], keys[0], verts[index[i]], verts[index[i + 1]], verts[index[i + 2]]])
	var pieces := {}
	for t: Array in tris:
		var at := _root_of(parent, t[4])
		if not pieces.has(at):
			pieces[at] = {"tris": [], "box": AABB(t[5], Vector3.ZERO)}
		var piece: Dictionary = pieces[at]
		(piece["tris"] as Array).append(t)
		piece["box"] = (piece["box"] as AABB).expand(t[5]).expand(t[6]).expand(t[7])
	for piece: Dictionary in pieces.values():
		var box: AABB = mi.global_transform * (piece["box"] as AABB)
		units.append({"y": box.position.y, "box": box, "mi": mi, "tris": piece["tris"]})
	_split.append(mi)
	mi.visible = false

static func _root_of(parent: Dictionary, key: Vector3i) -> Vector3i:
	while parent[key] != key:
		parent[key] = parent[parent[key]]
		key = parent[key]
	return key

# A stand-in holding only these triangles of the original, with its materials.
func _copy(mi: MeshInstance3D, tris: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_arrays(s)
		var index := PackedInt32Array()
		for t: Array in tris:
			if t[0] == s:
				index.append_array(PackedInt32Array([t[1], t[2], t[3]]))
		if index.is_empty():
			continue
		src[Mesh.ARRAY_INDEX] = index  # the unused points stay in the list: it lives for a few seconds
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mi.get_active_material(s))
	var copy := MeshInstance3D.new()
	copy.name = "%s_growing" % mi.name
	copy.mesh = mesh
	copy.transform = mi.transform
	copy.material_override = mi.material_override
	copy.cast_shadow = mi.cast_shadow
	mi.get_parent().add_child(copy)
	return copy

func _body_box(body: Node3D) -> AABB:
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			return (c as Node3D).global_transform * AABB(-size / 2.0, size)
	return AABB(body.global_position, Vector3.ZERO)

# A wall must not appear around the player: it waits until you have stepped out of it.
func _player_in(body: Node3D) -> bool:
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player") as Node3D if scene != null else null
	if player == null:
		return false
	return _body_box(body).grow(float(_cfg["playerRoom"])).intersects_segment(player.global_position, player.global_position + Vector3.UP * 1.7) != null

func _switch(body: Node, on: bool) -> void:
	for shape in body.get_children():
		if shape is CollisionShape3D:
			(shape as CollisionShape3D).set_deferred("disabled", not on)

func _release(body: Node) -> void:
	_held.erase(body)
	_switch(body, true)
