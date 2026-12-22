# The list of keys (#672): a typed sheet glued inside the door of the settings cabinet, with a red celluloid runner that slides
# to the line you are on, like the one on an office calendar. Only the paper and where its lines are; the words are ink
# (world_ink.gd), what they say comes from the real keys (menu_keys.gd). Picture: title_cabinet_more_art.gd.
# Local space: x right and y up as you read it, the hinge of the door at x 0, the middle of the door at y 0.
extends "res://scripts/title_cabinet_part.gd"

const Art := preload("res://scripts/title_cabinet_more_art.gd")
const LEFT := 0.008  # from the hinge to the paper

var _runner: Node3D
var _paper: MeshInstance3D
var _typed: MeshInstance3D  # the same paper with typing painted on it, for looking at from further away
var _rest := 0.0
var _goal := 0.0
var _rows := {}      # id -> height of its line

func build(from: Node3D) -> void:
	_set = from
	var size: Vector2 = Art.PAPER
	_paper = _set._quad("cab_keys", Vector3(LEFT, size.y * 0.5, 0), Vector3(size.x, 0, 0), Vector3(0, -size.y, 0), self)
	_typed = _set._quad("cab_type", Vector3(LEFT, size.y * 0.5, 0), Vector3(size.x, 0, 0), Vector3(0, -size.y, 0), self)
	_rest = size.y * 0.5 - Art.LINES["remark"].position.y - 0.0005
	_goal = _rest
	_runner = Node3D.new()
	_runner.position = Vector3(LEFT, _rest, 0.004)
	add_child(_runner)
	var h: float = Art.ROW
	var t := 0.0042
	for b: Rect2 in [Rect2(-0.004, h * 0.5 + t, size.x + 0.008, t), Rect2(-0.004, -h * 0.5, size.x + 0.008, t), Rect2(-0.004, h * 0.5, 0.009, h), Rect2(size.x - 0.005, h * 0.5, 0.009, h)]:
		_set._quad("cab_runner", Vector3(b.position.x, b.position.y, 0), Vector3(b.size.x, 0, 0), Vector3(0, -b.size.y, 0), _runner, Rect2(0.0, 0.0, b.size.x / 0.5, b.size.y / 0.03))

# The runner goes to the line of `id`; for anything that is not a line it waits over the remarks.
func point_to(id: String, now := false) -> void:
	_goal = _rows.get(id, _rest)
	if now:
		_runner.position.y = _goal

# The words are ink on whole pixels, there only once you stand in front of them; until then painted type takes their place.
func from_afar(on: bool) -> void:
	_typed.visible = on
	_paper.visible = not on

func _process(delta: float) -> void:
	_runner.position.y = lerpf(_runner.position.y, _goal, 1.0 - exp(-24.0 * delta))
	_runner.visible = not _rows.is_empty() and absf(_runner.position.y - _rest) > 0.002

func _spot(r: Rect2) -> Dictionary:  # a place on the paper in metres from its top left -> middle and half in the world
	var c := r.get_center()
	return {"at": _out(Vector3(LEFT + c.x, Art.PAPER.y * 0.5 - c.y, 0.001)), "half": r.size * 0.5 * global_basis.get_scale().x}

# lines: [{head: String} | {id, kind, text, tail}], top to bottom. Returns {controls, notes} for world_screen.gd.
func written(lines: Array, title: String, reset: String) -> Dictionary:
	var list := []
	var notes := [_note("title", Art.LINES["title"], {"text": title, "hug": Vector2(0.0, 0.5)}), _note("remark", Art.LINES["remark"], {"text": "", "hug": Vector2.ZERO, "lines": 4})]
	var y: float = Art.FIRST
	_rows = {}
	for l: Dictionary in lines:
		var head := l.has("head")
		if head and y > Art.FIRST:
			y += Art.GROUP_GAP
		# A line of type is a little taller than the step between lines: the tails of the letters may touch, as on a real machine
		var r := Rect2(Art.MARGIN, y - (Art.TYPE - Art.ROW) * 0.5, Art.PAPER.x - 2.0 * Art.MARGIN, Art.TYPE)
		if head:
			notes.append(_note("head" + l["head"], r, {"text": l["head"], "hug": Vector2(0.0, 0.5)}))
		else:
			var c := _spot(Rect2(0.0, y, Art.PAPER.x, Art.ROW))
			c.merge({"id": l["id"], "kind": l["kind"], "plate": _spot(r)})
			c["plate"].merge({"text": l["text"], "tail": l["tail"], "hug": Vector2(0.0, 0.5)})
			_rows[l["id"]] = Art.PAPER.y * 0.5 - y - Art.ROW * 0.5
			list.append(c)
		y += Art.ROW
	var stamp := _spot(Art.LINES["stamp"])
	stamp.merge({"id": "reset", "kind": "button", "plate": _spot((Art.LINES["stamp"] as Rect2).grow(-0.002))})
	stamp["plate"].merge({"text": reset, "ink": Palette.GUARD_ARMBAND})
	list.append(stamp)
	return {"controls": list, "notes": notes}

func _note(id: String, r: Rect2, more: Dictionary) -> Dictionary:
	var n := _spot(r)
	n["id"] = id
	n.merge(more)
	return n
