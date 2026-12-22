# The garage as a place (#687, #655): you stand in the yard of a row of lock-ups and your torch picks a vehicle. The small picture,
# the torch and the caption are bench_view.gd, the things in it garage_yard_set.gd. It only shows and says what was picked; the
# rules are vehicle_logic.gd through garage_panel.gd. How a vehicle stands tells what it is to you:
#   too dear = deep in its garage behind a chain, price chalked on the door; within your money = rolled halfway out, price card on
#   the windscreen; yours = out in the yard, door open, keys in, your sack on it; the one you use = under the bulb, lamps lit.
# Numbers: data/garage_yard.json.
extends "res://scripts/bench_view.gd"

const YardSet := preload("res://scripts/garage_yard_set.gd")
const Art := preload("res://scripts/garage_yard_art.gd")

enum Stand { TOO_DEAR, FOR_SALE, MINE, IN_USE }

var stands := {}               # vehicle id -> Stand
var written := {}              # vehicle id -> the price on its door and card
var money: Array[Node3D] = []  # in the tin
var dim := false               # what you cannot pay for is written in grey
var _tw: Tween
var _rng := RandomNumberGenerator.new()
var _paid := ""                # just bought: its card comes off before it rolls out

func _ready() -> void:
	_rng.seed = 687
	start(YardSet.new(), GameData.load_data("garage_yard")["GARAGE_YARD"])
	camera.far = float(_cfg["camera"]["far"])
	camera.environment.background_color = Palette.NIGHT_SKY

# ---- what the panel tells it ----

# `now`: vehicle id -> {stand, price}. The first time everything is simply there; later the vehicles roll to their new places.
func show_state(now: Dictionary) -> void:
	finish()
	var first := stands.is_empty()
	var moved: Array = []
	for id: String in now:
		if stands.get(id, -1) != int(now[id]["stand"]):
			moved.append(id)
		stands[id] = int(now[id]["stand"])
		if written.get(id, -1) != int(now[id]["price"]):
			_write(id, int(now[id]["price"]))
	if first:
		for id: String in stands:
			_set.rides[id].transform = _pose(id)
			_dress(id)
		_set.lamp_over(_lamp_goal())
		return
	if moved.is_empty() and _paid == "":
		return
	var m: Dictionary = _cfg["move"]
	_tw = create_tween()
	if _paid != "":
		_pay(_paid)
	_tw.tween_callback(func() -> void:  # the one you leave goes dark, chains come off
		for id: String in moved:
			_set.bits[id]["chain"].visible = false
			_set.bits[id]["current"].visible = false)
	_tw.tween_property(self, "_lamp_pull", _lamp_goal(), float(m["lamp"])).set_trans(Tween.TRANS_QUAD)
	for id: String in moved:
		var from: Transform3D = _set.rides[id].transform
		var to := _pose(id)
		if not from.is_equal_approx(to):
			_tw.parallel().tween_method(func(k: float) -> void: _set.rides[id].transform = from.interpolate_with(to, k), 0.0, 1.0, float(m["roll"])).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(func() -> void:
		for id: String in moved:
			_set.rides[id].transform = _pose(id)
			_dress(id)
		if focused != "":
			_goal = centre(focused))
	_paid = ""

var _lamp_pull: float:
	get:
		return _set.lamp_x()
	set(x):
		_set.lamp_over(x)

# Call it before show_state(): the money goes into the tin and the card comes off as part of the same move.
func bought(id: String, price: int) -> void:
	finish()
	_paid = id
	for m in money:
		m.queue_free()
	money.clear()
	var c: Dictionary = _cfg["money"]
	var notes := clampi(ceili(log(maxf(1.0, price)) / log(10.0) * float(c["notesPerTenfold"])), 1, int(c["maxNotes"]))
	for i in notes + int(c["coins"]):
		var n: Node3D = _set.banknote() if i < notes else _set.coin()
		n.reparent(_set.tin, false)
		if i < notes:  # stuffed into the tin on end, fanned out
			n.position = Vector3(_rng.randf_range(-0.045, 0.045), 0.105 + _rng.randf_range(0.0, 0.03), _rng.randf_range(-0.045, 0.045))
			n.rotation = Vector3(_rng.randf_range(1.1, 1.5), _rng.randf_range(-1.2, 1.2), _rng.randf_range(1.2, 1.9))
			n.scale = Vector3.ONE * 1.4
		else:
			n.position = Vector3(_rng.randf_range(-0.2, 0.2), 0.004, _rng.randf_range(0.12, 0.2))
			n.scale = Vector3.ONE * 1.6
		n.visible = false
		money.append(n)

func _pay(id: String) -> void:
	var m: Dictionary = _cfg["move"]
	_goal = _set.tin.position + Vector3(0, 0.1, 0)  # you count it into the tin by torchlight
	for n in money:
		_tw.tween_callback(func() -> void: n.visible = true)
		_tw.tween_interval(float(m["pay"]) / money.size())
	var card: Node3D = _set.bits[id]["card"]
	if card != null:
		var home := card.transform
		var down := home.translated(Vector3(0.7, 0.03 - home.origin.y, 0.15)).rotated_local(Vector3.RIGHT, -1.2)
		_tw.tween_method(func(k: float) -> void: card.transform = home.interpolate_with(down, k), 0.0, 1.0, float(m["card"])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tw.tween_callback(func() -> void:
			card.visible = false
			card.transform = home)
	_tw.tween_callback(func() -> void: _goal = centre(id))

# Too dear: you only shake the chain.
func rattle(id: String) -> void:
	finish()
	var chain: Node3D = _set.bits[id]["chain"]
	_tw = create_tween()
	for y: float in [0.05, -0.03, 0.02, 0.0]:
		_tw.tween_property(chain, "position:y", y, 0.06)

# Plays whatever is still moving to its end, so a quick second click never leaves a car in the gate.
func finish() -> void:
	if _tw != null and _tw.is_running():
		_tw.custom_step(60.0)
	_tw = null

func _pose(id: String) -> Transform3D:
	var s: Dictionary = _cfg["spots"][id]
	var p: Array = s["in" if stands[id] == Stand.TOO_DEAR else "half" if stands[id] == Stand.FOR_SALE else "out"]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(p[2])), Vector3(p[0], 0.0, p[1]))

func _lamp_goal() -> float:
	for id: String in stands:
		if stands[id] == Stand.IN_USE:
			return _pose(id).origin.x
	return 0.0

# What hangs on it, lies on it and stands open.
func _dress(id: String) -> void:
	var b: Dictionary = _set.bits[id]
	b["owned"].visible = stands[id] >= Stand.MINE
	b["current"].visible = stands[id] == Stand.IN_USE
	b["chain"].visible = stands[id] == Stand.TOO_DEAR
	if b["card"] != null:
		b["card"].visible = stands[id] == Stand.FOR_SALE
	(b["leaf"].material_override as StandardMaterial3D).albedo_texture = load(Art.DIR + "door_in.png") if stands[id] >= Stand.MINE else _chalked(id)

func _chalked(id: String) -> Texture2D:
	return ImageTexture.create_from_image(Art.chalk(picture(Art.DIR + "door_in.png"), written[id], absi(id.hash()) % 1000))

func _write(id: String, price: int) -> void:
	written[id] = price
	var card: Node3D = _set.bits[id]["card"]
	if card != null:
		((card.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture = ImageTexture.create_from_image(Art.card(picture(Art.DIR + "card.png"), price, absi(id.hash()) % 1000))

func set_caption(head: String, body: String, foot: String) -> void:
	super.set_caption(head, body, foot)
	if dim:
		for i in 2:
			_labels[i].add_theme_color_override("font_color", Palette.CONCRETE)

# ---- pointing at things ----

func ids() -> Array:
	return _set.rides.keys()

func centre(id: String) -> Vector3:
	var s := YardSet.Rides.Raid.size(_cfg["spots"][id]["model"])
	return _set.rides[id].position + Vector3(0, s.y * 0.5, 0)

# Its outline on the picture: a vehicle is big, you point anywhere at it.
func outline(id: String) -> Rect2:
	var s := YardSet.Rides.Raid.size(_cfg["spots"][id]["model"])
	var r := Rect2()
	for i in 8:
		var p := camera.unproject_position(_set.rides[id].transform * Vector3(s.x * (0.5 if i & 1 else -0.5), s.y if i & 2 else 0.0, s.z * (0.5 if i & 4 else -0.5)))
		r = Rect2(p, Vector2.ZERO) if i == 0 else r.expand(p)
	return r

func pick_at(p: Vector2) -> String:
	var best := ""
	var d := INF
	for id: String in ids():
		var r := outline(id)
		var e := ((p - r.get_center()) / r.size).length()
		if r.has_point(p) and e < d:
			d = e
			best = id
	return best
