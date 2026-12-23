# The pawnshop screen "Lombard" (rules: a port of src/market/lombard.js), opened from the cellar phone. Buys only valuables
# (medals, watches...); numbers and rules in lombard_logic.gd. What it looks like is lombard_counter_view.gd (#686): a click on a
# thing sells it through the hatch, a click on its price pushes the scrap back under the glass (haggling). Selling saves the game.
extends "res://scripts/bench_panel.gd"

const Lombard := preload("res://scripts/lombard_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Market := preload("res://scripts/market_logic.gd")
const CounterView := preload("res://scripts/lombard_counter_view.gd")

var _quote := ""   # what he says when you come in
var _answer := ""  # what he said to the last haggle

func open() -> void:
	var lines: Array = Lombard.cfg()["lines"]
	_quote = String(lines[randi() % lines.size()])
	_answer = ""
	super.open()

func _new_view() -> Control:
	var v := CounterView.new()
	v.answered.connect(_caption)
	return v

func _picked(id: String) -> void:
	if id.begins_with("tag:"):
		haggle(CounterView.item_of(id))
	elif id != "rules":
		sell(id)

func sell(id: String) -> int:
	var name := String(Lombard.items()[id]["name"])
	var pay: int = Lombard.sell(_gs, id)
	if pay > 0:
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))
		note = "Sprzedano: %s za %s" % [name, Market.rub_text(pay)]
		if Lombard.is_hot(id):
			note += ". Ciepło +%d" % int(Lombard.cfg()["hot"][id]["heat"])
		_answer = ""
		_gs.save_game()
		if is_open:
			view.sale(id, pay)
	refill()
	return pay

func haggle(id: String) -> void:
	if Lombard.is_hot(id):
		note = "Targu nie ma"
		_answer = "%s: \"%s\"" % [Lombard.cfg()["owner"], Lombard.cfg()["hotNoHaggle"]]
		if is_open and view.tags.has(id):
			view.refuse_again(id)
		_caption()
		return
	if Lombard.has_haggled(_gs, id):
		if is_open and view.tags.has(id):
			view.refuse_again(id)
		return
	var c: Dictionary = Lombard.cfg()
	var before := Lombard.offer_for(_gs, id)
	var won: bool = Lombard.haggle(_gs, id)
	var lines: Array = c["win"] if won else c["offended"]
	note = "%s: %s → %s" % ["Dołożył" if won else "Obraził się", before, Market.rub_text(Lombard.offer_for(_gs, id))]
	_answer = "%s: \"%s\"" % [c["owner"], lines[randi() % lines.size()]]
	if is_open and view.tags.has(id):
		view.haggled(id, won)
	refill()

# ---- what is shown ----

func refill() -> void:
	if not is_open:
		return
	var goods := {}
	for e: Dictionary in Lombard.valuables(_gs):
		var id := String(e["item"])
		var now := Lombard.offer_for(_gs, id)
		var old := _first_offer(id)
		var mood := CounterView.Mood.NOT_ASKED
		if Lombard.has_haggled(_gs, id):
			mood = CounterView.Mood.GAVE_IN if _mult(id) > 1.0 else CounterView.Mood.OFFENDED
		goods[id] = {"count": int(e["count"]) + int(goods.get(id, {}).get("count", 0)), "now": now, "old": old, "mood": mood}
	view.show_state(goods)
	_caption()

func _mult(id: String) -> float:
	return float(Lombard.haggled.get(Lombard._key(_gs, id), 1.0))

# Today's price before the haggle: asked from the rules themselves, so the rounding is theirs.
func _first_offer(id: String) -> int:
	var key := Lombard._key(_gs, id)
	if not Lombard.haggled.has(key):
		return Lombard.offer_for(_gs, id)
	var mult: float = Lombard.haggled[key]
	Lombard.haggled.erase(key)
	var old := Lombard.offer_for(_gs, id)
	Lombard.haggled[key] = mult
	return old

func _caption() -> void:
	var owner_name := String(Lombard.cfg()["owner"])
	var foot := "Masz: %s" % Market.rub_text(float(_gs.state["money"]))
	var leave := foot + "    Esc: wróć do piwnicy"
	var id: String = CounterView.item_of(view.focused)
	if view.thinking:
		view.set_caption("...", "%s czyta kartkę." % owner_name, foot)
	elif view.focused == "rules":
		view.set_caption("Zasady", "O cenę każdej rzeczy targujesz się raz dziennie. Albo dołoży, albo się obrazi i da mniej.", leave)
	elif id != "" and view.focused.begins_with("tag:"):
		var offer := "Oferta: %s" % Market.rub_text(Lombard.offer_for(_gs, id))
		var item := String(Lombard.items()[id]["name"])
		if Lombard.is_hot(id):
			view.set_caption(offer, "%s. Gorący towar, cena stała." % item, leave)
		elif Lombard.has_haggled(_gs, id):
			view.set_caption(offer, "%s. Było %s, to jego ostatnie słowo na dziś." % [item, Market.rub_text(_first_offer(id))], leave)
		else:
			view.set_caption(offer, "%s. Za mało? Oddaj kartkę pod szybą." % item, foot + "    Kliknij: targuj się")
	elif id != "":
		var count: int = _gs.count_item(id)
		view.set_caption(("%d× " % count if count > 1 else "") + String(Lombard.items()[id]["name"]),
			"%s. %s da %s" % [_sentence(Lombard.condition_text(_gs, id)), owner_name, Market.rub_text(Lombard.offer_for(_gs, id))], foot + "    Kliknij: na tackę")
	elif note != "":
		view.set_caption(note, _answer, leave)
	elif view.things.is_empty():
		view.set_caption("Lombard", "Nie masz nic wartościowego. Medale, zegarki i srebra szukaj na wyprawach.", leave)
	else:
		view.set_caption("Lombard", "%s: \"%s\"" % [owner_name, _quote], leave)

static func _sentence(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)
