# The kiosk screen (#760, #655), reached from the cellar phone like the pawnshop. A click on a thing or on its price card
# buys one into the stash; rules in shop_logic.gd, the picture is shop_kiosk_view.gd. Buying saves the game.
extends "res://scripts/bench_panel.gd"

const Shop := preload("res://scripts/shop_logic.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Market := preload("res://scripts/market_logic.gd")
const KioskView := preload("res://scripts/shop_kiosk_view.gd")

var _said := ""  # her line about the last try, until you look at something else

func open() -> void:
	_said = ""
	super.open()

func _new_view() -> Control:
	var v := KioskView.new()
	v.focus_changed.connect(func(_id: String) -> void: _said = "")  # before the panel's own caption hook
	return v

func _picked(id: String) -> void:
	buy(KioskView.item_of(id))

func buy(id: String) -> String:
	var why := Shop.buy(_gs, id)
	note = ""
	_said = ""
	if why == "":
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))
		note = ("Kupiono: %s. Masz na wyprawy." if Shop.sells_tool(id) else "Kupiono: %s. Leży w schowku.") % Shop.name_of(id)
		_gs.save_game()
		if is_open:
			view.sale(id)
		_gs.after_agreed(_on_agreed)
	elif why != "unknown":
		_said = "%s: \"%s\"" % [Shop.cfg()["SELLER"], Shop.cfg()["LINES"][why]]
	refill()
	return why

# A guest's purchase the host turned down: her caption says why instead of "Kupiono" (#1038).
func _on_agreed(ok: bool, why: String) -> void:
	if ok:
		return
	note = why
	_said = why
	refill()

func refill() -> void:
	if not is_open:
		return
	var shelf := {}
	for id: String in Shop.ids():
		shelf[id] = {"stock": Shop.stock(_gs, id), "price": Shop.price(id)}
	view.show_state(shelf)
	_caption()

func _caption() -> void:
	if not is_open:
		return
	var money := "Masz: %s" % Market.rub_text(float(_gs.state["money"]))
	var leave := money + "    Esc: wróć"
	var id: String = KioskView.item_of(view.focused)
	if id != "":
		var left := Shop.stock(_gs, id)
		var body := _said
		if body == "":
			body = "Na dziś zostało: %d." % left if left > 0 else "Na dziś już nie ma."
			if Shop.sells_tool(id):
				body = String(Shop.tool(id)["desc"]) if left > 0 else "Już to masz."
			if note != "":
				body = note + " " + body
		view.set_caption("%s: %s" % [Shop.name_of(id), Market.rub_text(Shop.price(id))], body, money + "    Kliknij: kup" if left > 0 else leave)
	else:
		view.set_caption("Kiosk", note if note != "" else "Wskaż rzecz albo kartkę z ceną.", leave)
