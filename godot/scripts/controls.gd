# Every game key as a named InputMap action (physical keys, so WASD stays WASD on any layout).
# Defaults come from data/controls.json; the player's own choices ("keys" in settings.json) are applied on top by Menu.
# Esc, F6, F7 and F9 stay fixed (menu / debug) and are not here.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var _defs: Array = []
static var _groups: Array = []
static var _fixed: Array = []
static var _keys := {}       # action -> keycode, also while the InputMap is muted
static var _muted := false

static func _load() -> void:
	if not _defs.is_empty():
		return
	var c: Dictionary = GameData.load_data("controls")["CONTROLS"]
	_defs = c["actions"]
	_groups = c["groups"]
	_fixed = c["fixed"]

static func defs() -> Array:
	_load()
	return _defs

static func groups() -> Array:
	_load()
	return _groups

static func fixed() -> Array:
	_load()
	return _fixed

static func default_key(action: String) -> int:
	for d in defs():
		if d["id"] == action:
			return int(OS.find_keycode_from_string(String(d["key"])))
	return 0

# Put all actions into the InputMap with their default key, then the saved overrides (id -> keycode).
static func register(overrides: Dictionary = {}) -> void:
	for d in defs():
		var id := String(d["id"])
		var k := default_key(id)
		if overrides.has(id):
			k = int(overrides[id])
		_set_key(id, k)

static func _set_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	_keys[action] = keycode
	if _muted:
		return
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode as Key
	InputMap.action_add_event(action, ev)

static func key_of(action: String) -> int:
	return int(_keys.get(action, 0))

# A pause while the world goes on (friends, #675): no game key does anything, and none stays pressed. The choices are kept.
static func mute(on: bool) -> void:
	if on == _muted:
		return
	_muted = on
	for action: String in _keys:
		_set_key(action, _keys[action])
		if on:
			Input.action_release(action)

# The key's name for prompts and the keys sheet ("E", "Shift", "Space").
static func label(action: String) -> String:
	var k := key_of(action)
	if k == 0:
		return "?"
	var s := OS.get_keycode_string(k as Key)
	return s if s != "" else "?"

static func action_label(action: String) -> String:
	for d in defs():
		if d["id"] == action:
			return String(d["label"])
	return action

# Bind `keycode` to `action`. If another action had that key the two swap; returns that other action's id (or "").
static func rebind(action: String, keycode: int) -> String:
	var old := key_of(action)
	var other := ""
	for d in defs():
		var id := String(d["id"])
		if id != action and key_of(id) == keycode:
			other = id
			break
	_set_key(action, keycode)
	if other != "":
		_set_key(other, old)
	return other

static func reset() -> void:
	register({})

# Only what differs from the defaults (this is what gets saved).
static func overrides() -> Dictionary:
	var o := {}
	for d in defs():
		var id := String(d["id"])
		if key_of(id) != default_key(id):
			o[id] = key_of(id)
	return o
