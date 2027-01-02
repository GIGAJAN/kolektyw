# The garage screen (rules: a port of src/cellar/garagePanel.js): your vehicles and the ones for sale. Opened from the wall map and by
# the phone's "Garaż" call: GaragePanel.open_in(parent). What it looks like is garage_yard_view.gd (#687): a click on a vehicle you
# can pay for buys it, a click on one of yours takes it. Logic and numbers: vehicle_logic.gd, data/vehicles.json.
extends "res://scripts/bench_panel.gd"

const Logic := preload("res://scripts/vehicle_logic.gd")
const Market := preload("res://scripts/market_logic.gd")
const YardView := preload("res://scripts/garage_yard_view.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")

var note_good := false

# Opens (creating on first use) the garage screen under `parent`.
static func open_in(parent: Node) -> Node:
	var p := parent.get_node_or_null("GaragePanel")
	if p == null:
		p = GaragePanel.new()
		p.name = "GaragePanel"
		parent.add_child(p)
	p.open()
	return p

func _new_view() -> Control:
	return YardView.new()

func _picked(id: String) -> void:
	if not Logic.owns(_gs, id):
		buy(id)
	elif Logic.current_id(_gs) != id:
		select(id)

func buy(id: String) -> bool:
	var r := Logic.buy(_gs, id, _on_left_behind)
	note = String(r["message"])
	note_good = bool(r["ok"])
	if note_good and is_open:
		view.bought(id, int(Logic.vehicles()[id]["price"]))
	refill()
	if not note_good and is_open and _stand(id) == YardView.Stand.TOO_DEAR:
		view.rattle(id)
	if note_good:
		_gs.after_agreed(_on_agreed)
	return note_good

# A guest hears a moment later what did not fit on the new one.
func _on_left_behind(text: String) -> void:
	note = text
	refill()

# A guest's purchase the host turned down: the caption says why instead of "Kupiono" (#1038).
func _on_agreed(ok: bool, why: String) -> void:
	if ok:
		return
	note = why
	note_good = false
	refill()

func select(id: String) -> void:
	var full := Logic.seats_note(id, _crew())
	if full != "":  # the crew would not fit: you stay on the one you have (#1291)
		note = full
		note_good = false
		refill()
		return
	var overflow := Logic.select(_gs, id)
	note = ("Jedziesz: %s. %s" % [Logic.vehicles()[id]["name"], overflow]).strip_edges()
	note_good = overflow == ""
	_gs.save_game()
	refill()

# ---- what is shown ----

func refill() -> void:
	if not is_open:
		return
	var now := {}
	for id: String in Logic.order():
		now[id] = {"stand": _stand(id), "price": int(Logic.vehicles()[id]["price"])}
	view.show_state(now)
	_note_for = view.focused
	_caption()

func _stand(id: String) -> int:
	if Logic.current_id(_gs) == id:
		return YardView.Stand.IN_USE
	if Logic.owns(_gs, id):
		return YardView.Stand.MINE
	return YardView.Stand.FOR_SALE if int(_gs.state["money"]) >= int(Logic.vehicles()[id]["price"]) else YardView.Stand.TOO_DEAR

var _note_for := ""  # the last answer stays until the torch moves on to another vehicle

func _caption() -> void:
	var foot := "Masz: %s" % Market.rub_text(float(_gs.state["money"]))
	var leave := foot + "    Esc: wróć"
	var id: String = view.focused
	view.dim = false
	if note != "" and id == _note_for:
		view.set_caption(note, _about(id) if id != "" and note_good else "", leave)
		return
	note = ""
	if id == "":
		view.set_caption("Garaże", "Poświeć na pojazd. Teraz jeździsz: %s." % Logic.current(_gs)["name"], leave)
		return
	var v: Dictionary = Logic.vehicles()[id]
	match _stand(id):
		YardView.Stand.IN_USE:
			view.set_caption("%s, tym jeździsz" % v["name"], _about(id), leave)
		YardView.Stand.MINE:
			view.set_caption("%s, to już twoje" % v["name"], _about(id), foot + "    Kliknij: jedź tym")
		YardView.Stand.FOR_SALE:
			view.set_caption("%s, %s" % [v["name"], Market.rub_text(float(v["price"]))], _about(id), foot + "    Kliknij: kup")
		_:
			view.dim = true
			view.set_caption("%s, %s" % [v["name"], Market.rub_text(float(v["price"]))], _about(id), "%s, brakuje %s    Esc: wróć" % [foot.trim_suffix("."), Market.rub_text(float(v["price"]) - float(_gs.state["money"]))])

func _crew() -> int:
	return Logic.crew(get_node_or_null("/root/Net"))

# What the old rows said: how much it carries, how many it seats, how fast it is, how far it goes, and the seller's words.
func _about(id: String) -> String:
	var v: Dictionary = Logic.vehicles()[id]
	var kg: float = _gs.bag_capacity() - float(Logic.current(_gs)["bonusKg"]) + float(v["bonusKg"])
	return "Udźwig %d kg, %s, %d km/h, wyprawy do poziomu %d. %s" % [int(kg), Logic.seats_text(id, _crew()), int(v["speedKmh"]), int(v["maxTier"]), v["desc"]]
