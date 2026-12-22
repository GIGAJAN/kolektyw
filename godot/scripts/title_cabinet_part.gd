# What the parts of the settings cabinet share (#671, #672): the title's building blocks, things that move to their value by
# themselves, painted labels, and turning their own metres into the world points that world_screen.gd wants.
extends Node3D

var _set: Node3D       # title_stairwell_set.gd lends its building blocks
var _want := {}        # id -> what a control should show, 0..1
var _shown := {}

# What a control shows: 0..1 along its scale, or 0 / 1 for a switch. It moves there by itself.
func show_value(id: String, t: float, now := false) -> void:
	_want[id] = t
	if now or not _shown.has(id):
		_shown[id] = t
		_pose(id)

func _process(delta: float) -> void:
	for id: String in _want:
		if _shown[id] != _want[id]:
			_shown[id] = move_toward(lerpf(_shown[id], _want[id], 1.0 - exp(-22.0 * delta)), _want[id], delta * 0.2)
			_pose(id)

func _pose(_id: String) -> void:
	pass

func _out(p: Vector3) -> Vector3:
	return global_transform * p

# Controls written in this part's own metres -> world, each with its label (`plates`: middles, `sizes`: places on the sheet of
# labels; `loose`: labels that hang free, already in the world).
func _finish_list(list: Array, plates: Dictionary, sizes: Dictionary, loose := {}) -> Array:
	var s: float = global_basis.get_scale().x
	for c: Dictionary in list:
		var id: String = c["id"]
		c["at"] = _out(c["at"])
		c["half"] = (c["half"] as Vector2) * s
		c["plate"] = {"at": loose[id] if loose.has(id) else _out(plates[id]), "half": ((sizes[id] as Rect2).size * 0.5 - Vector2(0.007, 0.001)) * s}
	return list

func _part(sheet: Vector2, r: Rect2) -> Rect2:  # a place on a picture given in metres -> uv
	return Rect2(r.position / sheet, r.size / sheet)

func _plate(tex: String, r: Rect2, sheet: Vector2, at: Vector3, parent: Node3D, roll: float) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees.z = roll
	parent.add_child(n)
	_set._quad(tex, Vector3(-r.size.x * 0.5, r.size.y * 0.5, 0), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), n, _part(sheet, r))
