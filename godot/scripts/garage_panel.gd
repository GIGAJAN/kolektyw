# The garage screen (port of src/cellar/garagePanel.js): your vehicles with what they carry and where they reach, "Kup" for the
# ones you don't own, "Wybierz" to ride another one you own. Opened by the phone's "Garaż" call: GaragePanel.open(parent).
# Same paper sheet as the scrapyard (dark_screen.gd). Logic: vehicle_logic.gd.
extends "res://scripts/dark_screen.gd"

const Logic := preload("res://scripts/vehicle_logic.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")

var _gs: Node
var note := ""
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

func _ready() -> void:
	super._ready()
	panel_width = 640.0
	sheet_seed = 5
	_gs = get_node("/root/GameState")

func open() -> void:
	note = ""
	super.open()

func buy(id: String) -> bool:
	var r := Logic.buy(_gs, id)
	note = String(r["message"])
	note_good = bool(r["ok"])
	refill()
	return note_good

func select(id: String) -> void:
	var overflow := Logic.select(_gs, id)
	note = "Jedziesz: %s. %s" % [Logic.vehicles()[id]["name"], overflow]
	note_good = overflow == ""
	_gs.save_game()
	refill()

func _fill() -> void:
	var vs := Logic.vehicles()
	_content.add_child(_label("GARAŻ", 26, Palette.BRASS))
	_content.add_child(_label("Udźwig na wyprawie: %d kg" % int(_gs.bag_capacity()), 15, Palette.TEXT_PAPER))
	for id in Logic.order():
		var v: Dictionary = vs[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var riding: bool = Logic.current_id(_gs) == id
		col.add_child(_label("%s%s" % [v["name"], "  (TWÓJ)" if riding else ""], 18, Palette.TEXT_PAPER))
		col.add_child(_label("+%d kg · miejsca do poz. %d · %s" % [int(v["bonusKg"]), int(v["maxTier"]), v["desc"]], 13, Palette.CONCRETE))
		row.add_child(col)
		if not Logic.owns(_gs, id):
			var b := _button("Kup %d rub." % int(v["price"]))
			b.pressed.connect(buy.bind(id))
			row.add_child(b)
		elif not riding:
			var b2 := _button("Wybierz")
			b2.pressed.connect(select.bind(id))
			row.add_child(b2)
		_content.add_child(row)
	_content.add_child(_label("Masz: %d rub." % int(_gs.state["money"]), 15, Palette.BRASS))
	_content.add_child(_label(note, 14, Palette.GUARD_GREEN if note_good else Palette.FIRE))
	var r := _row_right()
	var close_b := _button("Zamknij (Esc)", Palette.CONCRETE)
	close_b.pressed.connect(close)
	r.add_child(close_b)
	_content.add_child(r)
