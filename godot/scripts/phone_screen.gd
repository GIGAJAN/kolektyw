# The call menu of the cellar phone: numbers (phone.js createMenu). Emits `picked("scrapyard" | "pawnshop" | "garage" | "feldsher" | "shop")`.
# `open(text, price)` can also show a line from the other end; a price adds the button that agrees to it (`agreed`, the feldsher).
extends "res://scripts/dark_screen.gd"

signal picked(key: String)
signal agreed

var line := ""
var offer := 0

func _ready() -> void:
	super._ready()
	panel_width = 420.0
	sheet_seed = 11

func open(text := "", price := 0) -> void:
	line = text
	offer = price
	super.open()

func _fill() -> void:
	_content.add_child(_label("TELEFON", 24, Palette.BRASS))
	_content.add_child(_label("Do kogo dzwonisz?", 14, Palette.TEXT_PAPER))
	for n in [["Skup złomu", "scrapyard"], ["Lombard", "pawnshop"], ["Garaż", "garage"], ["Felczerka", "feldsher"], ["Kiosk", "shop"]]:
		var b := _button("Zadzwoń: %s" % n[0])
		b.pressed.connect(picked.emit.bind(n[1]))
		_content.add_child(b)
	if line != "":
		_content.add_child(_label(line, 15, Palette.GOOD_GREEN))
	if offer > 0:
		var yes := _button("Niech przyjdzie (%d rub.)" % offer)
		yes.pressed.connect(agreed.emit)
		_content.add_child(yes)
	var row := _row_right()
	var close_btn := _button("Odłóż słuchawkę (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)
