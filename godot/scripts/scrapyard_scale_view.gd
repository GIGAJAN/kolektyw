# The scrapyard screen as a place (#685, #655): the buyer's weighing spot seen over his counter. The small picture, the torch and
# the caption are bench_view.gd.
# It only shows things and says what was picked; the selling itself is scrapyard_panel.gd. Numbers: data/scrapyard_scale.json.
# Things: a metal ("steel"), a line of the notebook ("row:steel"), the cart's bar ("all") and the slip on the wall ("elevator").
extends "res://scripts/bench_view.gd"

const ScaleSet := preload("res://scripts/scrapyard_scale_set.gd")
const Art := preload("res://scripts/scrapyard_scale_art.gd")

var heaps := {}                 # metal id -> Node3D on the cart
var on_plate: Array[Node3D] = []
var needle_target := 0.0        # radians, clockwise from the top
var needle_angle := 0.0

var _needle_speed := 0.0
var _needle_wait := 0.0
var _lines: Array = []          # line of the page -> metal id, "" for a heading
var _row_light: SpotLight3D
var _tweens := {}  # name -> Tween, so a quick second sale stops the first one's movement
var _crowd := 1.0  # heaps are smaller on a full cart
var _money: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 685
	start(ScaleSet.new(), GameData.load_data("scrapyard_scale")["SCRAPYARD_SCALE"])
	# The edge of the beam that catches one line of the page
	_row_light = _beam(load(Art.DIR + "beam_row.png"), float(_cfg["rowLight"]["angle"]), 2.0, 0.2)
	_row_light.shadow_enabled = true  # Godot only projects a picture through a light with shadows
	_row_light.shadow_bias = 0.01
	_row_light.light_energy = 0.0

# ---- what the panel tells it ----

# `lines`: see scrapyard_scale_art.gd page(), each with its metal "id" ("" for a heading). `slip`: the lines on the wall slip.
func show_state(owned: Dictionary, lines: Array, day: int, slip: Array) -> void:
	_lines = lines.map(func(l: Dictionary) -> String: return l.get("id", ""))
	_set.set_page(Art.page(picture(Art.DIR + "paper.png"), lines, day))
	_set.set_slip(Art.slip(picture(Art.DIR + "slip.png"), slip))
	for id: String in heaps.keys():
		if not owned.has(id):
			heaps[id].queue_free()
			heaps.erase(id)
	var fresh := false
	for id: String in owned:
		if not heaps.has(id):
			heaps[id] = _set.heap(id)
			_set.cart.add_child(heaps[id])
			fresh = true
	if fresh:  # what is left after a sale stays where it lay
		_crowd = 1.0 if heaps.size() <= 4 else 0.82
		var order := Art.METALS.filter(func(id: String) -> bool: return heaps.has(id))
		for i in order.size():
			heaps[order[i]].position = ScaleSet.slot(i, order.size())
	for id: String in heaps:
		heaps[id].scale = Vector3.ONE * _heap_scale(float(owned[id])) * _crowd

func _heap_scale(kg: float) -> float:
	var h: Dictionary = _cfg["heap"]
	return lerpf(float(h["min"]), float(h["max"]), clampf(log(1.0 + kg) / log(1.0 + float(h["fullKg"])), 0.0, 1.0))

# How far the long hand turns for a weight: straight in proportion, one turn = turnKg.
func angle_for(kg: float) -> float:
	return kg / float(_cfg["needle"]["turnKg"]) * TAU

# The metals of a sale go from the cart onto the plate, the needle follows, the money lands on the counter.
func weigh(sold: Dictionary, pay: int) -> void:
	for t: Tween in _tweens.values():
		t.kill()
	for old in on_plate:
		old.queue_free()
	on_plate.clear()
	var kg := 0.0
	var i := 0
	var moving := sold.keys().filter(func(id: String) -> bool: return heaps.has(id))
	var tw := _move("heaps") if not moving.is_empty() else null
	var travel := float(_cfg["heap"]["travel"])
	for id: String in sold:
		kg += float(sold[id])
		if not moving.has(id):
			continue
		var h: Node3D = heaps[id]
		heaps.erase(id)
		var from := h.position  # on the cart, so a heap rises with the bed when it is tipped
		h.reparent(_set)
		var turn := i * 2.4
		var to := ScaleSet.PLATFORM + Vector3(0, 0, 0.03) + Vector3(cos(turn), 0, sin(turn) * 0.6) * (0.0 if sold.size() == 1 else 0.031 * sqrt(i + 0.6)) + Vector3.UP * 0.003 * i
		var arc := float(_cfg["heap"]["arc"])
		var wait := i * 0.03
		tw.tween_method(func(t: float) -> void:
			var k := pow(clampf((t - wait) / travel, 0.0, 1.0), 1.6)
			h.position = (_set.cart.transform * from).lerp(to, k) + Vector3.UP * sin(k * PI) * arc, 0.0, travel + wait, travel + wait)
		if sold.size() > 3:
			tw.tween_property(h, "scale", h.scale * 0.8, travel)
		on_plate.append(h)
		i += 1
	if sold.size() > 1:  # the whole cart is tipped
		var c := _move("cart").set_parallel(false)
		c.tween_property(_set.cart, "rotation:x", -deg_to_rad(float(_cfg["cart"]["tilt"])), float(_cfg["cart"]["tiltTime"]))
		c.tween_interval(0.25)
		c.tween_property(_set.cart, "rotation:x", 0.0, float(_cfg["cart"]["tiltTime"]) * 1.5)
	needle_target = angle_for(kg)
	_needle_wait = float(_cfg["needle"]["landAfter"])
	_drop_money(pay)
	focus("")
	_goal = ScaleSet.PLATFORM.lerp(ScaleSet.DIAL, 0.55)

func _move(what: String) -> Tween:
	_tweens[what] = create_tween().set_parallel()
	return _tweens[what]

func _drop_money(pay: int) -> void:
	for m in _money:
		m.queue_free()
	_money.clear()
	if pay <= 0:
		return
	var c: Dictionary = _cfg["money"]
	var notes := 0 if pay < int(c["noteFrom"]) else clampi(ceili(log(float(pay)) / log(10.0) * float(c["notesPerTenfold"])) - 2, 1, int(c["maxNotes"]))
	var tw := _move("money")
	for i in notes + clampi(pay % 50 / 8 + 1, 1, int(c["maxCoins"])):
		var note := i < notes
		var n: Node3D = _set.banknote() if note else _set.coin()
		var to := ScaleSet.MONEY_AT + (Vector3(_rng.randfn(0.0, 0.016), i * 0.0022, _rng.randfn(0.0, 0.01)) if note else Vector3(_rng.randf_range(-0.07, 0.07), 0.0, 0.05 + _rng.randf_range(-0.012, 0.012)))
		n.rotation.y = _rng.randf_range(-0.5, 0.5)
		n.position = to + Vector3(0.05, 0.25, 0.0)
		n.visible = false
		var at := 0.5 + i * 0.07
		tw.tween_callback(n.show).set_delay(at)
		tw.tween_property(n, "position", to, 0.22).set_delay(at).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_money.append(n)

# ---- pointing at things ----

static func metal_of(id: String) -> String:
	return id.trim_prefix("row:") if id.begins_with("row:") else ("" if id in ["all", "elevator"] else id)

func ids() -> Array:
	var out: Array = heaps.keys()
	if not heaps.is_empty():
		out.append("all")
	out.append("elevator")
	for id: String in _lines:
		if id != "":
			out.append("row:" + id)
	return out

func centre(id: String) -> Vector3:
	if id.begins_with("row:"):
		return _set.row_centre(_lines.find(metal_of(id)))
	if heaps.has(id):
		return heaps[id].global_position + Vector3.UP * 0.032 * heaps[id].scale.y
	return _v(_cfg["spots"][id])

# The lines of the page are found exactly, the rest by being near.
func _spots() -> Array:
	return ids().filter(func(id: String) -> bool: return not id.begins_with("row:"))

func _first() -> String:
	return heaps.keys()[0] if not heaps.is_empty() else "elevator"

func pick_at(p: Vector2) -> String:
	var line: int = _set.row_under(camera.project_ray_origin(p), camera.project_ray_normal(p))
	if line >= 0:
		return "row:" + _lines[line] if line < _lines.size() and _lines[line] != "" else ""
	return super.pick_at(p)

# ---- movement ----

func step_needle(delta: float) -> void:
	# Between two sales the plate is empty for a moment: the hand starts to fall back before the new heap lands
	var target := needle_target if _needle_wait <= 0.0 else 0.0
	_needle_wait = maxf(0.0, _needle_wait - delta)
	var n: Dictionary = _cfg["needle"]
	var left := minf(delta, 0.25)
	while left > 0.0:  # small steps, or a slow frame would throw the hand off
		var dt := minf(left, 1.0 / 120.0)
		_needle_speed += ((target - needle_angle) * float(n["stiffness"]) - _needle_speed * float(n["damping"])) * dt
		needle_angle += _needle_speed * dt
		left -= dt

func _process(delta: float) -> void:
	step_needle(delta)
	var n: Dictionary = _cfg["needle"]
	var shiver := sin((_t + delta) * 23.0) * 0.004
	_set.needle.rotation.z = -(needle_angle + shiver)
	_set.small_needle.rotation.z = -needle_angle * float(n["turnKg"]) / float(n["smallTurnKg"])
	super._process(delta)
	var line := _lines.find(metal_of(focused)) if metal_of(focused) != "" else -1
	if line >= 0:
		var c: Vector3 = _set.row_centre(line)
		var b: Basis = _set.page_node.basis
		_row_light.look_at_from_position(c + b.z * float(_cfg["rowLight"]["height"]), c, b.y)
	_row_light.light_energy = lerpf(_row_light.light_energy, float(_cfg["rowLight"]["energy"]) if line >= 0 else 0.0, 1.0 - exp(-8.0 * delta))
