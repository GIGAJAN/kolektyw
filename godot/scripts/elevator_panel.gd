# The build site panel (port of src/cellar/elevatorPanel.js): the current stage with its blurb, each need as
# "put in / needed" with a progress bar, what is still missing, what you have, and "Dołóż" buttons.
# Put-in metal stays in the elevator and cannot be sold again, and the panel says so. When a stage is full the panel
# closes (so you can watch the site grow) and `stage_completed` fires; elevator_site.gd listens and shows the new look.
extends "res://scripts/dark_screen.gd"

signal stage_completed(new_stage: int)

const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")

var _gs: Node
var note := ""
var note_good := true

func _ready() -> void:
	super._ready()
	panel_width = 620.0
	sheet_seed = 5
	_gs = get_node("/root/GameState")

func open() -> void:
	note = ""
	super.open()

# Puts `amount` (default: as much as possible) of `id` into the stage. Returns what was used. Saves.
func donate(id: String, amount := INF) -> float:
	var before := Elevator.stage_index(_gs)
	var used := Elevator.donate(_gs, id, amount)
	if used <= 0.0:
		return 0.0
	_gs.save_game()
	Sfx.play("accepted", float(GameData.load_data("orders")["ORDER_SOUNDS"]["accepted"]))  # the rubber stamp
	if Elevator.stage_index(_gs) != before:
		stage_completed.emit(Elevator.stage_index(_gs))
		close()  # a stage finished: go and watch it grow
		return used
	note = "Dołożono: %s." % Market.format_need(id, used)
	note_good = true
	refill()
	return used

func _fill() -> void:
	_content.add_child(_label("WINDA KOSMICZNA", 24, Palette.BRASS))
	var stage := Elevator.current_stage(_gs)
	if stage.is_empty():
		_content.add_child(_label("Wszystkie etapy ukończone", 17, Palette.GOOD_GREEN))
		_content.add_child(_label("Wieża stoi, lina znika we mgle. Kapsuła czeka na podwórku.", 14, Palette.TEXT_PAPER))
	else:
		_content.add_child(_label("Etap %d z %d: %s" % [Elevator.stage_index(_gs) + 1, Elevator.stages().size(), stage["name"]], 17, Palette.BRASS))
		_content.add_child(_label(String(stage["blurb"]), 14, Palette.TEXT_PAPER))
		var step_cfg: Dictionary = GameData.load_data("courtyard")["DONATE_STEP"]
		var missing := Elevator.still_needed(_gs)
		for id in (stage["needs"] as Dictionary).keys():
			_content.add_child(_need_row(String(id), float(stage["needs"][id]), missing, step_cfg))
	var warn := _label("Uwaga: to, co dołożysz do windy, zostaje w windzie. Nie da się tego już sprzedać.", 13, Palette.WARNING_RED)
	_content.add_child(RaggedLedger.dashed_box(warn, 8))
	_content.add_child(_label(note, 15, Palette.GOOD_GREEN if note_good else Palette.WARNING_RED))
	var row := _row_right()
	var close_btn := _button("Wróć na podwórko (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)

func _need_row(id: String, need: float, missing: Dictionary, step_cfg: Dictionary) -> Control:
	var done := Elevator.donated(_gs, id)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var head := HBoxContainer.new()
	var nm := _label("Pieniądze" if id == "money" else String(Market.metals()[id]["name"]), 16, Palette.TEXT_PAPER)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	var count := _label("%s / %s" % [Market.format_need(id, done), Market.format_need(id, need)], 15, Palette.TEXT_PAPER)
	count.autowrap_mode = TextServer.AUTOWRAP_OFF  # else it is squeezed into a tall column
	head.add_child(count)
	v.add_child(head)
	v.add_child(_bar(done / need, Palette.COPPER, panel_width))
	var state_text := ("Brakuje: %s · " % Market.format_need(id, float(missing[id]))) if missing.has(id) else "Komplet. · "
	v.add_child(_label(state_text + "Masz: " + Market.format_need(id, Elevator.have(_gs, id)), 13, Palette.CONCRETE))
	var can := Elevator.can_donate(_gs, id)
	var step := float(step_cfg["money"] if id == "money" else step_cfg["metal"])
	var buttons := _row_right()
	if float(missing.get(id, 0.0)) > step:
		var one := _button("Dołóż " + Market.format_need(id, step), Palette.BRASS, can <= 0.0)
		one.pressed.connect(donate.bind(id, step))
		buttons.add_child(one)
	var everything := _button("Dołóż wszystko (%s)" % Market.format_need(id, can), Palette.BRASS, can <= 0.0)
	everything.pressed.connect(donate.bind(id, INF))
	buttons.add_child(everything)
	v.add_child(buttons)
	return v
