# Using the cellar phone (#950): the view walks up to it, six pencilled numbers on the card are the choice, the chosen one has
# a red pencil mark. Dialling: the handset comes up, the wheel turns, it rings (E again = do not wait), then `called`. The
# feldsher answers on the note under the card; a price adds "Niech przyjdzie". What a call does is phone_station.gd.
# Keys (#918): 1..6 dial, W/S or arrows move the mark, E/Enter picks, Esc hangs up. The mouse is the torch, a click picks.
extends "res://scripts/walk_up_view.gd"

signal dialled                   # now it rings
signal called(key: String)
signal agreed
signal put_down                 # hung up after only listening

const PhoneSet := preload("res://scripts/phone_set.gd")
const YES := "yes"
const HANG := "hang"             # the phone itself: a click on it hangs up

var talk: RefCounted             # a call that goes on by keys under the handset (upgrade_shop.gd, #1036)
var line := ""
var offer := 0
var marked := 0                  # the numbers in order, then "Niech przyjdzie"
var ringing := -1                # the row that is being dialled, -1 = nobody
var listening := false           # you answered it (#1133): nothing to pick, only to hang up
var _phone: PhoneSet
var _calls: Array
var _since := 0.0                # seconds since that number was picked
var _rang := false
var _hand := 0.0                 # how far the handset is up
var _held := false               # somebody is (or was) on the line

func start(set_in: PhoneSet, cfg: Dictionary) -> void:
	_phone = set_in
	_calls = cfg["calls"]
	setup(cfg)
	picked.connect(_picked)
	focus_changed.connect(_focused)
	arrived.connect(_say)

func on() -> bool:
	return screen != null and screen.is_open()

# How many things can be picked: the numbers, then the answer to her price.
func picks() -> int:
	return _calls.size() + (1 if offer > 0 else 0)

func open(player: Node3D, instant := false) -> void:
	if is_open():
		return
	talk = null
	line = ""
	offer = 0
	marked = 0
	ringing = -1
	_held = false
	listening = false
	_phone.write("", "")
	enter(player, _controls(), _id(0), instant)

# It rang and you lift the handset. The card is out of reach: the only control is the phone itself.
func listen(player: Node3D, instant := false) -> void:
	if is_open():
		return
	talk = null
	line = ""
	offer = 0
	ringing = -1
	listening = true
	_held = true
	_phone.write("", "")
	_phone.point(-1)
	enter(player, _controls().filter(func(c: Dictionary) -> bool: return c["id"] == HANG), HANG, instant)

func hang_up(instant := false) -> void:
	talk = null
	ringing = -1
	_held = false
	if instant:
		_hand = 0.0
		_phone.lift(0.0)
	_phone.wind(0, 0.0)
	_phone.point(-1)
	if listening:
		put_down.emit()  # the sound stops as the handset goes down, not when you have stepped back
		listening = false
	leave(instant)

# What came from the other end; `price` > 0 = something to agree to.
func answer(text: String, price: int) -> void:
	line = text
	offer = price
	ringing = -1
	_held = true
	_phone.wind(0, 0.0)
	_phone.write(line, _yes() if offer > 0 else "")
	screen.controls = _controls()
	_move(mini(marked, picks() - 1))   # "Niech przyjdzie" is gone after paying

func start_talk(with: RefCounted) -> void:
	answer("", 0)
	talk = with
	_say()

func dial(row: int) -> void:
	talk = null
	_move(row)
	ringing = row
	_since = 0.0
	_rang = false
	_held = true
	_say()

func _yes() -> String:
	return String(_cfg["words"]["yes"]) % offer

func _id(row: int) -> String:
	return YES if row >= _calls.size() else String(_calls[row]["key"])

func _controls() -> Array:
	var phone := _phone.global_transform * (_v(_cfg["phone"]["pos"]) + Vector3(0, 0.1, 0.05))
	var out := []
	for i in picks():
		var r := PhoneSet.spot(i)
		var at := _phone.global_transform * _phone.on_paper(i, r.get_center(), 0.004)
		out.append({"id": _id(i), "kind": "button", "at": at, "half": r.size * 0.5, "aim": at.lerp(phone, float(_cfg["torch"]["share"]))})
	out.append({"id": HANG, "kind": "button", "at": phone, "half": Vector2(0.1, 0.07)})
	return out

func _move(row: int) -> void:
	marked = row
	screen._walk_to(_id(row))

# The mouse and the keys share one mark; it stays where it was while the torch wanders elsewhere.
func _focused(id: String) -> void:
	if listening:
		_say()
		return
	for i in picks():
		if _id(i) == id:
			marked = i
	_phone.point(marked)
	_say()

func _picked(id: String) -> void:
	if listening:
		if id == HANG:
			hang_up()
	elif ringing >= 0:
		_connect()
	elif id == HANG:
		hang_up()
	elif id == YES:
		agreed.emit()
	else:
		dial(marked)

func _connect() -> void:
	var row := ringing
	ringing = -1
	called.emit(_id(row))

func _say() -> void:
	if caption == null:
		return
	var w: Dictionary = _cfg["words"]
	if listening:
		caption.write("", "", w["footRinging"])
	elif ringing >= 0:
		caption.write("", String(w["ringing"]) % [_calls[ringing]["name"], _calls[ringing]["number"]], w["footRinging"])
	elif talk != null:
		var said: Array = talk.words()
		caption.write(said[0], said[1], said[2])
	elif screen.focused == HANG:
		caption.write("", w["hang"], w["foot"])
	elif marked >= _calls.size():
		caption.write("", _yes(), w["footYes"])
	else:
		caption.write("", w["ask"], w["foot"])

func _process(delta: float) -> void:
	var r: Dictionary = _cfg["ring"]
	var to := 1.0 if _held else 0.0
	if _hand != to:
		_hand = move_toward(_hand, to, delta / float(r["liftSeconds"]))
		_phone.lift(_hand)
	super._process(delta)
	if ringing < 0:
		return
	_since += delta
	var wound := (_since - float(r["liftSeconds"])) / float(r["windSeconds"])
	# the wheel runs back slower than the finger wound it, ticking
	_phone.wind(ringing, smoothstep(0.0, 1.0, wound) if wound < 1.0 else 1.0 - clampf((wound - 1.0) * float(r["windSeconds"]) / 0.5, 0.0, 1.0))
	if wound >= 1.0 and not _rang:
		_rang = true
		dialled.emit()
	if _since >= float(r["liftSeconds"]) + float(r["windSeconds"]) + float(r["answerSeconds"]):
		_connect()

func _input(event: InputEvent) -> void:
	if not on():
		return
	var key := event as InputEventKey
	if key == null:
		super._input(event)
		return
	if not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()  # neither the pause menu nor the screen we open may see this key
	var code := key.physical_keycode
	if code == KEY_ESCAPE:
		hang_up()
	elif listening:
		return
	elif talk != null and talk.key(KEY_E if event.is_action("interact") else code):
		_say()
	elif code == KEY_E or code == KEY_ENTER or code == KEY_KP_ENTER or event.is_action("interact"):
		_picked(_id(marked))
	elif ringing >= 0:
		return
	elif code >= KEY_1 and code < KEY_1 + _calls.size():
		dial(code - KEY_1)
	elif code >= KEY_KP_1 and code < KEY_KP_1 + _calls.size():
		dial(code - KEY_KP_1)
	elif code == KEY_W or code == KEY_UP:
		_move(posmod(marked - 1, picks()))
	elif code == KEY_S or code == KEY_DOWN:
		_move(posmod(marked + 1, picks()))
