# The call menu of the cellar phone: numbers (phone.js createMenu). Emits `picked("scrapyard" | "pawnshop" | "garage" | "feldsher" | "shop")`.
# `open(text, price)` can also show a line from the other end; a price adds the button that agrees to it (`agreed`, the feldsher).
# Keys (#918): 1..5 dial a number, W/S or arrows move the highlight, E/Enter presses it. The highlight is the button focus,
# which menu_scrap.gd draws the same way as mouse hover.
extends "res://scripts/dark_screen.gd"

signal picked(key: String)
signal agreed

var line := ""
var offer := 0
var _picks: Array[Button] = []  # the five numbers, then "Niech przyjdzie" when offered
var _marked := 0

func _ready() -> void:
	super._ready()
	panel_width = 420.0
	sheet_seed = 11

func open(text := "", price := 0) -> void:
	line = text
	offer = price
	if not is_open:
		_marked = 0
	super.open()

func _input(event: InputEvent) -> void:
	super._input(event)
	var key := event as InputEventKey
	if not is_open or key == null or not key.pressed or key.echo:
		return
	var code := key.physical_keycode
	var number := -1
	if code >= KEY_1 and code <= KEY_5:
		number = code - KEY_1
	elif code >= KEY_KP_1 and code <= KEY_KP_5:
		number = code - KEY_KP_1
	if number >= 0:
		_mark(number)
	elif code == KEY_W or code == KEY_UP:
		_mark(posmod(_marked - 1, _picks.size()))
	elif code == KEY_S or code == KEY_DOWN:
		_mark(posmod(_marked + 1, _picks.size()))
	elif not (code == KEY_E or code == KEY_ENTER or code == KEY_KP_ENTER or event.is_action("interact")):
		return
	get_viewport().set_input_as_handled()  # neither the focus navigation nor the screen we open may see this key
	if number >= 0 or code == KEY_E or code == KEY_ENTER or code == KEY_KP_ENTER or event.is_action("interact"):
		_picks[_marked].pressed.emit()

func _mark(i: int) -> void:
	_marked = i
	_picks[i].grab_focus()

func _pickable(b: Button) -> void:
	var i := _picks.size()
	_picks.append(b)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(_mark.bind(i))  # the mouse and the keys share one highlight
	_content.add_child(b)

func _fill() -> void:
	_picks.clear()
	_content.add_child(_label("TELEFON", 24, Palette.BRASS))
	_content.add_child(_label("Do kogo dzwonisz?", 14, Palette.TEXT_PAPER))
	for n in [["Skup złomu", "scrapyard"], ["Lombard", "pawnshop"], ["Garaż", "garage"], ["Felczerka", "feldsher"], ["Kiosk", "shop"]]:
		var b := _button("Zadzwoń: %s" % n[0])
		b.pressed.connect(picked.emit.bind(n[1]))
		_pickable(b)
	if line != "":
		_content.add_child(_label(line, 15, Palette.GOOD_GREEN))
	if offer > 0:
		var yes := _button("Niech przyjdzie (%d rub.)" % offer)
		yes.pressed.connect(agreed.emit)
		_pickable(yes)
	var row := _row_right()
	var close_btn := _button("Odłóż słuchawkę (Esc)", Palette.CONCRETE)
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	_content.add_child(row)
	_marked = mini(_marked, _picks.size() - 1)  # "Niech przyjdzie" is gone after paying
	_picks[_marked].grab_focus()
