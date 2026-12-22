# The call menu of the cellar phone: four numbers (phone.js createMenu). Emits `picked("scrapyard" | "pawnshop" | "shop" | "garage")`.
# `open(text)` can also show a line from the other end (the garage, until its screen exists).
extends "res://scripts/dark_screen.gd"

signal picked(key: String)

var line := ""

func _ready() -> void:
	super._ready()
	panel_width = 420.0
	sheet_seed = 11

func open(text := "") -> void:
	line = text
	super.open()

func _fill() -> void:
	_content.add_child(_label("TELEFON", 24, Palette.BRASS))
	_content.add_child(_label("Do kogo dzwonisz?", 14, Palette.TEXT_PAPER))
	for n in [["Skup złomu", "scrapyard"], ["Lombard", "pawnshop"], ["Kiosk", "shop"], ["Garaż", "garage"]]:
		var b := _button("Zadzwoń: %s" % n[0])
		b.pressed.connect(picked.emit.bind(n[1]))
		_content.add_child(b)
	if line != "":
		_content.add_child(_label(line, 15, Palette.GOOD_GREEN))
	var row := _row_right()
	var close_btn := _button("Odłóż słuchawkę (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)
