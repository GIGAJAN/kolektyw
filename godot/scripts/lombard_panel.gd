# The pawnshop screen "Lombard" (port of src/market/lombard.js), opened from the cellar phone. Buys only valuables
# (medals, watches...); numbers and rules in lombard_logic.gd. Selling saves the game. Esc closes.
extends "res://scripts/dark_screen.gd"

const Lombard := preload("res://scripts/lombard_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Market := preload("res://scripts/market_logic.gd")
const GameData := preload("res://scripts/game_data.gd")

var _gs: Node
var note := ""
var _quote := ""

func _ready() -> void:
	super._ready()
	panel_width = 620.0
	sheet_seed = 5
	_gs = get_node("/root/GameState")

func open() -> void:
	var lines: Array = Lombard.cfg()["lines"]
	_quote = String(lines[randi() % lines.size()])
	note = ""
	super.open()

func sell(id: String) -> int:
	var name := String(Lombard.items()[id]["name"])
	var pay: int = Lombard.sell(_gs, id)
	if pay > 0:
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))
		note = "Sprzedano: %s za %s" % [name, Market.rub_text(pay)]
		_gs.save_game()
	refill()
	return pay

func haggle(id: String) -> void:
	if Lombard.has_haggled(_gs, id):
		return
	var c: Dictionary = Lombard.cfg()
	var won: bool = Lombard.haggle(_gs, id)
	var lines: Array = c["win"] if won else c["offended"]
	note = "%s: \"%s\"" % [c["owner"], lines[randi() % lines.size()]]
	refill()

func _fill() -> void:
	var c: Dictionary = Lombard.cfg()
	_content.add_child(_label("LOMBARD", 24, Palette.BRASS))
	_content.add_child(_label("%s: \"%s\"" % [c["owner"], _quote], 14, Palette.TEXT_PAPER))
	var rows: Array = Lombard.valuables(_gs)
	if rows.is_empty():
		_content.add_child(_label("Nie masz nic wartościowego. Medale, zegarki i srebra szukaj na wyprawach.", 14, Palette.CONCRETE))
	for e in rows:
		var id := String(e["item"])
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var txt := _label("%d× %s  (%s)" % [int(e["count"]), Lombard.items()[id]["name"], Lombard.condition_text(_gs, id)], 15, Palette.TEXT_PAPER)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(txt)
		line.add_child(_label(Market.rub_text(Lombard.offer_for(_gs, id)), 15, Palette.BRASS))
		var hb := _button("Targuj się", Palette.BRASS, Lombard.has_haggled(_gs, id))
		hb.pressed.connect(haggle.bind(id))
		line.add_child(hb)
		var sb := _button("Sprzedaj")
		sb.pressed.connect(sell.bind(id))
		line.add_child(sb)
		_content.add_child(line)
	_content.add_child(_label("Masz: %s" % Market.rub_text(float(_gs.state["money"])), 18, Palette.BRASS))
	_content.add_child(_label(note, 15, Palette.GOOD_GREEN))
	var row := _row_right()
	var close_btn := _button("Wróć do piwnicy (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)
