# The pawnshop screen as a place (#686, #655): the counter with the barred window. The small picture, the torch and the caption are
# bench_view.gd, the things in it lombard_counter_set.gd. It only shows and says what was picked; the rules are lombard_panel.gd.
# Things: a valuable ("medal"), the scrap with its price ("tag:medal") and his rules on the wall ("rules").
# Numbers: data/lombard_counter.json.
extends "res://scripts/bench_view.gd"

const CounterSet := preload("res://scripts/lombard_counter_set.gd")
const Art := preload("res://scripts/lombard_counter_art.gd")

signal answered  # the scrap came back from under the glass

enum Mood { NOT_ASKED, GAVE_IN, OFFENDED }

var things := {}            # item id -> Node3D holding one model per piece (up to maxPieces)
var tags := {}              # item id -> the scrap with the price
var rags := {}              # item id -> the handkerchief under it
var written := {}           # item id -> [now, old, mood] as it stands on the scrap
var inside: Node3D          # the last thing sold, on his side of the glass
var money: Array[Node3D] = []
var thinking := false       # he has the scrap
var shut := false           # the hatch is down

var _goods := {}
var _slots := {}
var _tw: Tween
var _jolt := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 686
	start(CounterSet.new(), GameData.load_data("lombard_counter")["LOMBARD_COUNTER"])
	_set.tray.position.z = float(_cfg["tray"]["out"])
	_set.shutter.position.y = float(_cfg["shutter"]["open"])

# ---- what the panel tells it ----

# `goods`: item id -> {count, now, old, mood}.
func show_state(goods: Dictionary) -> void:
	_goods = goods
	for id: String in things.keys():
		if not goods.has(id):
			things[id].queue_free()
			tags[id].queue_free()
			rags[id].queue_free()
			for d: Dictionary in [things, tags, rags, written, _slots]:
				d.erase(id)
	var t: Dictionary = _cfg["things"]
	for id: String in goods:
		if not things.has(id):
			var k := 0
			while _slots.values().has(k):
				k += 1
			_slots[id] = k
			var tilt := float(t["tilt"])
			var turn := float((t["turnOf"] as Dictionary).get(id, t["turn"][k % (t["turn"] as Array).size()]))
			rags[id] = _set.rag(tilt)
			rags[id].position = _slot(id)
			rags[id].rotation_degrees.y = float(t["turn"][k % (t["turn"] as Array).size()]) * 0.5
			things[id] = Node3D.new()
			things[id].transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)) * Basis(Vector3.UP, deg_to_rad(turn)), _slot(id) + Vector3.UP * 0.075 * tan(deg_to_rad(tilt)) + Vector3(0, 0.004, -0.014))
			things[id].scale = Vector3.ONE * float((t["scaleOf"] as Dictionary).get(id, t["scale"]))
			_set.add_child(things[id])
			tags[id] = _set.price_scrap()
			_rest(tags[id], id)
		var n := mini(int(goods[id]["count"]), int(t["maxPieces"]))
		while things[id].get_child_count() < n:
			var i: int = things[id].get_child_count()
			var p: Node3D = _set.piece(id)
			p.position = Vector3(0.022 * i, 0.006 * i, -0.036 * i)
			p.rotation.y = 0.5 * i
			things[id].add_child(p)
		if not (thinking and written.has(id)):  # a scrap he holds gets its new price only under the glass
			_write(id)
	if goods.is_empty() and inside == null:
		_set_shut(true)

func _slot(id: String) -> Vector3:
	var s: Array = _cfg["things"]["slots"]
	var k: int = _slots[id]
	return Vector3(s[k % s.size()][0], 0.0, s[k % s.size()][1])

func _rest(tag: Node3D, id: String) -> void:
	tag.position = _slot(id) + Vector3(0, 0.001, float(_cfg["tag"]["toward"]))
	tag.rotation.y = 0.09 if int(_slots[id]) % 2 else -0.11

func _write(id: String) -> void:
	var g: Dictionary = _goods[id]
	var now := [int(g["now"]), int(g["old"]), int(g["mood"])]
	if written.get(id, []) == now:
		return
	written[id] = now
	var mood: int = {Mood.NOT_ASKED: 0, Mood.GAVE_IN: 1, Mood.OFFENDED: -1}[now[2]]
	(tags[id].material_override as StandardMaterial3D).albedo_texture = ImageTexture.create_from_image(Art.price(picture(Art.DIR + "scrap.png"), now[0], now[1], mood, absi(id.hash()) % 1000))

func _set_shut(yes: bool) -> void:
	shut = yes
	_set.shutter.position.y = 0.0 if yes else float(_cfg["shutter"]["open"])

# Plays whatever is still moving to its end, so a quick second click never leaves a thing in the air.
func finish() -> void:
	if _tw != null and _tw.is_running():
		_tw.custom_step(60.0)
	_tw = null

# The shutter goes up again and the card comes off.
func _open_hatch() -> void:
	shut = false
	_set.card.visible = false
	_tw.tween_property(_set.shutter, "position:y", float(_cfg["shutter"]["open"]), float(_cfg["shutter"]["lift"]))

# One piece goes into the tray and through the hatch, the money comes back the same way. Call it before show_state().
func sale(id: String, pay: int) -> void:
	finish()
	for m in money:
		m.queue_free()
	money.clear()
	if inside != null:
		inside.queue_free()
	var c: Dictionary = _cfg["tray"]
	var holder: Node3D = things[id]
	inside = holder.get_child(holder.get_child_count() - 1)
	inside.reparent(_set)
	var from := inside.position
	var tray: Node3D = _set.tray
	var out := float(c["out"])
	tray.position.z = out
	_tw = create_tween()
	_open_hatch()
	_tw.tween_method(func(k: float) -> void: inside.position = from.lerp(tray.position + Vector3.UP * 0.005, k) + Vector3.UP * sin(k * PI) * float(c["arc"]), 0.0, 1.0, float(c["place"]))
	_tw.tween_callback(func() -> void:
		inside.reparent(tray)
		inside.rotation = Vector3(0.0, inside.rotation.y, 0.0))
	_tw.tween_property(tray, "position:z", float(c["in"]), float(c["slide"])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_callback(func() -> void:
		inside.reparent(_set)
		inside.position = CounterSet.INSIDE
		_lay_money(pay))
	_tw.tween_interval(float(c["wait"]))
	_tw.tween_property(tray, "position:z", out, float(c["slide"])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	focus("")
	_goal = Vector3(0.0, 0.03, out)

func _lay_money(pay: int) -> void:
	var c: Dictionary = _cfg["money"]
	var notes := 0 if pay < int(c["noteFrom"]) else clampi(ceili(log(float(pay)) / log(10.0) * float(c["notesPerTenfold"])) - 2, 1, int(c["maxNotes"]))
	for i in notes + clampi(pay % 50 / 8 + 1, 1, int(c["maxCoins"])):
		var note := i < notes
		var n: Node3D = _set.banknote() if note else _set.coin()
		n.reparent(_set.tray, false)
		n.position = Vector3(_rng.randfn(-0.02, 0.012), 0.005 + i * 0.0022, _rng.randfn(-0.01, 0.01)) if note else Vector3(_rng.randf_range(-0.07, 0.08), 0.005, _rng.randf_range(0.035, 0.062))
		n.rotation.y = _rng.randf_range(-0.45, 0.45)
		money.append(n)

# The scrap is pushed back under the glass and returns with another price. He gives in, or the hatch slams and the card drops.
func haggled(id: String, won: bool) -> void:
	finish()
	thinking = true
	var tag: Node3D = tags[id]
	var c: Dictionary = _cfg["tag"]
	var home := tag.position
	var turn := tag.rotation.y
	var slide := float(c["slide"])
	var sill := Vector3(0.0, 0.024, CounterSet.WIN_Z + 0.09)
	var gone := Vector3(0.0, 0.024, CounterSet.WIN_Z - 0.16)
	_tw = create_tween()
	_open_hatch()
	_tw.tween_property(tag, "position", sill, slide * 0.6)
	_tw.parallel().tween_property(tag, "rotation:y", 0.0, slide * 0.6)
	_tw.tween_property(tag, "position", gone, slide * 0.4)
	_tw.tween_interval(float(c["wait"]))
	_tw.tween_callback(_write.bind(id))
	_tw.tween_property(tag, "position", sill, slide * 0.3)
	_tw.tween_property(tag, "position", home, slide * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(tag, "rotation:y", turn, slide * 0.7)
	if not won:
		_tw.tween_property(_set.shutter, "position:y", 0.0, float(_cfg["shutter"]["slam"])).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tw.tween_callback(func() -> void:
			shut = true
			_jolt = 1.0
			_set.card.visible = true
			_set.card.rotation.z = 0.5)
	_tw.tween_callback(func() -> void:
		thinking = false
		_goal = Vector3(0.0, 0.07, CounterSet.WIN_Z) if shut else centre("tag:" + id)
		answered.emit())
	if not won:  # the card swings until it hangs, a little crooked
		_tw.tween_property(_set.card, "rotation:z", 0.045, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	focus("")
	_goal = sill

# The price was final already: he pushes the scrap back at once.
func refuse_again(id: String) -> void:
	finish()
	var tag: Node3D = tags[id]
	var z := tag.position.z
	_tw = create_tween()
	_tw.tween_property(tag, "position:z", z - 0.02, 0.07)
	_tw.tween_property(tag, "position:z", z, 0.12)

# ---- pointing at things ----

static func item_of(id: String) -> String:
	return "" if id == "rules" else id.trim_prefix("tag:")

func ids() -> Array:
	var out: Array = things.keys()
	for id: String in tags:
		out.append("tag:" + id)
	out.append("rules")
	return out

func centre(id: String) -> Vector3:
	if id == "rules":
		return CounterSet.RULES_AT
	if id.begins_with("tag:"):
		return _slot(item_of(id)) + Vector3(0, 0.025, float(_cfg["tag"]["toward"]))
	return things[id].position + Vector3(0, 0.02, -0.02)

func _process(delta: float) -> void:
	super._process(delta)
	_jolt = maxf(0.0, _jolt - delta * 4.0)  # the slam goes through the counter you lean on
	camera.v_offset = sin(_t * 70.0) * float(_cfg["shutter"]["jolt"]) * _jolt
