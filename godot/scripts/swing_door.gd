# One door leaf on hinges in a wall gap. Look at it, press E: it swings open away from you, or shuts.
# Shut = solid (blocks bodies, light and the guards' eyes, physics layer 1). Open = you can walk through at once, as in the JS
# game: an open leaf is never solid, so it cannot trap or push anybody.
# This node only moves the leaf and tells `asked` that the player wants to use it; who may decide (offline, host, guest) and the
# noise for the guards is the manager's job (scripts/depot6/depot6_doors.gd). Numbers: data/doors.json.
# Frame of the node: origin on the floor at the hinge, the shut leaf runs along local +X, the wall's faces look to local +Z / -Z.
class_name SwingDoor
extends Node3D

signal asked(door: SwingDoor)

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sfx := preload("res://scripts/sfx.gd")
const MATS := {"wood": "res://materials/doors/door_wood.tres", "steel": "res://materials/doors/door_steel.tres"}
const AJAR := 0.12  # radians: how far a shutting leaf waits open while somebody stands in the doorway
const EDGE_U := Vector2(0.003, 0.018)  # the plain strip at the hinge edge of the picture, used for the narrow sides and the frame

static var _meshes := {}  # "kind|w|h" -> ArrayMesh, shared by doors of one size

var kind := "wood"
var width := 1.0     # of the gap in the wall
var height := 2.2
var want := 0        # 0 shut, +1 / -1 open to that side (+1 = the free edge goes to local -Z)
var only_from := 0   # 1 / -1: the bolt is on that side (local Z): it opens only from there and then stays open (#1164)
var free_sides := {1: true, -1: true}  # sides where the leaf does not hit anything (set by the manager)
var body: StaticBody3D
var interactable: InteractableScript
var occupied_fn: Callable  # () -> bool: somebody stands in the doorway

var _cfg: Dictionary
var _pivot: Node3D
var _shape: CollisionShape3D
var _angle := 0.0
var _quiet := false

# axis "x": the wall runs along x; a..b = the gap along the wall, c = the middle of the wall. flip = hinges at b instead of a.
func setup(axis: String, a: float, b: float, c: float, y: float, top: float, door_kind: String, flip: bool, draw_end: float) -> void:
	_cfg = GameData.load_data("doors")["DOORS"]
	kind = door_kind
	width = b - a
	height = top
	var hinge := b if flip else a
	position = Vector3(hinge, y, c) if axis == "x" else Vector3(c, y, hinge)
	rotation.y = (0.0 if axis == "x" else -PI / 2.0) + (PI if flip else 0.0)
	_build(draw_end)

func is_open() -> bool:
	return want != 0

## True once the leaf has stopped moving.
func is_still() -> bool:
	return is_equal_approx(_angle, _target())

## The middle of the doorway on the floor, in the world.
func middle() -> Vector3:
	return to_global(Vector3(width / 2.0, 0.0, 0.0))

## Is a body standing at `feet` (world) in the way of the shut leaf?
func in_doorway(feet: Vector3) -> bool:
	var p := to_local(feet)
	var r := float(_cfg["bodyRadius"])
	return p.x > -r and p.x < width + r and absf(p.z) < r + 0.05 and p.y > -1.7 and p.y < height

## The side to open to for somebody at `from`: away from him, unless something stands there.
func side_away_from(from: Vector3) -> int:
	var side := 1 if to_local(from).z >= 0.0 else -1
	return side if free_sides[side] else -side

## Bolted for somebody standing at `from`?
func bolted_for(from: Vector3) -> bool:
	return only_from != 0 and not is_open() and signf(to_local(from).z) != float(only_from)

func set_want(to: int, quiet := false, instant := false) -> void:
	if to == want and not instant:
		return
	want = to
	_quiet = quiet
	var texts: Dictionary = _cfg["texts"]
	interactable.prompt_text = String(texts["shut"] if is_open() else texts["open"])
	if instant:
		_angle = _target()
		_pivot.rotation.y = _angle
		_shape.disabled = is_open()
		set_process(false)
		return
	if is_open():
		_shape.set_deferred("disabled", true)  # passable as soon as it moves
	set_process(true)
	var v: Dictionary = _cfg["volume"]
	_sound("doorCreakSteel" if kind == "steel" else "doorCreak", float(v["creakQuiet"] if quiet else v["creak"]))

func _target() -> float:
	return want * deg_to_rad(float(_cfg["openDeg"]))

func _process(delta: float) -> void:
	var goal := _target()
	if not is_open() and occupied_fn.is_valid() and absf(_angle) <= AJAR + 0.001 and bool(occupied_fn.call()):
		return  # it waits, a hand's width open, until the doorway is clear: nobody gets stuck in the leaf
	var stop := goal
	if not is_open() and absf(_angle) > AJAR:
		stop = signf(_angle) * AJAR
	_angle = move_toward(_angle, stop, float(_cfg["slowSpeed"] if _quiet else _cfg["speed"]) * delta)
	_pivot.rotation.y = _angle
	if not is_equal_approx(_angle, goal):
		return
	set_process(false)
	if not is_open():
		_shape.set_deferred("disabled", false)
		var v: Dictionary = _cfg["volume"]
		_sound("doorShutSteel" if kind == "steel" else "doorShut", float(v["shutQuiet"] if _quiet else v["shut"]))

func _sound(sound: String, volume: float) -> void:
	var v: Dictionary = _cfg["volume"]
	var p := Sfx.play_at(body, sound, volume, float(v["unitSize"]))
	if p != null and _quiet:
		p.pitch_scale *= float(v["quietPitch"])

# --- building ---------------------------------------------------------------------------------------------------------

func _build(draw_end: float) -> void:
	var t := float(_cfg["thick"])
	var fw := float(_cfg["frameW"])
	var hinge_x := fw + t / 2.0 + 0.002  # so the opened leaf lies beside the frame, not in it
	var leaf_w := width - hinge_x - fw - 0.004
	var leaf_h := height - fw - 0.004
	var mat := load(MATS[kind]) as Material
	# The part that blocks: the whole gap, fixed in the wall. Moving it is not needed, it is only there while the door is shut.
	body = StaticBody3D.new()
	body.name = "Body"
	body.set_meta("surface", "metal" if kind == "steel" else "wood")
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, t)
	_shape.shape = box
	_shape.position = Vector3(width / 2.0, height / 2.0, 0.0)
	body.add_child(_shape)
	add_child(body)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_pivot.position.x = hinge_x
	add_child(_pivot)
	_show(_pivot, "Leaf", _leaf_mesh(leaf_w, leaf_h, t, mat), draw_end)
	_show(self, "Frame", _frame_mesh(fw, float(_cfg["frameD"]), mat), draw_end)
	# What you look at: a bit thicker than the leaf, so the ray meets it before the solid part.
	interactable = InteractableScript.new()
	interactable.name = "Interactable"
	interactable.max_distance = float(_cfg["reach"])
	interactable.usable_cuffed = true  # pushed with the shoulder: cuffed hands must not lock you in a room
	interactable.prompt_text = String((_cfg["texts"] as Dictionary)["open"])
	interactable.add_box(Vector3(leaf_w, leaf_h, t + 0.08), Vector3(leaf_w / 2.0, leaf_h / 2.0, 0.0))
	interactable.used.connect(func() -> void: asked.emit(self))
	_pivot.add_child(interactable)
	set_process(false)

func _show(parent: Node3D, node_name: String, mesh: Mesh, draw_end: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.visibility_range_end = draw_end
	mi.visibility_range_end_margin = float(_cfg["drawMargin"])
	if node_name == "Frame":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it sits in the wall, which already throws one
	parent.add_child(mi)

# The leaf from the hinge along +X. The picture: left half = front (+Z), right half = back; in both the hinge is on the left.
func _leaf_mesh(w: float, h: float, t: float, mat: Material) -> ArrayMesh:
	var key := "leaf|%s|%.3f|%.3f" % [kind, w, h]
	if _meshes.has(key):
		return _meshes[key]
	var y0 := 0.012  # a gap over the floor (some floors are drawn 1.5 cm up)
	var z := t / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, [Vector3(0, y0, z), Vector3(w, y0, z), Vector3(w, h, z), Vector3(0, h, z)], Rect2(0.0, 0.0, 0.5, 1.0))
	_quad(st, [Vector3(w, y0, -z), Vector3(0, y0, -z), Vector3(0, h, -z), Vector3(w, h, -z)], Rect2(1.0, 0.0, -0.5, 1.0))
	_sides(st, Vector3(0, y0, -z), Vector3(w, h, z))
	st.set_material(mat)
	var mesh := st.commit()
	# The handle: a plate and a lever on both faces, dark steel, at 1 m.
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [1.0, -1.0]:
		_block(hs, Vector3(w - 0.105, 0.9, z), Vector3(w - 0.06, 1.1, z + 0.006), s)
		_block(hs, Vector3(w - 0.095, 1.0, z + 0.006), Vector3(w - 0.07, 1.025, z + 0.05), s)
		_block(hs, Vector3(w - 0.2, 1.0, z + 0.035), Vector3(w - 0.07, 1.025, z + 0.055), s)
	hs.set_material(load("res://materials/js/js_steel_dark_light.tres") as Material)
	hs.commit(mesh)
	_meshes[key] = mesh
	return mesh

# Two posts and a head round the gap.
func _frame_mesh(fw: float, d: float, mat: Material) -> ArrayMesh:
	var key := "frame|%s|%.3f|%.3f" % [kind, width, height]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bx in [[0.0, fw, 0.0, height], [width - fw, width, 0.0, height], [fw, width - fw, height - fw, height]]:
		_block(st, Vector3(bx[0], bx[2], -d / 2.0), Vector3(bx[1], bx[3], d / 2.0), 1.0)
	st.set_material(mat)
	_meshes[key] = st.commit()
	return _meshes[key]

# A box; side -1 mirrors it to the other face of the leaf.
func _block(st: SurfaceTool, lo: Vector3, hi: Vector3, side: float) -> void:
	if side < 0.0:
		var z0 := lo.z
		lo.z = -hi.z
		hi.z = -z0
	_edge(st, [Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)])
	_edge(st, [Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z)])
	_sides(st, lo, hi)

# The four narrow faces of a box (all but +Z and -Z).
func _sides(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	_edge(st, [Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z)])
	_edge(st, [Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z)])
	_edge(st, [Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z)])
	_edge(st, [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)])

func _edge(st: SurfaceTool, p: Array) -> void:
	var v0: float = 1.0 - clampf(p[2].y / height, 0.0, 1.0)
	var v1: float = 1.0 - clampf(p[0].y / height, 0.0, 1.0)
	_quad(st, p, Rect2(EDGE_U.x, v0, EDGE_U.y - EDGE_U.x, v1 - v0))

# p = bottom left, bottom right, top right, top left as seen from outside; uv = the part of the picture on it.
func _quad(st: SurfaceTool, p: Array, uv: Rect2) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
	var uvs := [Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y), uv.position]
	for i in [0, 2, 1, 0, 3, 2]:  # clockwise = the front in Godot
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex(p[i])
