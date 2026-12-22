# "Start a new game?" asked with the cellar key (#673). The key comes off its hook to just in front of your eyes, its tag turns
# round and asks; meanwhile the cellar shuts: the stove dies down, the door closes, its padlock snaps. Two answers, both things:
# the padlock (the key opens it, a new fire is lit, the game starts) or the hook (the key goes back, the cellar opens again).
# Only the things and how they move; camera and picking: world_screen.gd, pictures: title_board_art.gd, numbers: data/menu.json.
extends "res://scripts/title_cabinet_part.gd"

const Art := preload("res://scripts/title_board_art.gd")
const HOLD := 2               # its own light layer: the torch would burn out a thing this close to it
const RING := Vector3(0.0, -0.012, 0.0)   # where the string is tied to the key

signal unlocked

var opening := -1.0           # seconds since the key was taken to the padlock; below 0 = not yet

var _cfg: Dictionary
var _key: Node3D
var _tag: Node3D
var _cord: Array[MeshInstance3D] = []
var _key_home: Transform3D
var _tag_home: Transform3D
var _answer := 0.0            # -1 = towards the padlock, 1 = towards the hook
var _answer_to := 0.0
var _hand: OmniLight3D        # the light of the torch thrown back by the wall, only for what you hold
var _hinge: Node3D
var _lock: Node3D
var _shackle: Node3D
var _saved := false

func build(from: Node3D, cfg: Dictionary, saved: bool) -> void:
	_set = from
	_cfg = cfg
	_saved = saved
	var g := Node3D.new()
	g.position = Vector3(1.64, 1.55, -2.485)
	g.rotation_degrees = Vector3(0, -6.0, -2.6)
	g.scale = Vector3.ONE * 1.35
	add_child(g)
	_set._box("keyboard", Vector3.ZERO, Vector3(0.42, 0.3, 0.024), g)
	_key_home = g.transform * Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(-8), deg_to_rad(5))), Vector3(-0.051, 0.008, 0.05))
	_tag_home = g.transform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(6), deg_to_rad(-10), deg_to_rad(8))), Vector3(0.052, -0.024, 0.062))
	_key = Node3D.new()
	add_child(_key)
	for i in 4:  # cut out of one sheet, four deep: thick enough to have an edge
		_set._quad("key", Vector3(-0.03, 0.02, -0.0012 * i), Vector3(0.07, 0, 0), Vector3(0, -0.17, 0), _key)
	_tag = Node3D.new()  # hangs from its hole
	add_child(_tag)
	var t: Vector2 = Art.TAGS
	_set._quad("tag", Vector3(-t.x * 0.5, 0.0095, 0.0006), Vector3(t.x, 0, 0), Vector3(0, -t.y, 0), _tag)
	_set._quad("tag_back", Vector3(t.x * 0.5, 0.0095, -0.0006), Vector3(-t.x, 0, 0), Vector3(0, -t.y, 0), _tag)
	for i in 2:
		_cord.append(_set._box("rag", Vector3.ZERO, Vector3(0.0028, 0.0028, 1.0), self))
	_hand = OmniLight3D.new()
	_hand.light_color = Palette.TORCH_BULB
	_hand.omni_range = 1.2
	_hand.omni_attenuation = 0.6
	_hand.light_specular = 0.0
	_hand.light_cull_mask = HOLD
	add_child(_hand)
	_padlock()
	show_at(0.0, 0.0)

func _padlock() -> void:  # hangs on the hasp of the cellar door and moves with it
	_hinge = _set.cellar_hinge
	_lock = Node3D.new()
	_lock.position = Vector3(-0.735, 0.262, 0.042)
	_lock.scale = Vector3.ONE * 1.25
	_hinge.add_child(_lock)
	_set._box("lock", Vector3(0, -0.075, 0), Vector3(0.108, 0.09, 0.034), _lock)
	_shackle = Node3D.new()
	_shackle.position = Vector3(0.032, -0.034, 0.0)  # turns round its long leg
	_lock.add_child(_shackle)
	for b: Array in [[Vector3(0, -0.01, 0), Vector3(0, 0.044, 0)], [Vector3(-0.064, 0.0, 0), Vector3(-0.064, 0.044, 0)],
			[Vector3(0, 0.042, 0), Vector3(-0.018, 0.06, 0)], [Vector3(-0.064, 0.042, 0), Vector3(-0.046, 0.06, 0)], [Vector3(-0.016, 0.059, 0), Vector3(-0.048, 0.059, 0)]]:
		_set._bar("steel", b[0], b[1], 0.013, 0.013, _shackle)

func _open_lock(k: float) -> void:  # 0 = shut, 1 = the shackle has jumped out and swung aside
	_shackle.position.y = -0.034 + 0.026 * minf(1.0, k * 2.5)
	_shackle.rotation_degrees.y = 48.0 * smoothstep(0.3, 1.0, k)
	_lock.rotation_degrees.z = lerpf(2.0, -11.0, k)

# ---- how it moves ----

func _camera() -> Transform3D:  # where the eye is while you decide
	var p: Array = _cfg["pos"]
	return Transform3D(Basis.IDENTITY, Vector3(p[0], p[1], p[2]))

func _held(what: String) -> Transform3D:  # {at: right, up, away from the eye, turn: degrees, size}
	var h: Dictionary = _cfg[what]
	var turn := Vector3(h["turn"][0], h["turn"][1], h["turn"][2]) * PI / 180.0
	return _camera() * Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * float(h["size"])), Vector3(h["at"][0], h["at"][1], -float(h["at"][2])))

static func _between(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return a.interpolate_with(b, k)

func lean_to(id: String) -> void:  # the key turns to the answer the torch is on
	_answer_to = {"confirmYes": -1.0, "hangBack": 1.0}.get(id, 0.0)

func unlock() -> void:
	if opening < 0.0:
		opening = 0.0

# k: how far from the stairwell (0) to the question (1).
func show_at(k: float, delta: float) -> void:
	var e := smoothstep(0.0, 1.0, k)
	_answer = lerpf(_answer, _answer_to, 1.0 - exp(-9.0 * delta))
	var hand := _held("key")
	hand = _between(hand, _held("keyDoor") if _answer < 0.0 else _held("keyHook"), absf(_answer))
	var tag := _held("tag")
	var on := 0.0    # the key in the padlock
	var open := 0.0  # the padlock
	var fire := 0.0
	if opening >= 0.0:
		var was := opening
		opening += delta
		var t: Dictionary = _cfg["open"]
		on = smoothstep(0.0, float(t["reach"]), opening)
		open = clampf((opening - float(t["turn"])) / 0.18, 0.0, 1.0)
		fire = smoothstep(float(t["turn"]) + 0.15, float(t["end"]) - 0.35, opening)
		if was < float(t["end"]) and opening >= float(t["end"]):
			unlocked.emit()
	_key.transform = _between(_key_home, hand, e)
	if on > 0.0:
		# It comes from where you stand, so you see it slanting into the keyhole; then it turns
		var into := Vector3(-0.62, 0.12, -0.78).normalized()
		var side := Vector3.BACK.cross(into).normalized()
		var turn := lerpf(1.9, 0.6, smoothstep(float(_cfg["open"]["reach"]), float(_cfg["open"]["turn"]), opening))
		var b := (Basis(into, turn) * Basis(side, -into, side.cross(-into))).scaled(Vector3.ONE * 1.1)
		_key.transform = _between(_key.transform, Transform3D(b, _lock.global_transform * Vector3(0.0, -0.071, 0.018) - b * Vector3(0.0, -0.125, 0.0)), on)
	_tag.transform = _between(_tag_home, tag, e)
	if on > 0.0:  # the question has been answered: it drops out of sight
		_tag.position += Vector3(0.03, -0.5, 0.0) * on * on
	_tie()
	_layer(e > 0.02 and on < 0.6)
	_hand.position = _camera() * Vector3(-0.12, 0.16, 0.02)
	_hand.light_energy = float(_cfg["handEnergy"]) * smoothstep(0.0, 0.35, k)
	# The cellar: warm and ajar while the save lives, shut while you hold the key, a new fire once the lock is off
	if _saved:
		var shut := smoothstep(0.15, 0.85, k)
		_hinge.rotation_degrees.y = lerpf(float(_set.ajar), 0.0, shut) + float(_cfg["open"]["swing"]) * fire
		_open_lock(maxf(1.0 - smoothstep(0.8, 0.95, k), open))
		_set.stove_left = lerpf(1.0, 0.0, shut) + 1.5 * fire
	else:
		_open_lock(0.0)

func _tie() -> void:  # two threads from the ring of the key through the hole of the tag
	var a := _key.transform * RING
	var b := _tag.transform.origin
	for i in 2:
		var mid := (a + b) * 0.5
		var d := b - a
		var c := _cord[i]
		var long := maxf(0.001, d.length())
		c.transform = Transform3D(Basis.looking_at(d / long, Vector3.UP if absf(d.y / long) < 0.95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, long)), mid + Vector3(0.0, 0.0025 * (i * 2 - 1), 0.0))

func _layer(held: bool) -> void:
	for n: Node3D in [_key, _tag, self]:
		for m: Node in n.get_children():
			if m is MeshInstance3D and (n != self or m in _cord):
				m.layers = HOLD if held else 1
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if held else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

# ---- for world_screen.gd ----

func pose() -> Dictionary:
	var c := _camera()
	return {"pos": c.origin, "rot": Vector3.ZERO, "fov": float(_cfg["fov"]), "wide": float(_cfg["wide"]), "seconds": float(_cfg["seconds"]),
		"look": Vector3(c.origin.x, c.origin.y, -2.45), "across": true}

func controls(yes: String, no: String) -> Array:
	return [
		{"id": "hangBack", "kind": "button", "at": Vector3(1.7, 1.56, -2.46), "half": Vector2(0.36, 0.22), "aim": Vector3(1.6, 1.52, -2.46), "plate": _plate_of("hangBack", no)},
		{"id": "confirmYes", "kind": "button", "at": Vector3(1.72, 0.72, -2.42), "half": Vector2(0.33, 0.33), "aim": Vector3(1.52, 0.66, -2.4), "plate": _plate_of("confirmYes", yes)},
	]

func _plate_of(id: String, text: String) -> Dictionary:  # in chalk on the wood
	var p: Dictionary = _cfg["words"][id]
	return {"at": Vector3(p["at"][0], p["at"][1], p["at"][2]), "half": Vector2(p["half"][0], p["half"][1]), "text": text, "ink": Palette.TEXT_PAPER}

func question(text: String) -> Dictionary:
	var t := _held("tag")
	var s := t.basis.get_scale().x
	return {"id": "question", "at": t * Vector3(0.0, -Art.TAGS.y * 0.5 + 0.0065, 0.0), "half": Vector2(Art.TAGS.x * 0.5 - 0.0015, 0.0365) * s, "text": text, "ink": Palette.EYE_VEIN_DARK}
