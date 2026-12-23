# Electronics dismantling (rules ported 1:1 from src/minigames/dismantling.js; numbers: minigames.json DISMANTLING and the bench level
# in upgrades.json), over the paused game. The picture is the bench top seen from your eyes (dismantle_view.gd), no panel.
#   0. PICK     click the thing on the bench you want to open up
#   1. SCREWS   click the screws in the chalked order. A wrong one is stripped (small loss).
#   2. DESOLDER hold on a chip; the dial's needle climbs. Let go in the green: it comes off. Early: stuck. Late: burnt, parts lost.
#   3. SORT     drag the loose parts into the five tins. A part in the wrong tin is mixed scrap.
# Speed matters a little (`par`). Esc: finished is emitted empty, nothing used up.
# All rules work in board coordinates (the old 640x380 canvas; the view lays them on the bench, 1 unit = 1 mm), so tests drive
# offer() / setup() / press() / release() / step() without a scene.
extends CanvasLayer

signal finished(result: Dictionary)  # {item, quality, yields, seconds}, or {} = cancelled

const Proc := preload("res://scripts/cellar_processing.gd")
const GameData := preload("res://scripts/game_data.gd")
const View := preload("res://scripts/dismantle_view.gd")
const Sounds := preload("res://scripts/electronics_sounds.gd")

const SIZE := Vector2(640, 380)
const BOARD := Rect2(20, 44, 440, 290)
const SCREW_SLOTS := [Vector2(20, 20), Vector2(220, 16), Vector2(420, 20), Vector2(20, 270), Vector2(220, 274), Vector2(420, 270), Vector2(20, 145), Vector2(420, 145)]
const CHIP_SLOTS := [Rect2(60, 50, 90, 56), Rect2(190, 46, 70, 70), Rect2(300, 60, 100, 50), Rect2(70, 170, 100, 60), Rect2(200, 175, 60, 60), Rect2(290, 170, 110, 70)]
const BINS := ["gold", "palladium", "silver", "aluminium", "trash"]
const BIN_Y := 268.0
const BIN_SIZE := Vector2(108, 90)
const RESULT_SECONDS := 2.6  # a moment to read the result
const MSG_SECONDS := 1.6

var phase := "pick"
var options: Array = []  # [{item, count}] offered in "pick"
var item := ""
var cfg: Dictionary
var tool_fx: Dictionary
var zone := [0.58, 0.8]
var screws: Array = []  # {pos, order, state: "in"|"out"|"stripped"}
var chips: Array = []   # {rect, state: "on"|"off"|"burnt", heat_seconds, parts}
var parts: Array = []   # {type, kg, pos, state: "hidden"|"tray"|"sorted"|"burnt", ok, bin}
var strips := 0
var heating := -1
var heat := 0.0
var drag := -1
var pointer := SIZE * 0.5
var elapsed := 0.0
var message := ""
var verdict: Dictionary = {}
var is_open := false
var _msg_left := 0.0
var _hiss_left := 0.0
var _result_left := 0.0
var _closed := false
var _was_hud_visible := true
var _gs: Node
var _view: Control
var _rng := RandomNumberGenerator.new()

# ---- the rules ----

func offer(gs: Node, list: Array) -> void:
	_gs = gs
	options = list
	phase = "pick"

# Where the offered things lie on the bench: up to three in a row.
func option_pos(i: int) -> Vector2:
	var per_row := 3
	var rows := int(ceil(options.size() / float(per_row)))
	var in_row := mini(per_row, options.size() - (i / per_row) * per_row)
	return Vector2(SIZE.x * 0.5 + (i % per_row - (in_row - 1) * 0.5) * 190.0, SIZE.y * 0.5 + (i / per_row - (rows - 1) * 0.5) * 110.0)

func option_at(at: Vector2) -> int:
	for i in options.size():
		var d := at - option_pos(i)
		if absf(d.x) < 75.0 and absf(d.y) < 50.0:
			return i
	return -1

func setup(gs: Node, item_id: String, seed_value := -1) -> void:
	_gs = gs
	item = item_id
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	var all: Dictionary = GameData.load_data("minigames")["DISMANTLING"]
	cfg = (all["default"] as Dictionary).duplicate()
	cfg.merge((all["byItem"] as Dictionary).get(item_id, {}), true)
	tool_fx = Proc.electronics_tool(gs)
	var fx: Dictionary = tool_fx.get("minigame", {})
	var mid: float = (float(all["heatZone"][0]) + float(all["heatZone"][1])) / 2.0
	var half: float = (float(all["heatZone"][1]) - float(all["heatZone"][0])) / 2.0 * float(fx.get("zoneMult", 1.0))
	zone = [maxf(0.05, mid - half), minf(0.95, mid + half)]
	var n_screws := int(cfg["screws"])
	var orders := _shuffled(range(n_screws))
	var slots := _shuffled(SCREW_SLOTS)
	screws = []
	for i in n_screws:
		screws.append({"pos": BOARD.position + slots[i], "order": orders[i], "state": "in"})
	var chip_slots := _shuffled(CHIP_SLOTS)
	chips = []
	for i in int(cfg["chips"]):
		var r: Rect2 = chip_slots[i]
		chips.append({"rect": Rect2(BOARD.position + r.position, r.size), "state": "on", "parts": [],
			"heat_seconds": float(cfg["heatSeconds"]) * (0.85 + r.size.x * r.size.y / 9000.0)})
	# Every precious / aluminium metal split into pieces, plus plastic trash; the chips hide them.
	var perfect := Proc.perfect_yields(item_id)
	parts = []
	for bin: String in BINS:
		var total := float(perfect.get(bin, 0.0))
		if bin != "trash" and total <= 0.0:
			continue
		var n := maxi(0 if bin == "trash" else 1, int((cfg["parts"] as Dictionary).get(bin, 1)))
		for i in n:
			parts.append({"type": bin, "kg": total / n, "pos": Vector2.ZERO, "state": "hidden", "ok": false, "bin": -1})
	parts = _shuffled(parts)
	for i in parts.size():
		chips[i % chips.size()]["parts"].append(i)
	strips = 0
	elapsed = 0.0
	heating = -1
	heat = 0.0
	drag = -1
	verdict = {}
	phase = "screws"

func _shuffled(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out

func set_pointer(at: Vector2) -> void:
	pointer = at

func bin_rect(i: int) -> Rect2:
	return Rect2(Vector2(20 + i * 118, BIN_Y), BIN_SIZE)

func press(at: Vector2) -> void:
	pointer = at
	match phase:
		"pick":
			var i := option_at(at)
			if i >= 0:
				setup(_gs, String(options[i]["item"]))
				_sound("clink", 0.4, 0.6)
		"screws":
			for s: Dictionary in screws:
				if s["state"] != "in" or at.distance_to(s["pos"]) >= 14.0:
					continue
				var next := 999
				for q: Dictionary in screws:
					if q["state"] == "in":
						next = mini(next, int(q["order"]))
				if int(s["order"]) == next:
					s["state"] = "out"
					_sound("squeak")
				else:
					s["state"] = "stripped"
					strips += 1
					_sound("squeak", 0.8, 0.6)
					_say("Śruba zerwana! Zła kolejność.")
				break
			if screws.all(func(q): return q["state"] != "in"):
				phase = "chips"
		"chips":
			for i in chips.size():
				if chips[i]["state"] == "on" and (chips[i]["rect"] as Rect2).has_point(at):
					heating = i
					heat = 0.0
					_hiss_left = 0.0
					break
		"sort":
			for i in range(parts.size() - 1, -1, -1):
				if parts[i]["state"] == "tray" and at.distance_to(parts[i]["pos"]) < 18.0:
					drag = i
					break

func release(at: Vector2) -> void:
	pointer = at
	if phase == "chips" and heating >= 0:
		var c: Dictionary = chips[heating]
		heating = -1
		if heat >= zone[0] and heat <= zone[1]:
			c["state"] = "off"
			for i: int in c["parts"]:
				_drop_to_tray(i)
			_sound("clink", 0.5, 0.8)
			_say("Układ zdjęty!")
		else:
			_say("Za zimno: lut jeszcze trzyma. Spróbuj dłużej.")
		heat = 0.0
		_check_chips()
	elif phase == "sort" and drag >= 0:
		var p: Dictionary = parts[drag]
		drag = -1
		for b in BINS.size():
			if not bin_rect(b).has_point(at):
				continue
			p["ok"] = BINS[b] == p["type"]
			p["state"] = "sorted"
			p["bin"] = b
			_sound("clink", 0.6 if p["ok"] else 0.35, 1.0 if p["ok"] else 0.6)
			if not p["ok"]:
				_say("Wymieszane! To tylko mieszany złom.")
			if parts.all(func(q): return q["state"] != "tray" and q["state"] != "hidden"):
				_complete()
			break  # dropped on the bare bench: it stays there

# Loose parts land on the bench at random free-ish spots.
func _drop_to_tray(i: int) -> void:
	var p: Dictionary = parts[i]
	for tries in 30:
		p["pos"] = Vector2(_rng.randf_range(50.0, SIZE.x - 50.0), _rng.randf_range(78.0, 228.0))
		if not parts.any(func(q): return q != p and q["state"] == "tray" and (q["pos"] as Vector2).distance_to(p["pos"]) < 40.0):
			break
	p["state"] = "tray"

func _check_chips() -> void:
	if chips.any(func(c): return c["state"] == "on"):
		return
	if parts.any(func(p): return p["state"] == "tray"):
		phase = "sort"
	else:
		_complete()  # everything burnt

func step(delta: float) -> void:
	_msg_left -= delta
	if _msg_left <= 0.0:
		message = ""
	if phase == "done":
		_result_left -= delta
		if _result_left <= 0.0:
			_finish(verdict)
		return
	if phase == "pick":
		return
	elapsed += delta
	if phase == "chips" and heating >= 0:
		var c: Dictionary = chips[heating]
		heat += delta / (float(c["heat_seconds"]) / float((tool_fx.get("minigame", {}) as Dictionary).get("heatMult", 1.0)))
		_hiss_left -= delta
		if _hiss_left <= 0.0:
			_sound("hiss", 0.3 + heat * 0.4)
			_hiss_left = 0.45
		if heat >= 1.0:
			c["state"] = "burnt"
			for i: int in c["parts"]:
				parts[i]["state"] = "burnt"
			heating = -1
			heat = 0.0
			_sound("crackle", 0.7)
			_say("Spalone! Część płyty przepadła.")
			_check_chips()

func _complete() -> void:
	phase = "done"
	message = ""
	var all: Dictionary = GameData.load_data("minigames")["DISMANTLING"]
	# Raw: what the board gave, counting wrong tins, burnt chips and stripped screws.
	var perfect := Proc.perfect_yields(item)
	var raw := {}
	var frame := maxf(float(all["minScrewMult"]), 1.0 - strips * float(all["screwLoss"]))
	for m: String in ["copper_burnt", "steel"]:
		if perfect.has(m):
			raw[m] = float(perfect[m])
	for p: Dictionary in parts:
		if p["state"] != "sorted" or p["type"] == "trash":
			continue
		var m: String = p["type"] if p["ok"] else "steel"
		var kg: float = p["kg"] if p["ok"] else maxf(float(all["mixedKgPerPart"]), float(p["kg"]) * float(all["mixedShare"]))
		raw[m] = float(raw.get(m, 0.0)) + kg
	for m: String in raw.keys():
		raw[m] = float(raw[m]) * frame
	var quality := clampf(Proc.metals_value(raw) / Proc.metals_value(perfect), 0.0, 1.0)
	# Speed: at par neutral; faster up to +speedBonus, slower down to -speedBonus.
	var par := float(cfg["par"])
	var speed := 1.0 + float(all["speedBonus"]) * clampf((par - elapsed) / par, -1.0, 1.0)
	var yield_mult := float(tool_fx.get("yieldMult", all["baseYieldMult"]))
	var yields := {}
	for m: String in raw.keys():
		yields[m] = snappedf(float(raw[m]) * speed * yield_mult, 1e-6)
	verdict = {"item": item, "quality": quality, "yields": yields, "seconds": elapsed}
	_result_left = RESULT_SECONDS

func cancel() -> void:
	_finish({})

func _say(text: String) -> void:
	message = text
	_msg_left = MSG_SECONDS

func _sound(sound: String, volume := 0.6, rate := 1.0) -> void:
	if is_inside_tree():
		Sounds.play(self, sound, volume, rate)

# ---- screen ----

# `intro`: the view comes down to the bench top (the first piece of a job).
func open(intro := true) -> void:
	if is_open:
		return
	is_open = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # runs while the game is paused
	layer = 41  # over the stash sheet (40), under the menu (50)
	get_tree().paused = true
	var hud := _game_hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	_view = View.new()
	_view.setup(self, intro)
	add_child(_view)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN  # your hand is the pointer

func _game_hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
	elif event is InputEventMouse:
		var at: Vector2 = _view.to_board((_view.make_input_local(event) as InputEventMouse).position / _view.size)
		set_pointer(at)
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (event as InputEventMouseButton).pressed:
				press(at)
			else:
				release(at)

func _process(delta: float) -> void:
	if not is_open:
		return
	step(minf(delta, 0.05))
	if _view != null:
		_view.sync(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:  # a held button never comes back up: drop the iron
		heating = -1
		heat = 0.0
		drag = -1

func _finish(result: Dictionary) -> void:
	if _closed:
		return
	_closed = true
	if is_open:
		is_open = false
		if _view != null:
			_view.queue_free()
			_view = null
		var hud := _game_hud()
		if hud != null:
			hud.visible = _was_hud_visible
		get_tree().paused = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit(result)

func _exit_tree() -> void:
	if is_open:  # closed quietly, nothing consumed
		is_open = false
		get_tree().paused = false
