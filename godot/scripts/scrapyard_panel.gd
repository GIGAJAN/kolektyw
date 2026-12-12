# The scrapyard screen "Skup złomu" (port of src/market/scrapyard.js): today's price board with the change since yesterday,
# the metal you have, "Sprzedaj" per metal, "Sprzedaj wszystko", your money, and what the elevator still needs.
# Opened from the wall map in the cellar (pin "Skup złomu", location_map.gd), as the JS game opens it from the phone.
# Left out vs the JS: orders, the pawnshop and shady garage, the price chart, the "ask before selling elevator metal" question
# (a hint line shows instead). Selling saves the game.
extends "res://scripts/dark_screen.gd"

const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const GameData := preload("res://scripts/game_data.gd")

var _gs: Node
var note := ""  # the green line under the table, e.g. "Sprzedano: Stal za 12 rub."

func _ready() -> void:
	super._ready()
	panel_width = 700.0
	sheet_seed = 3
	_gs = get_node("/root/GameState")

func open() -> void:
	note = ""
	super.open()

func sell(metal_id: String) -> int:
	var metal_name := String(Market.metals()[metal_id]["name"])
	var pay := Market.sell_metal(_gs, metal_id)
	_coins(pay)
	note = "Sprzedano: %s za %s" % [metal_name, Market.rub_text(pay)]
	_gs.save_game()
	refill()
	return pay

# A few coins on the counter (src/market/buyerSounds.js "coins"), only when something was sold.
func _coins(pay: int) -> void:
	if pay > 0:
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))

func sell_everything() -> int:
	var pay := Market.sell_all(_gs)
	_coins(pay)
	note = "Sprzedano wszystko za %s" % Market.rub_text(pay)
	_gs.save_game()
	refill()
	return pay

func _fill() -> void:
	var all := Market.metals()
	Market.ensure_prices(_gs)
	_content.add_child(_label("SKUP ZŁOMU    dzień %d" % int(_gs.state["day"]), 24, Palette.BRASS))
	_content.add_child(_label("Płacimy gotówką. Ceny zmieniają się codziennie.", 14, Palette.TEXT_PAPER))
	_content.add_child(_elevator_box())
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	_content.add_child(grid)
	for h in ["metal", "cena", "od wczoraj", "masz", "wartość", ""]:
		grid.add_child(_cell(h, 12, Palette.CONCRETE, h in ["cena", "od wczoraj", "masz", "wartość"]))
	var needed := Elevator.still_needed(_gs)
	var owned := 0
	for id in all.keys():
		var kg := float(_gs.state["metals"].get(id, 0.0))
		var precious := Market.is_precious(id)
		var unit := 1000.0 if precious else 1.0  # precious metals are shown per gram
		var change := Market.change_percent(_gs, id)
		var flat := absf(change) < 0.5
		var arrow_ink := Palette.CONCRETE if flat else (Palette.GOOD_GREEN if change > 0.0 else Palette.WARNING_RED)
		var name_ink := Palette.BRASS if kg > 0.0 else Palette.TEXT_PAPER
		var price_unit := "rub./g" if precious else "rub./kg"
		grid.add_child(_cell(String(all[id]["name"]) + ("  (winda)" if needed.has(id) else ""), 15, name_ink))
		var price_txt := "%s %s" % [Market.price_text(Market.price_of(_gs, id) / unit), price_unit]
		if absf(change) >= 5.0:  # a big move: yesterday's price crossed out by pen, today's written next to it
			var old_txt := Market.price_text(Market.price_of(_gs, id) / unit / (1.0 + change / 100.0))
			grid.add_child(RaggedLedger.corrected_price(old_txt, price_txt, _font, 15, _ink(Palette.TEXT_PAPER), absi(String(id).hash())))
		else:
			grid.add_child(_cell(price_txt, 15, Palette.TEXT_PAPER, true))
		grid.add_child(_cell("%s %d%%" % ["·" if flat else ("+" if change > 0.0 else "-"), roundi(absf(change))], 15, arrow_ink, true))
		grid.add_child(_cell(Market.format_need(id, kg) if kg > 0.0 else "-", 15, name_ink, true))
		grid.add_child(_cell(Market.rub_text(Market.value_of(_gs, id, kg)) if kg > 0.0 else "", 15, Palette.TEXT_PAPER, true))
		if kg > 0.0:
			owned += 1
			var b := _button("Sprzedaj")
			b.pressed.connect(sell.bind(String(id)))
			grid.add_child(b)
		else:
			grid.add_child(Control.new())
	if owned == 0:
		_content.add_child(_label("Nie masz metalu do sprzedania. Spal kable w piecu w piwnicy.", 14, Palette.CONCRETE))
	_content.add_child(_label("Masz: %s" % Market.rub_text(float(_gs.state["money"])), 18, Palette.BRASS))
	_content.add_child(_label(note, 15, Palette.GOOD_GREEN))
	var row := _row_right()
	if owned > 1:
		var all_btn := _button("Sprzedaj wszystko")
		all_btn.pressed.connect(sell_everything)
		row.add_child(all_btn)
	var close_btn := _button("Wróć do piwnicy (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)

func _cell(text: String, size: int, ink: Color, right := false) -> Label:
	var l := _label(text, size, ink)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l

# "Sell or build": what the next elevator stage still needs, so selling metal you will need later is a conscious choice.
func _elevator_box() -> Control:
	var box := VBoxContainer.new()  # no frame: a tape label and typed lines under it
	var v := box
	var stage := Elevator.current_stage(_gs)
	if stage.is_empty():
		v.add_child(_label("Winda gotowa. Nic już nie trzeba.", 14, Palette.GOOD_GREEN))
		return box
	var tape := RaggedUI.tape_label("WINDA, etap %d/%d: %s" % [Elevator.stage_index(_gs) + 1, Elevator.stages().size(), stage["name"]], 4, 15, _font)
	tape.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # keep its own width, not stretched over the sheet
	v.add_child(tape)
	var parts: Array = []
	var missing := Elevator.still_needed(_gs)
	for id in missing.keys():
		var metal_name := "Pieniądze" if id == "money" else String(Market.metals()[id]["name"])
		parts.append("%s: %s (masz %s)" % [metal_name, Market.format_need(id, float(missing[id])), Market.format_need(id, Elevator.have(_gs, id))])
	v.add_child(_label("  ·  ".join(parts), 13, Palette.TEXT_PAPER))
	v.add_child(_label("Metal sprzedany tutaj nie trafi do windy. Wybór należy do ciebie.", 12, Palette.CONCRETE))
	return box
