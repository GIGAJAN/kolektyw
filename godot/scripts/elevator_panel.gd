# The build site's board (#688): the drawing of the elevator with the stage ringed in red, the bill of what this stage needs,
# your metals on a tarpaulin and the delivered ones on a pallet. What it looks like is elevator_drawing_view.gd; here are
# opening, giving and the words. The rules (elevator_logic.gd) are a port of src/cellar/elevatorPanel.js: put-in metal stays in
# the elevator and cannot be sold again, and the board says so. When a stage is full the bill is stamped, the ring moves on, the
# board closes (so you can watch the site grow) and `stage_completed` fires; elevator_site.gd listens and shows the new look.
extends "res://scripts/bench_panel.gd"

signal stage_completed(new_stage: int)

const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const DrawingView := preload("res://scripts/elevator_drawing_view.gd")

var _finished := -1  # the new stage, while its stamp is still being looked at

func _new_view() -> Control:
	return DrawingView.new()

# ---- giving ----

# A click or Enter: the bucket gives one step, the heap and its line on the bill all that fits.
func _picked(id: String) -> void:
	var need := DrawingView.need_of(id)
	if need == "" or _finished >= 0 or Elevator.can_donate(_gs, need) <= 0.0:
		return
	_give(need, step_of(need) if id.begins_with("some:") else INF, true)

# Puts `amount` (default: as much as possible) of `id` into the stage. Returns what was used. Saves.
func donate(id: String, amount := INF) -> float:
	return _give(id, amount, false)

# `look` = the player stands at the board: a finished stage is shown on it for a moment before it closes.
func _give(id: String, amount: float, look: bool) -> float:
	var before := Elevator.stage_index(_gs)
	var was := bill_entries()
	var used := Elevator.donate(_gs, id, amount)
	if used <= 0.0:
		return 0.0
	_gs.save_game()
	Sfx.play("accepted", float(GameData.load_data("orders")["ORDER_SOUNDS"]["accepted"]))  # the rubber stamp
	note = "Dołożono: %s, %s." % [_name(id), Market.format_need(id, used)]
	if is_open:
		view.giving(id)
	if Elevator.stage_index(_gs) != before:
		_finished = Elevator.stage_index(_gs)
		if look and is_open:
			_show_finished(before, was)
		else:
			close()  # a stage finished: go and watch it grow
		return used
	refill()
	return used

func _show_finished(done_stage: int, was: Array) -> void:
	for e: Dictionary in was:
		e.merge({"amounts": _amounts(e["id"], float(e["need"]), float(e["need"])), "full": true, "ratio": 1.0, "can": 0.0, "step": 0.0}, true)
	view.finish(done_stage, _head(done_stage), was)
	var text := "Następny: %s" % Elevator.stages()[_finished]["name"] if _finished < Elevator.stages().size() else "Wieża stoi. Kapsuła czeka na podwórku."
	view.set_caption("Etap ukończony: %s" % Elevator.stages()[done_stage]["name"], text, "Esc: zobacz, jak rośnie")
	var mine := view
	get_tree().create_timer(float(GameData.load_data("elevator_drawing")["ELEVATOR_DRAWING"]["done"]["closeAfter"])).timeout.connect(func() -> void:
		if is_open and view == mine:
			close())

func close() -> void:
	super.close()
	if _finished >= 0:  # told now, not under the board: the site grows and its message is seen
		var stage := _finished
		_finished = -1
		stage_completed.emit(stage)

# One step of giving ("Dołóż 10 kg"); 0 when it would be the same as giving everything.
func step_of(id: String) -> float:
	var cfg: Dictionary = GameData.load_data("courtyard")["DONATE_STEP"]
	var step := float(cfg["money"] if id == "money" else cfg["metal"])
	return step if Elevator.can_donate(_gs, id) > step + 1e-9 else 0.0

# ---- what is written ----

# Redraws the board from the game's state.
func refill() -> void:
	if not is_open or _finished >= 0:
		return
	view.show_state(Elevator.stage_index(_gs), _head(Elevator.stage_index(_gs)), bill_entries())
	if view.focused != "" and not view.ids().has(view.focused):
		view.focus("")
	_caption()

func _head(stage: int) -> Array:
	var all := Elevator.stages()
	return ["ETAP %d Z %d" % [stage + 1, all.size()], String(all[stage]["name"]).to_upper()] if stage < all.size() else ["WINDA", "GOTOWA"]

# One entry per need of the stage: what it is, "delivered / needed", and what lies on the ground for it.
func bill_entries() -> Array:
	var out: Array = []
	var stage := Elevator.current_stage(_gs)
	var short: Dictionary = GameData.load_data("elevator_drawing")["ELEVATOR_DRAWING"]["shortNames"]
	for id: String in (stage.get("needs", {}) as Dictionary):
		var need := float(stage["needs"][id])
		var done := Elevator.donated(_gs, id)
		out.append({"id": id, "text": String(short.get(id, _name(id).to_upper())), "amounts": _amounts(id, done, need), "need": need,
			"full": not Elevator.still_needed(_gs).has(id), "ratio": done / need, "have": Elevator.have(_gs, id),
			"can": Elevator.can_donate(_gs, id), "step": step_of(id)})
	return out

# "20 / 50 KG": the unit is written once when both have the same.
static func _amounts(id: String, done: float, need: float) -> String:
	var b := Market.format_need(id, need).to_upper()
	if done <= 0.0:
		return "0 / " + b
	var a := Market.format_need(id, done).to_upper()
	var cut := b.rfind(" ")
	return "%s / %s" % [a.trim_suffix(b.substr(cut)), b.trim_suffix(" RUB.") if id == "money" else b]

static func _name(id: String) -> String:
	return "Pieniądze" if id == "money" else String(Market.metals()[id]["name"])

func _caption() -> void:
	if _finished >= 0:
		return
	var id: String = view.focused
	var need: String = DrawingView.need_of(id)
	var leave := "Esc: wróć na podwórko"
	if need != "":
		_need_caption(need, id.begins_with("some:"))
	elif id == "given":
		var parts: Array = []
		for e: Dictionary in bill_entries():
			if float(e["ratio"]) > 0.0:
				parts.append("%s %s" % [_name(e["id"]), Market.format_need(e["id"], Elevator.donated(_gs, e["id"]))])
		view.set_caption("Oddane na budowę", ", ".join(parts), "Co dołożysz, zostaje w windzie. Nie da się tego już sprzedać.")
	elif Elevator.is_finished(_gs):
		view.set_caption("Wszystkie etapy ukończone", "Wieża stoi, lina znika we mgle. Kapsuła czeka na podwórku.", leave)
	else:
		var stage := Elevator.current_stage(_gs)
		var text := String(stage["blurb"])
		if note != "":
			text = note
		elif bill_entries().all(func(e: Dictionary) -> bool: return float(e["can"]) <= 0.0):
			text = "Nie masz nic z tej listy." if id == "" else text
		view.set_caption("Etap %d z %d: %s" % [Elevator.stage_index(_gs) + 1, Elevator.stages().size(), stage["name"]], text, leave)

func _need_caption(need: String, some: bool) -> void:
	var have := Elevator.have(_gs, need)
	var can := Elevator.can_donate(_gs, need)
	var missing := float(Elevator.still_needed(_gs).get(need, 0.0))
	var text := "Brakuje jeszcze: %s." % Market.format_need(need, missing) if missing > 0.0 else "Komplet, więcej nie trzeba."
	var foot := "Co dołożysz, zostaje w windzie: nie da się tego sprzedać."
	if can > 0.0:
		foot = ("Kliknij: dołóż %s" % Market.format_need(need, step_of(need)) if some else "Kliknij: dołóż wszystko (%s)" % Market.format_need(need, can)) + "    Zostaje w windzie na zawsze"
	view.set_caption("%s, masz %s" % [_name(need), Market.format_need(need, have)], text, foot)
