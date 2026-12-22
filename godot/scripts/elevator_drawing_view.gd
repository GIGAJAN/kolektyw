# The elevator's build board as a place (#688, #655): the drawing and the bill on planks, your metals on the left, the delivered
# ones on the right. The small picture, the torch and the caption are bench_view.gd. It only shows things and says what was
# picked; the giving itself is elevator_panel.gd. Numbers: data/elevator_drawing.json.
# Things: a heap ("steel") = all that fits, its bucket ("some:steel") = one step, a line of the bill ("row:steel"),
# the delivered pile ("given"), the drawing ("plan").
extends "res://scripts/bench_view.gd"

const DrawingSet := preload("res://scripts/elevator_drawing_set.gd")
const Art := preload("res://scripts/elevator_drawing_art.gd")
const Market := preload("res://scripts/market_logic.gd")

var heaps := {}      # id -> Node3D on the tarpaulin
var portions := {}   # id -> Node3D beside it
var stacks := {}     # id -> Array of Node3D on the pallet
var ringed := -1     # the stage with the red ring (0 = first), -1 = none
var stamped := false

var _needs: Array = []  # ids of the stage, in the order of the bill
var _given_now := ""    # the need the last gift was for
var _tween: Tween

func _ready() -> void:
	start(DrawingSet.new(), GameData.load_data("elevator_drawing")["ELEVATOR_DRAWING"])

# ---- what the panel tells it ----

# `stage` = the one being built (6 = all done). `entries`: see elevator_panel.gd bill_entries().
func show_state(stage: int, head: Array, entries: Array) -> void:
	ringed = stage if stage < 6 else -1
	_set.set_plan(Art.plan(picture(Art.DIR + "blueprint.png"), stage, ringed))
	_write_bill(head, entries, stage >= 6)
	_lay(entries)

# The last delivery of a stage: the bill is struck through and stamped, then the ring goes to the next stage.
func finish(done_stage: int, head: Array, entries: Array) -> void:
	active = false
	focus("")
	_write_bill(head, entries, true)
	_lay(entries)
	_goal = _set.on_paper(_set.bill_node, DrawingSet.BILL, Vector2(80, 130))
	ringed = -1
	_set.set_plan(Art.plan(picture(Art.DIR + "blueprint.png"), done_stage + 1, -1))
	var t := create_tween()
	t.tween_interval(float(_cfg["done"]["ringAfter"]))
	t.tween_callback(func() -> void:
		ringed = done_stage + 1 if done_stage < 5 else -1
		_set.set_plan(Art.plan(picture(Art.DIR + "blueprint.png"), done_stage + 1, ringed))
		_goal = centre("plan"))

func _write_bill(head: Array, entries: Array, stamp: bool) -> void:
	stamped = stamp
	_needs = entries.map(func(e: Dictionary) -> String: return e["id"])
	_set.set_bill(Art.bill(picture(Art.DIR + "bill.png"), head, entries, stamp))

# Heaps, buckets and the delivered pile; what is new on the pallet flies there from where the metal lay.
func _lay(entries: Array) -> void:
	var from := {}
	for d: Dictionary in [heaps, portions]:
		for id: String in d.keys():
			if d == heaps:
				from[id] = d[id].position
			d[id].queue_free()
		d.clear()
	for id: String in stacks.keys():
		if not _needs.has(id):
			for n: Node3D in stacks[id]:
				n.queue_free()
			stacks.erase(id)
	var n := entries.size()
	var wide := 0.7 / maxf(n, 1.0)
	for i in n:
		var e: Dictionary = entries[i]
		var id: String = e["id"]
		var x := DrawingSet.SACK_AT.x - 0.35 + wide * (i + 0.5)
		if float(e["can"]) > 0.0:
			var h: Node3D = _set.heap(id)
			_set.add_child(h)
			h.scale = Vector3.ONE * _heap_scale(id, float(e["have"])) * (1.0 if n < 3 else 0.9)
			h.position = Vector3(x - (0.05 if float(e["step"]) > 0.0 else 0.0), 0.008, DrawingSet.SACK_AT.z - 0.05)
			h.rotation.y = 0.3 * (i - 1)
			heaps[id] = h
		if float(e["step"]) > 0.0:
			var p: Node3D = _set.portion(id)
			_set.add_child(p)
			p.scale = Vector3.ONE * 1.15
			p.position = Vector3(x + minf(0.12, wide * 0.32), 0.008, DrawingSet.SACK_AT.z + 0.075)
			portions[id] = p
		_stack(id, i, n, float(e["ratio"]), from.get(id, Vector3(x, 0.05, DrawingSet.SACK_AT.z)))

func _heap_scale(id: String, have: float) -> float:
	var h: Dictionary = _cfg["heap"]
	var kg := have / 400.0 if id == "money" else have
	var precious := float(h["precious"]) if Market.is_precious(id) else 1.0  # a few grams must still be seen
	return precious * lerpf(float(h["min"]), float(h["max"]), clampf(log(1.0 + kg) / log(1.0 + float(h["fullKg"])), 0.0, 1.0))

# How many pieces of the delivered pile lie there: none for nothing, all of them only when the need is full.
func pieces_for(ratio: float) -> int:
	var all := int(_cfg["stack"]["pieces"])
	return 0 if ratio <= 0.0 else (all if ratio >= 1.0 else clampi(ceili(ratio * (all - 1)), 1, all - 1))

func _stack(id: String, i: int, n: int, ratio: float, from: Vector3) -> void:
	var c: Dictionary = _cfg["stack"]
	var first := not stacks.has(id)
	var lying: Array = stacks.get(id, [])
	var want := pieces_for(ratio)
	var k: float = float(c["scale"][clampi(n - 1, 0, 2)]) * (float(_cfg["heap"]["precious"]) if Market.is_precious(id) else 1.0)
	var mid := DrawingSet.PALLET_AT + Vector3((i - (n - 1) * 0.5) * (0.66 / maxf(n, 1.0)), DrawingSet.PALLET.y, 0.0)
	var spread := 0.075 * k * (1.45 if n == 1 else 1.0)
	var places := [Vector3(-1, 0, -0.65), Vector3(1, 0, -0.7), Vector3(0.05, 0, 0.75), Vector3(-0.5, 0.055 * k / spread, 0.05), Vector3(0.55, 0.055 * k / spread, 0.0), Vector3(0.0, 0.11 * k / spread, -0.05)]
	var fresh := lying.size()
	while lying.size() < want:
		var q := lying.size()
		var piece: Node3D = _set.heap(id)
		_set.add_child(piece)
		piece.scale = Vector3.ONE * k
		piece.rotation.y = q * 2.2 + i
		piece.position = mid + (places[q] as Vector3) * spread
		lying.append(piece)
	stacks[id] = lying
	if first:
		return  # it lay there when you came
	var flying: Array = lying.slice(fresh)
	if flying.is_empty() and want > 0 and _given_now == id:
		flying = [lying[-1]]  # a small gift still goes over: the top piece is laid again
	if flying.is_empty():
		return
	if _tween != null:
		_tween.custom_step(9.0)
	_tween = create_tween().set_parallel()
	for q in flying.size():
		var piece: Node3D = flying[q]
		var to := piece.position
		piece.position = from
		_tween.tween_method(func(t: float) -> void: piece.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * float(c["arc"]), 0.0, 1.0, float(c["travel"])).set_delay(q * float(c["every"]))

# Says which need the next show_state() / finish() is about.
func giving(id: String) -> void:
	_given_now = id

# ---- pointing at things ----

static func need_of(id: String) -> String:
	return "" if id in ["", "plan", "given"] else id.get_slice(":", 1) if ":" in id else id

func ids() -> Array:
	var out: Array = []
	for id: String in _needs:
		if heaps.has(id):
			out.append(id)
		if portions.has(id):
			out.append("some:" + id)
	if stacks.values().any(func(a: Array) -> bool: return not a.is_empty()):
		out.append("given")
	for id: String in _needs:
		out.append("row:" + id)
	out.append("plan")
	return out

func centre(id: String) -> Vector3:
	if id == "plan":
		if ringed < 0:
			return _set.on_paper(_set.plan_node, DrawingSet.PLAN, Vector2(172, 128))
		var r: Array = Art.RINGS[ringed]
		return _set.on_paper(_set.plan_node, DrawingSet.PLAN, Vector2(r[0], r[1]))
	if id == "given":
		return DrawingSet.PALLET_AT + Vector3.UP * (DrawingSet.PALLET.y + 0.05)
	if id.begins_with("row:"):
		return _set.on_paper(_set.bill_node, DrawingSet.BILL, Vector2(72, Art.LINE_TOP + _needs.find(need_of(id)) * Art.LINE_STEP + 15))
	if id.begins_with("some:"):
		return portions[need_of(id)].global_position + Vector3.UP * 0.05
	return heaps[id].global_position + Vector3.UP * 0.035 * heaps[id].scale.y

# The papers are found exactly, the rest by being near.
func _spots() -> Array:
	return ids().filter(func(id: String) -> bool: return id != "plan" and not id.begins_with("row:"))

func _first() -> String:
	return heaps.keys()[0] if not heaps.is_empty() else "plan"

func pick_at(p: Vector2) -> String:
	var hit := super.pick_at(p)
	if hit != "" and on_picture(hit).distance_to(p) < float(_cfg["pickRadius"]) * vp.size.y * 0.5:
		return hit  # a heap stands in front of the paper
	var o := camera.project_ray_origin(p)
	var d := camera.project_ray_normal(p)
	var at: Vector2 = _set.paper_under(_set.bill_node, DrawingSet.BILL, o, d)
	if at.x >= 0.0:
		var line := int(floorf((at.y - Art.LINE_TOP + 5.0) / Art.LINE_STEP))
		return "row:" + _needs[line] if line >= 0 and line < _needs.size() else ""
	if _set.paper_under(_set.plan_node, DrawingSet.PLAN, o, d).x >= 0.0:
		return "plan"
	return hit
