# "Klawiszologia": what stands on the list of keys glued inside the cabinet's door (#672), always the real keys.
# Pick a line, then press the new key: the line changes at once. Esc or a click gives up. A key already in use swaps places
# with the other action: a red pencil note says so and both lines turn red. The stamp brings the defaults back.
# The paper: title_cabinet_keys.gd; camera, picking and waiting for the key: world_screen.gd; look rules: docs/MOODBOARD.md "Menus".
extends RefCounted

const ControlsScript := preload("res://scripts/controls.gd")
# Names too long for a typed line
const SHORT := {"Backspace": "Bksp", "PageUp": "PgUp", "PageDown": "PgDn", "CapsLock": "Caps", "ScrollLock": "ScrLk", "NumLock": "NumLk",
	"BracketLeft": "[", "BracketRight": "]", "Semicolon": ";", "Apostrophe": "'", "BackSlash": "\\", "Slash": "/", "Comma": ",", "Period": ".",
	"Minus": "-", "Equal": "=", "QuoteLeft": "`", "Kp Enter": "Num Ent", "Kp Add": "Num +", "Kp Subtract": "Num -", "Kp Multiply": "Num *",
	"Kp Divide": "Num /", "Kp Period": "Num ."}

var _screen: Node
var _texts: Dictionary
var _on_change: Callable
var _said := ""       # a red note that stays until you go to another line
var _said_at := ""
var _red := []        # lines whose key has just changed places

# `stair`: title_stairwell.gd; `on_change` saves the settings.
func open(stair: Control, texts: Dictionary, back: String, instant: bool, on_change: Callable) -> void:
	_texts = texts
	_on_change = on_change
	_screen = stair.screen
	var lines := []
	for g: String in ControlsScript.groups():
		lines.append({"head": g})
		for d: Dictionary in ControlsScript.defs():
			if d["group"] == g:
				lines.append({"id": d["id"], "kind": "key", "text": d["label"], "tail": key_name(d["id"])})
		for d: Dictionary in ControlsScript.fixed():  # keys that can't change (Esc)
			if d["group"] == g:
				lines.append({"id": "fixed" + d["key"], "kind": "still", "text": d["label"], "tail": d["key"]})
	stair.open_keys(lines, _texts["keys"], _texts["reset"], back, instant)
	for c: Dictionary in _screen.controls:
		if c["kind"] == "key":
			c["catch"] = _rebind.bind(c["id"])
	_screen.focus_changed.connect(_on_focus)
	_screen.waiting_changed.connect(_on_waiting)
	_screen.pressed.connect(_on_pressed)
	_refresh()

static func key_name(action: String) -> String:
	var n := ControlsScript.label(action)
	return SHORT.get(n, n)

func _refresh() -> void:
	for d: Dictionary in ControlsScript.defs():
		var id: String = d["id"]
		var waits: bool = _screen.waiting == id
		_screen.say(id, {"tail": "?" if waits else key_name(id), "tail_ink": Palette.EYE_VEIN if waits or id in _red else Palette.NEAR_BLACK})
	var red: bool = _said != "" or _screen.waiting != ""
	_screen.say("remark", {"text": _texts["keyWait"] if _screen.waiting != "" else (_said if _said != "" else _about(_screen.focused)),
		"ink": Palette.EYE_VEIN if red else Palette.NEAR_BLACK})

func _about(id: String) -> String:  # what the action does
	for d: Dictionary in ControlsScript.defs():
		if d["id"] == id:
			return d["desc"]
	for d: Dictionary in ControlsScript.fixed():
		if "fixed" + d["key"] == id:
			return d["desc"]
	return ""

func _on_focus(id: String) -> void:
	if id != _said_at:
		_said = ""
	_refresh()

func _on_waiting(id: String) -> void:
	if id != "":
		_said = ""
		_red = []
	_refresh()

func _rebind(code: int, id: String) -> void:
	var other: String = ControlsScript.rebind(id, code)
	if other != "":
		_red = [id, other]
		_say(_texts["keyTaken"] % ControlsScript.action_label(other))
	_on_change.call()
	_refresh()

func _on_pressed(id: String) -> void:
	if id == "reset":
		ControlsScript.reset()
		_red = []
		_say(_texts["keyReset"])
		_on_change.call()
		_refresh()

func _say(text: String) -> void:
	_said = text
	_said_at = _screen.focused
