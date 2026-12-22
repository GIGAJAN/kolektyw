# The mailboxes of the title stairwell (#674): playing with friends happens on them. Box 1 is the host's, 2 and 3 are for friends
# (one box for each player, by his colour): a name on a strip of paper stuck under the slot. What you can do is written on plasters.
# A double page of squared paper hangs over the lower boxes: the address stands on it, with the pencil it is written with. Box 4
# hangs open; while you are the host the cellar key is in it. What is written and what can be done: net_lobby.gd; here is only
# where it is. Pictures: title_mail_art.gd. Camera, picking, typing: world_screen.gd.
# Local space: the middle of the block is 0, x right, y up, z out of the boxes; places on it are metres from its top left.
extends "res://scripts/title_cabinet_part.gd"

const Art := preload("res://scripts/title_mail_art.gd")
const Labels := preload("res://scripts/title_cabinet_art.gd")
const BoardArt := preload("res://scripts/title_board_art.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const SIZE := Vector2(0.88, 0.5)
const DEEP := 0.2
const FACE := 0.106        # in front of the most crooked door
const OPEN := 3            # number 4: its door hangs open
const GONE := 7            # number 8: no door at all
const SLIP_AT := Vector2(0.209, 0.246)
const TAG_AT := Vector2(0.77, 0.285)
const TILT := 0.6          # degrees the slip hangs crooked; the words on it stay on whole pixels

var _strips: Array[Node3D] = []
var _own: Node3D           # the plaster on your own box
var _start: Node3D         # the plaster on box 4
var _key: Node3D
var _letter: Node3D        # what lies in box 4 while there is no key in it
var _join: Node3D
var _stroke: Node3D
var _stamp: Node3D
var _pencil: Node3D
var _pencil_home: Transform3D
var _swing := 1.0          # the key still swings on its nail

func build(from: Node3D) -> void:
	_set = from
	var rng := RandomNumberGenerator.new()
	rng.seed = 674
	for i in 8:
		var part := Rect2(i % 4 * 0.25, i / 4 * 0.5, 0.25, 0.5)
		var c := _spot((Vector2(i % 4, i / 4) + Vector2(0.5, 0.5)) * Art.BOX, 0.0)
		if i in [OPEN, GONE]:
			_hole(c)
		else:
			_set._box("mail", c, Vector3(Art.BOX.x - 0.003, Art.BOX.y - 0.003, DEEP + rng.randf_range(-0.006, 0.01)), self, part)
	# Number 4: bent open, it drags on its lower hinge
	var h := Node3D.new()
	h.position = _spot(Vector2(0.876, 0.125), DEEP * 0.5)
	h.rotation_degrees = Vector3(0, 104, -3.5)
	add_child(h)
	_set._quad("mail", Vector3(-0.216, 0.122, 0.004), Vector3(0.216, 0, 0), Vector3(0, -0.244, 0), h, Rect2(0.75, 0, 0.25, 0.5))
	_set._quad("mail_door_in", Vector3(0.0, 0.122, -0.003), Vector3(-0.216, 0, 0), Vector3(0, -0.244, 0), h)
	# Number 8: of its door only the hinges are left, one with a rag of tin on it
	for y: float in [0.3, 0.445]:
		_set._box("steel", _spot(Vector2(0.666, y), DEEP * 0.5 + 0.004), Vector3(0.009, 0.026, 0.009), self)
	var rag := _set._quad("mail", _spot(Vector2(0.668, 0.432), DEEP * 0.5 + 0.004), Vector3(0.026, 0.004, 0.018), Vector3(0.004, -0.034, 0.008), self, Rect2(0.76, 0.86, 0.03, 0.07)) as MeshInstance3D
	rag.name = "Rag"
	# Case of the block: a roof somebody sat on, sides, and on top the paper of last week
	var roof := Node3D.new()
	roof.position = Vector3(0.0, SIZE.y * 0.5 + 0.008, 0.004)
	roof.rotation_degrees = Vector3(1.5, 0.0, 0.5)
	add_child(roof)
	_set._box("mail_side", Vector3.ZERO, Vector3(0.92, 0.016, 0.236), roof, Rect2(0, 0, 1, 0.08))
	for x: float in [-0.449, 0.449]:
		_set._box("mail_side", Vector3(x, 0.0, -0.004), Vector3(0.014, SIZE.y + 0.004, 0.212), self)
	_junk()
	for i in 3:
		_strips.append(_label("strip%d" % i, Vector2(i, 0) * Art.BOX + Art.STRIP.position, [-0.7, 0.9, -0.4][i], 0.001))
	_own = _label("own", Art.PLASTER.position, 0.5, 0.0015)
	_start = _label("start", Vector2(OPEN, 0) * Art.BOX + Art.PLASTER.position, -0.6, 0.004)
	_start.add_child(_cloth_back())
	_slip()
	_key_and_letter()
	_back_tag()
	show_room({"me": 0, "names": {0: ""}, "action": {}, "start": false, "join": false, "cross": false, "full": false, "head": "", "line": {}, "says": "", "bad": false})

func _spot(p: Vector2, over: float) -> Vector3:
	return Vector3(p.x - SIZE.x * 0.5, SIZE.y * 0.5 - p.y, over)

func _hole(c: Vector3) -> void:  # a box without its door
	var x := Art.BOX.x * 0.5 - 0.002
	var y := Art.BOX.y * 0.5 - 0.002
	var z := DEEP * 0.5
	_set._quad("mail_hole", c + Vector3(-x, y, -z), Vector3(x * 2.0, 0, 0), Vector3(0, -y * 2.0, 0), self)
	_set._quad("mail_hole", c + Vector3(-x, y, z), Vector3(0, 0, -z * 2.0), Vector3(0, -y * 2.0, 0), self)
	_set._quad("mail_hole", c + Vector3(x, y, -z), Vector3(0, 0, z * 2.0), Vector3(0, -y * 2.0, 0), self)
	_set._quad("mail_hole", c + Vector3(-x, -y, -z), Vector3(x * 2.0, 0, 0), Vector3(0, 0, z * 2.0), self, Rect2(0, 0.7, 1, 0.3))
	_set._quad("mail_hole", c + Vector3(-x, y, z), Vector3(x * 2.0, 0, 0), Vector3(0, 0, -z * 2.0), self, Rect2(0, 0, 1, 0.3))
	for s: float in [-1.0, 1.0]:  # the raw rim of the tin
		_set._box("mail_side", c + Vector3(s * (x - 0.002), 0, z), Vector3(0.006, y * 2.0, 0.006), self, Rect2(0.3 + s * 0.2, 0, 0.06, 1))
		_set._box("mail_side", c + Vector3(0, s * (y - 0.002), z), Vector3(x * 2.0, 0.006, 0.006), self, Rect2(0, 0.5 + s * 0.3, 1, 0.03))

func _junk() -> void:
	var paper := func(at: Vector3, turn: Vector3, i: int, size := Vector2(0.15, 0.2)) -> void:
		var n := Node3D.new()
		n.position = at
		n.rotation_degrees = turn
		add_child(n)
		var half := size * 0.5  # bent in the middle, no paper lies flat for long
		_set._quad("mail_junk", Vector3(-half.x, half.y, 0.0), Vector3(size.x, 0, 0), Vector3(0, -half.y, 0.007), n, Rect2(i * 0.25, 0.0, 0.25, 0.5))
		_set._quad("mail_junk", Vector3(-half.x, 0.0, 0.007), Vector3(size.x, 0, 0), Vector3(0, -half.y, -0.005), n, Rect2(i * 0.25, 0.5, 0.25, 0.5))
	# In number 8, on the roof, and on the floor under it all
	paper.call(_spot(Vector2(0.79, 0.445), 0.02), Vector3(-24, 14, 5), 0)
	paper.call(_spot(Vector2(0.74, 0.462), 0.055), Vector3(-72, -10, -8), 2)
	paper.call(_spot(Vector2(0.27, -0.022), 0.02), Vector3(-84, 0, 24), 3)
	for f: Array in [[Vector3(-0.3, -1.343, 0.2), 20.0, 1], [Vector3(0.02, -1.341, 0.36), -50.0, 0], [Vector3(0.25, -1.343, 0.16), 75.0, 2], [Vector3(-0.08, -1.337, 0.25), 140.0, 3], [Vector3(0.38, -1.342, 0.44), 10.0, 1]]:
		paper.call(f[0], Vector3(-90.0, f[1], 0.0), f[2])

# A thing cut out of the sheet of labels, `at` = its top left on the block; it turns round its middle.
func _label(id: String, at: Vector2, turn: float, over: float) -> Node3D:
	var r: Rect2 = Art.LABELS[id]
	var n := Node3D.new()
	n.position = _spot(at + r.size * 0.5, FACE + over)
	n.rotation_degrees.z = turn
	add_child(n)
	_set._quad("mail_labels", Vector3(-r.size.x * 0.5, r.size.y * 0.5, 0), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), n, _part(Art.LABEL_SHEET, r))
	return n

func _cloth_back() -> Node3D:  # plaster over a hole: a bit of tin behind it, or it would hang on nothing
	var n := Node3D.new()
	_set._box("mail_side", Vector3(0, 0, -0.007), Vector3(0.216, 0.05, 0.004), n, Rect2(0, 0.6, 0.7, 0.09))
	return n

func _slip() -> void:
	var n := Node3D.new()
	n.position = _spot(SLIP_AT + Art.SLIP * 0.5, FACE + 0.003)
	n.rotation_degrees.z = TILT
	add_child(n)
	var w: float = Art.SLIP.x
	var h: float = Art.SLIP.y
	# Its lower corners lift off the boxes
	_set._quad("mail_slip", Vector3(-w * 0.5, h * 0.5, 0), Vector3(w, 0, 0), Vector3(0, -h * 0.8, 0), n, Rect2(0, 0, 1, 0.8))
	_set._quad("mail_slip", Vector3(-w * 0.5, -h * 0.3, 0), Vector3(w, 0, 0), Vector3(0, -h * 0.2, 0.006), n, Rect2(0, 0.8, 1, 0.2))
	for x: float in [-0.19, 0.2]:  # held by two nails knocked straight through the tin
		_set._bar("steel", Vector3(x, h * 0.5 - 0.005, -0.004), Vector3(x + 0.002, h * 0.5 - 0.001, 0.012), 0.0055, 0.0055, n)
	_join = _label("join", SLIP_AT + Vector2(Art.SLIP.x - 0.146, Art.SLIP.y - 0.068), -1.2, 0.011)
	_stroke = _mark(Art.STROKE, SLIP_AT + Art.LINE.position + Vector2(0.0, 0.006), 0.0)
	_stamp = _mark(Art.STAMP, SLIP_AT + Vector2(0.03, 0.2), 3.5, 0.0105)
	_pencil = Node3D.new()
	add_child(_pencil)
	_set._bar("board_frame", Vector3(0.0, 0.0, 0.012), Vector3(0.0, 0.0, 0.078), 0.0072, 0.0072, _pencil)
	_set._bar("tag", Vector3(0.0, 0.0, 0.004), Vector3(0.0, 0.0, 0.013), 0.0048, 0.0048, _pencil)
	_set._bar("steel", Vector3.ZERO, Vector3(0.0, 0.0, 0.005), 0.0022, 0.0022, _pencil)
	_pencil_home = Transform3D(Basis.from_euler(Vector3(deg_to_rad(4), deg_to_rad(66), 0)), _spot(Vector2(0.5, -0.026), 0.07))
	_pencil.transform = _pencil_home

func _mark(r: Rect2, at: Vector2, turn: float, over := 0.006) -> Node3D:
	var n := Node3D.new()
	n.position = _spot(at + r.size * 0.5, FACE + over)
	n.rotation_degrees.z = turn
	add_child(n)
	_set._quad("mail_marks", Vector3(-r.size.x * 0.5, r.size.y * 0.5, 0), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), n, _part(Art.MARKS, r))
	return n

func _key_and_letter() -> void:
	var c := _spot((Vector2(OPEN, 0) + Vector2(0.5, 0.5)) * Art.BOX, 0.0)
	_set._bar("steel", c + Vector3(-0.002, 0.094, -DEEP * 0.5), c + Vector3(0.0, 0.1, -0.02), 0.006, 0.006, self)  # a nail through the back
	_key = Node3D.new()
	_key.position = c + Vector3(0.0, 0.098, -0.03)
	add_child(_key)
	for i in 4:  # as in title_key.gd: one sheet, four deep
		_set._quad("key", Vector3(-0.03, 0.014, -0.0012 * i), Vector3(0.07, 0, 0), Vector3(0, -0.17, 0), _key)
	_key.scale = Vector3.ONE * 0.86
	_letter = Node3D.new()
	_letter.position = c + Vector3(-0.02, -0.04, 0.0)
	_letter.rotation_degrees = Vector3(-14, 10, 7)
	add_child(_letter)
	_set._quad("tag", Vector3(-0.06, 0.08, 0), Vector3(0.12, 0, 0), Vector3(0, -0.16, 0), _letter, Rect2(0.1, 0.72, 0.8, 0.2))

func _back_tag() -> void:  # the same cardboard tag as in the cabinet and on the board, on the hinge of number 8
	var r: Rect2 = Labels.LABELS["back"]
	var n := Node3D.new()
	n.position = _spot(TAG_AT, FACE + 0.012)
	n.rotation_degrees.z = 2.5
	add_child(n)
	_set._bar("steel", Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.003, 0.008), 0.005, 0.005, n)
	for x: float in [-0.004, 0.004]:
		_set._bar("tag", Vector3(x * 0.3, 0.002, 0.003), Vector3(x, -0.022, 0.002), 0.002, 0.002, n)
	_set._quad("cab_labels", Vector3(-r.size.x * 0.5, -0.012, 0.002), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), n, _part(Labels.LABEL_SHEET, r))

# ---- the room ----

# room: me = your box, names = {box: name}, host = the box marked as the host's or -1 (then hostMark = the word),
#   name = {get, set, max, letters} when you can write your name, action = {id, text} on your own box, start = the text or "",
#   head / line {text, and get, set, max, letters, enter when you write it, or id when it can be picked} / says = the slip,
#   join = the text or "", cross = the address is struck out, full = the stamp, bad = `says` is in red, back = the text
func show_room(room: Dictionary) -> Dictionary:
	var list := []
	var notes := []
	var me: int = room["me"]
	var act: Dictionary = room["action"]  # first in the list: whoever comes by the keyboard must not write over his name at once
	if not act.is_empty():
		list.append(_control(act["id"], "button", Rect2(Vector2(me, 0) * Art.BOX + Art.PLASTER.position, Art.PLASTER.size), {"text": act["text"], "lines": 2}))
	for i in 3:
		_strips[i].visible = room["names"].has(i)
		if not _strips[i].visible:
			continue
		var r := Rect2(Vector2(i, 0) * Art.BOX + Art.STRIP.position, Art.STRIP.size).grow_individual(0.0, -0.002, 0.0, -0.002)
		var host: bool = room.get("host", -1) == i
		if host:
			notes.append(_note("host_mark", Rect2(r.position + Vector2(0, r.size.y * 0.5), r.size * Vector2(1, 0.5)), {"text": room["hostMark"], "ink": Palette.EYE_VEIN_DARK}))
			r.size.y *= 0.5
		var words := {"text": room["names"][i], "lines": 1 if host else 2}
		if i == me and room.has("name"):
			list.append(_control("name", "text", r, words).merged(room["name"]))
		else:
			notes.append(_note("name%d" % i, r, words))
	_own.position = _spot(Vector2(me, 0) * Art.BOX + Art.PLASTER.get_center(), _own.position.z)
	_own.visible = not act.is_empty()
	var start: bool = room["start"] is String and room["start"] != ""
	if start and not _key.visible:
		_swing = 1.0
	_start.visible = start
	_key.visible = start
	_letter.visible = not start
	if start:
		var c := _control("start", "button", Rect2(Vector2(OPEN, 0) * Art.BOX + Art.PLASTER.position, Art.PLASTER.size), {"text": room["start"], "lines": 2})
		var whole := _place(Rect2(Vector2(OPEN, 0) * Art.BOX, Art.BOX))
		c.merge({"at": whole["at"], "half": whole["half"]}, true)
		list.append(c)
	# The slip
	notes.append(_note("head", _on_slip(Art.HEAD), {"text": room["head"], "hug": Vector2(0.0, 0.5)}))
	var line: Dictionary = room["line"]
	var at := _on_slip(Art.LINE)
	var pencilled := {"text": line.get("text", ""), "hug": Vector2(0.0, 1.0), "ink": Palette.PANEL_DARK}
	if line.has("get"):
		list.append(_control("addr", "text", at, pencilled).merged(line))
	elif line.has("id"):
		list.append(_control(line["id"], "button", at, pencilled))
	else:
		notes.append(_note("addr", at, pencilled))
	var join: bool = room["join"] is String and room["join"] != ""
	notes.append(_note("says", _on_slip(Art.SAYS), {"text": room["says"], "hug": Vector2.ZERO, "lines": 7, "ink": Palette.EYE_VEIN_DARK if room["bad"] else Palette.NEAR_BLACK}))
	_join.visible = join
	if join:
		var r: Rect2 = Art.LABELS["join"]
		list.append(_control("join", "button", Rect2(SLIP_AT + Vector2(Art.SLIP.x - 0.146, Art.SLIP.y - 0.068), r.size), {"text": room["join"], "lines": 2}))
	_stroke.visible = room["cross"]
	_stamp.visible = room["full"]
	if room.has("back"):
		var size: Vector2 = Labels.LABELS["back"].size
		list.append(_control("back", "button", Rect2(TAG_AT + Vector2(-size.x * 0.5 + 0.007, 0.026), size - Vector2(0, 0.014)), {"text": room["back"], "lines": 2}))
	return {"controls": list, "notes": notes}

func uncross() -> void:  # you are writing another one
	_stroke.visible = false
	_stamp.visible = false

func _on_slip(r: Rect2) -> Rect2:
	return Rect2(SLIP_AT + r.position, r.size)

func _place(r: Rect2) -> Dictionary:
	return {"at": _out(_spot(r.get_center(), FACE)), "half": r.size * 0.5}

func _note(id: String, r: Rect2, words: Dictionary) -> Dictionary:
	return _place(r).merged({"id": id}).merged(words)

func _control(id: String, kind: String, r: Rect2, words: Dictionary) -> Dictionary:
	return _place(r).merged({"id": id, "kind": kind, "plate": _place(r).merged(words)})

# Straight in front of the block (it sags, and so do you), looking a little below its middle: the caption stands there.
func pose(near: Dictionary) -> Dictionary:
	var low := -float(near["low"])
	return {"pos": _out(Vector3(0, low, FACE + float(near["away"]))), "rot": rotation_degrees, "fov": float(near["fov"]), "wide": float(near["wide"]),
		"look": _out(Vector3(0, low, FACE)), "roam": true, "sideways": 2.2, "seconds": float(near["seconds"])}

# The point of the pencil goes to the end of what you are writing; else it lies on the roof.
func follow(screen: Node, here: bool) -> void:
	var to := _pencil_home
	if here and screen.writing != "" and screen.focused == screen.writing and not screen.is_moving():
		var l: Label = screen._ink._labels[screen.writing]
		var p := l.position + l.size * Vector2(1.0, 0.8)
		var deep: float = (screen.camera.global_position - _out(Vector3(0, 0, FACE + 0.004))).dot(screen.camera.global_basis.z)
		to = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-38), deg_to_rad(52), 0)), to_local(screen.camera.project_position(p, deep)))
	_pencil.transform = _pencil.transform.interpolate_with(to, 1.0 - exp(-14.0 * get_process_delta_time()))

func _process(delta: float) -> void:
	_swing = maxf(0.0, _swing - delta * 0.45)
	_key.rotation_degrees.z = 5.0 + sin(_swing * 26.0) * 16.0 * _swing * _swing
