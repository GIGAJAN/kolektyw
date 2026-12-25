# The scrapyard screen "Skup złomu": selling at the buyer's scale (#685). What it looks like is scrapyard_scale_view.gd; here are
# opening, selling and the words: today's prices in his notebook with the change since yesterday, your kilos, what you would
# get, your money, and what the elevator still needs (the slip on the wall). Opened by the cellar phone. Selling saves the game.
# The rules are a port of src/market/scrapyard.js; left out: orders, the price chart, the "ask before selling" question.
extends "res://scripts/bench_panel.gd"

const Market := preload("res://scripts/market_logic.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Karma := preload("res://scripts/karma_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const ScaleView := preload("res://scripts/scrapyard_scale_view.gd")

var _ticked := {}  # metals sold during this visit

func open() -> void:
	if not is_open:
		_ticked.clear()
	super.open()

func _new_view() -> Control:
	return ScaleView.new()

# ---- selling ----

func _picked(id: String) -> void:
	if id == "all":
		sell_everything()
	elif _kg(ScaleView.metal_of(id)) > 0.0:
		sell(ScaleView.metal_of(id))

func sell(metal_id: String) -> int:
	var metal_name := String(Market.metals()[metal_id]["name"])
	var sold := {metal_id: _kg(metal_id)}
	var pay := Market.sell_metal(_gs, metal_id)
	_coins(pay)
	note = "Sprzedano: %s za %s" % [metal_name, Market.rub_text(pay)]
	_gs.save_game()
	_weigh(sold, pay)
	return pay

# A few coins on the counter (src/market/buyerSounds.js "coins"), only when something was sold.
func _coins(pay: int) -> void:
	if pay > 0:
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))

func sell_everything() -> int:
	var sold := (_gs.state["metals"] as Dictionary).duplicate()
	var pay := Market.sell_all(_gs)
	_coins(pay)
	note = "Sprzedano wszystko za %s" % Market.rub_text(pay)
	_gs.save_game()
	_weigh(sold, pay)
	return pay

func _weigh(sold: Dictionary, pay: int) -> void:
	for id: String in sold:
		if float(sold[id]) > 0.0:
			_ticked[id] = true
	if is_open and pay > 0:
		view.weigh(sold, pay)
	refill()

func _kg(id: String) -> float:
	return float(_gs.state["metals"].get(id, 0.0))

# ---- what is written ----

# Redraws the page, the slip and the heaps from the game's state.
func refill() -> void:
	if not is_open:
		return
	var owned := {}
	for id: String in Market.metals():
		if _kg(id) > 0.0:
			owned[id] = _kg(id)
	view.show_state(owned, page_lines(), int(_gs.state["day"]), slip_lines())
	_caption()

func page_lines() -> Array:
	var short: Dictionary = GameData.load_data("scrapyard_scale")["SCRAPYARD_SCALE"]["shortNames"]
	var out: Array = [{"text": "DZIEŃ %d" % int(_gs.state["day"])}]
	for precious: bool in [false, true]:
		out.append({"text": "RUB. ZA GRAM:" if precious else "RUB. ZA KILO:"})
		for id: String in Market.metals():
			if Market.is_precious(id) != precious:
				continue
			var price := Market.paid_price_of(_gs, id) / (1000.0 if precious else 1.0)
			var change := Market.change_percent(_gs, id)
			out.append({"id": id, "text": String(short.get(id, String(Market.metals()[id]["name"]).to_upper())), "price": Market.price_text(price),
				"old": Market.price_text(price / (1.0 + change / 100.0)) if absf(change) >= 5.0 else "",  # a big move is corrected by pen
				"change": 0 if absf(change) < 0.5 else signi(int(signf(change))), "have": _kg(id) > 0.0, "tick": _ticked.has(id)})
	return out

func slip_lines() -> Array:
	var stage := Elevator.current_stage(_gs)
	if stage.is_empty():
		return ["WINDA", "", "GOTOWA"]
	var out: Array = ["WINDA", "ETAP %d/%d" % [Elevator.stage_index(_gs) + 1, Elevator.stages().size()]]
	var missing := Elevator.still_needed(_gs)
	for id: String in missing:
		if id == "money":
			out.append(Market.rub_text(float(missing[id])).to_upper())
		else:
			out.append("%s %s" % [String(Market.metals()[id]["name"]).to_upper().left(4), Market.format_need(id, float(missing[id])).to_upper()])
	return out

func _caption() -> void:
	var id: String = view.focused
	var foot := "Masz: %s" % Market.rub_text(float(_gs.state["money"]))
	var metal: String = ScaleView.metal_of(id)
	if metal != "":
		var kg := _kg(metal)
		view.set_caption(String(Market.metals()[metal]["name"]) + (", " + Market.format_need(metal, kg) if kg > 0.0 else ""), _talk(_metal_text(metal, kg)), foot + ("    Kliknij: na wagę" if kg > 0.0 else ""))
	elif id == "all":
		var sum := 0
		for m: String in _gs.state["metals"]:
			sum += Market.value_of(_gs, m, _kg(m))
		view.set_caption("Sprzedaj wszystko", _talk("Cały wózek na wagę: %s" % Market.rub_text(sum)), foot)
	elif id == "elevator":
		_elevator_caption(foot)
	elif note != "":
		view.set_caption(note, _talk(""), foot + "    Esc: wróć")
	elif (_gs.state["metals"] as Dictionary).is_empty():
		view.set_caption("Skup złomu", _talk("Nie masz metalu do sprzedania. Spal kable w piecu na działce."), foot + "    Esc: wróć")
	else:
		view.set_caption("Skup złomu", _talk("Płacimy gotówką. Ceny zmieniają się codziennie."), foot + "    Esc: wróć")

# The caption's text with the buyer's remark about the lids under it, when he pays less.
func _talk(body: String) -> String:
	var line := Karma.scrapyard_line(_gs)
	return body if line == "" else (body + "\n" + line).strip_edges()

func _metal_text(id: String, kg: float) -> String:
	var precious := Market.is_precious(id)
	var change := Market.change_percent(_gs, id)
	var text := "%s %s" % [Market.price_text(Market.paid_price_of(_gs, id) / (1000.0 if precious else 1.0)), "rub./g" if precious else "rub./kg"]
	text += ", od wczoraj %s%d%%" % ["+" if change > 0.0 else "-", roundi(absf(change))] if absf(change) >= 0.5 else ", jak wczoraj"
	text += ". Dostaniesz %s" % Market.rub_text(Market.value_of(_gs, id, kg)) if kg > 0.0 else ". Nie masz."
	return text + (" Potrzebne do windy!" if Elevator.still_needed(_gs).has(id) else "")

# "Sell or build": what the next elevator stage still needs, so selling metal you will need later is a conscious choice.
func _elevator_caption(foot: String) -> void:
	var stage := Elevator.current_stage(_gs)
	if stage.is_empty():
		view.set_caption("Winda gotowa", "Nic już nie trzeba.", foot)
		return
	var parts: Array = []
	var missing := Elevator.still_needed(_gs)
	for id: String in missing:
		var metal_name := "Pieniądze" if id == "money" else String(Market.metals()[id]["name"])
		parts.append("%s: %s (masz %s)" % [metal_name, Market.format_need(id, float(missing[id])), Market.format_need(id, Elevator.have(_gs, id))])
	view.set_caption("Winda, etap %d/%d: %s" % [Elevator.stage_index(_gs) + 1, Elevator.stages().size(), stage["name"]],
		", ".join(parts) + "\nMetal sprzedany tutaj nie trafi do windy. Wybór należy do ciebie.", foot)
