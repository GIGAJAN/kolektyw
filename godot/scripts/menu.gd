# Title screen, pause menu and settings (our own, PS1 mood; look rules: docs/MOODBOARD.md "Menus").
# Autoload "Menu". Built in code from Palette colours and data/menu.json.
# The title screen itself is a place, not a list: a night stairwell whose things are the options (title_stairwell.gd, #655);
# the settings are inside its fuse cabinet (#671, #672), the credits on its notice board, "new game?" is asked with the cellar key
# (#673), friends are at its mailboxes (#674). Esc during play (#675): the character raises a wristwatch in the live place
# (wristwatch.gd), the options are on a page tucked under its strap (pause_note.gd). Alone, the game stands still; with friends
# (Net.online) it goes on and only our own keys are held (pause_hold.gd).
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const TitleStairwell := preload("res://scripts/title_stairwell.gd")
const Wristwatch := preload("res://scripts/wristwatch.gd")
const PauseNote := preload("res://scripts/pause_note.gd")
const PauseHold := preload("res://scripts/pause_hold.gd")
const NetLobby := preload("res://scripts/net_lobby.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const SETTINGS_PATH := "user://settings.json"

var _cfg: Dictionary
var _set_cfg: Dictionary
var _root: Control
var _box: Control     # what stands on the screen now, over the picture
var _mode := ""  # "", "title", "pause"
var _settings := {}
var _font: Font      # handwriting (marker), still used by net_raid.gd
var _lobby: RefCounted  # net_lobby.gd: what stands on the mailboxes, made on first use
var _stair: Control  # the title's stairwell (#655), only in title mode
var _keys: RefCounted  # menu_keys.gd: the list of keys inside the cabinet's door, while you read it
var _watch: Node3D   # the raised forearm, only during a pause
var _hold: Node      # keeps our own keys away from a world that goes on

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS  # must keep working while the game is paused
	var d := GameData.load_data("menu")
	_cfg = d["MENU"] as Dictionary
	_set_cfg = d["SETTINGS"] as Dictionary
	# System fonts only (nothing shipped, no licence): handwriting, with plain fallbacks.
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	_load_settings()
	ControlsScript.register(_settings["keys"] as Dictionary)  # all game keys live in the InputMap
	_apply_settings()
	_hold = PauseHold.new()
	add_child(_hold)
	if DisplayServer.get_name() == "headless":
		return  # smoke tests play straight away
	# Wait until Places has put the saved place on screen, then show the title over it.
	await get_tree().process_frame
	await get_tree().process_frame
	open_title()

# ---- settings ----

func _load_settings() -> void:
	_settings = {
		"volume": float(_set_cfg["volume"]["def"]),
		"mouse": float(_set_cfg["mouse"]["def"]),
		"retro": bool(_set_cfg["retro"]["def"]),
		"invertY": bool(_set_cfg["invertY"]["def"]),
		"headBob": float(_set_cfg["headBob"]["def"]),
		"tilt": bool(_set_cfg["tilt"]["def"]),
		"sprintFov": bool(_set_cfg["sprintFov"]["def"]),
		"landDip": bool(_set_cfg["landDip"]["def"]),
		"fov": float(_set_cfg["fov"]["def"]),
		"dot": bool(_set_cfg["dot"]["def"]),
		"keys": {},  # own key choices: action id -> physical keycode (only those that differ from the defaults)
	}
	if FileAccess.file_exists(SETTINGS_PATH):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if p is Dictionary:
			for k in _settings.keys():
				if p.has(k) and typeof(p[k]) == typeof(_settings[k]):
					_settings[k] = p[k]

func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_settings))
		f.close()

func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(_settings["volume"]))))
	Engine.set_meta("mouse_mult", float(_settings["mouse"]))  # read by player.gd
	Engine.set_meta("retro_on", bool(_settings["retro"]))  # read by retro_pass.gd
	# Comfort (motion sickness) options, read by player.gd and interact_hud.gd:
	Engine.set_meta("invert_y", bool(_settings["invertY"]))
	Engine.set_meta("bob_scale", float(_settings["headBob"]) / 100.0)
	Engine.set_meta("tilt_on", bool(_settings["tilt"]))
	Engine.set_meta("sprint_fov_on", bool(_settings["sprintFov"]))
	Engine.set_meta("dip_on", bool(_settings["landDip"]))
	Engine.set_meta("fov", float(_settings["fov"]))
	Engine.set_meta("center_dot", bool(_settings["dot"]))
	get_tree().call_group("center_dot", "refresh")
	for n in get_tree().get_nodes_in_group("retro_pass"):
		n.call("set_user_enabled", bool(_settings["retro"]))

# ---- open / close ----

func open_title() -> void:
	_mode = "title"
	_drop_watch()
	_hold.let_go()
	get_tree().paused = true
	_show_root()
	_make_stair()
	_home()

func open_pause() -> void:
	_mode = "pause"
	_drop_watch()
	_show_root()
	var net := get_node("/root/Net")
	if not net.room_changed.is_connected(_stop_world):
		net.room_changed.connect(_stop_world)
	_stop_world()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_watch = Wristwatch.new()
	_watch.setup(_cfg["wristwatch"])
	_watch.wear(player, _root)
	_watch.tree_exiting.connect(_on_watch_lost.bind(_watch))
	_watch.raise(DisplayServer.get_name() == "headless")
	_home()

# Alone: everything waits. With friends: nobody waits, but our own keys do nothing until the arm is down. Also when the room
# opens or closes during the pause.
func _stop_world() -> void:
	if _mode != "pause":
		return
	var alone: bool = not get_node("/root/Net").online
	get_tree().paused = alone
	if alone:
		_hold.let_go()
	else:
		_hold.take(get_tree().get_first_node_in_group("player"))

func _drop_watch() -> void:
	if is_instance_valid(_watch) and not _watch.is_queued_for_deletion():
		var w := _watch
		_watch = null
		w.queue_free()
	_watch = null

# The place changed under a pause with friends (caught, or the raid ended): the arm went with the old player, so the pause ends.
func _on_watch_lost(w: Node3D) -> void:
	if w == _watch and _mode == "pause":
		_watch = null
		(func() -> void: if is_inside_tree() and _mode == "pause" and _watch == null: _close()).call_deferred()

func _show_root() -> void:
	if _root != null:
		_root.queue_free()
	get_tree().call_group("center_dot", "hide")  # no aiming dot over the menu
	get_tree().call_group("debug_hud", "hide")  # the debug line "WINDA, etap..." must not show over the menu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_stair = null
	_box = Control.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_box)

func _make_stair() -> void:
	_stair = TitleStairwell.new()
	_stair.setup(_cfg["stairwell"], (_cfg["buttons"] as Dictionary).duplicate(), _title_off(), GameData.load_data("credits")["CREDITS"])
	_stair.picked.connect(_on_thing)
	_root.add_child(_stair)
	_root.move_child(_stair, _box.get_index())  # under whatever else is on the screen

func _close() -> void:
	_mode = ""
	if _watch != null:  # the arm goes down by itself while you already walk
		if _watch.get_parent() is Camera3D and not _root.is_ancestor_of(_watch):
			_watch.lowered.connect(_watch.queue_free)
			_watch.lower()
		_watch = null
	_hold.let_go()
	if _root != null:
		_root.queue_free()
		_root = null
		_stair = null
	get_tree().paused = false
	get_tree().call_group("debug_hud", "show")
	get_tree().call_group("center_dot", "refresh")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # the game wants the mouse back

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	if (event as InputEventKey).physical_keycode != KEY_ESCAPE:
		return
	if _mode == "":
		var places := get_node_or_null("/root/Places")
		if places == null or not places.fading:
			open_pause()
	elif _in_sub:
		_back()
	elif _mode == "pause":
		_close()


# ---- screens ----

var _in_sub := false
var _under := false  # a part of the cabinet reached from the cabinet: one step back is the cabinet, not home

func _back() -> void:
	if _under:
		_settings_screen()
	else:
		_home()

func _clear() -> void:
	_in_sub = false
	_under = false
	_keys = null
	if _stair != null:
		_stair.set_active(false)
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)

func _home() -> void:
	_clear()
	if _mode == "title":
		_stair.walk_back()
		_stair.set_off(_title_off())
		_stair.set_active(true)
		return
	if _stair != null:  # the settings opened the stairwell over the paused game
		_stair.queue_free()
		_stair = null
	var gs := get_node("/root/GameState")
	var note := PauseNote.new()
	var b: Dictionary = _cfg["buttons"]
	note.setup(_watch, _cfg["wristwatch"]["page"], [
		{"id": "resume", "text": b["resume"], "call": _close},
		{"id": "settings", "text": b["settings"], "call": _settings_screen},
		{"id": "keys", "text": b["keys"], "call": _keys_screen},
		{"id": "toMenu", "text": b["toMenu"], "call": func() -> void:
			gs.save_game()
			open_title()},
	], func() -> float: return float(gs.state["minutes"]), func() -> bool: return not get_tree().paused, _cfg["texts"]["worldRuns"])
	_box.add_child(note)

# Things in the stairwell that can't be used now, and why (shown under the thing's name).
func _title_off() -> Dictionary:
	var gs := get_node("/root/GameState")
	var off := {}
	if gs.net_guest:   # a guest plays in the host's cellar: New game would wipe it (#567)
		off["newGame"] = String(_cfg["texts"]["guestNoNew"])
	elif not gs.has_save():
		off["continue"] = String(_cfg["texts"]["noSave"])
	return off

func _on_thing(id: String) -> void:
	match id:
		"newGame": _on_new()
		"continue": _on_continue()
		"friends": _friends_screen()
		"settings": _settings_screen()
		"comfort": _comfort_screen()
		"keys": _keys_screen()
		"back", "hangBack": _back()
		"confirmYes": _start_new()
		"credits": _credits_screen()
		"quit": get_tree().quit()
		_: if _lobby != null: _lobby.act(id)

# "Gra ze znajomymi" (#546): at the mailboxes (net_lobby.gd). From a pause you would stand in front of them at once.
func _friends_screen() -> void:
	if _lobby == null:
		_lobby = NetLobby.new(self)
	_lobby.open()

func _on_new() -> void:
	var gs := get_node("/root/GameState")
	if gs.net_guest:
		return
	if gs.has_save():
		_confirm_new()
	else:
		_start_new()

# The save would be wiped: the key comes off its hook and asks (#673). "hangBack" and "confirmYes" come back to _on_thing.
func _confirm_new() -> void:
	_clear()
	_in_sub = true
	var t: Dictionary = _cfg["texts"]
	_stair.open_key(t["confirmNew"], _cfg["buttons"]["confirmYes"], _cfg["buttons"]["hangBack"], {"confirmYes": t["confirmYesSays"], "hangBack": t["hangBackSays"]})

func _start_new() -> void:
	var gs := get_node("/root/GameState")
	if gs.net_guest:
		return   # never wipe the host's cellar from a guest's menu (net_state.gd would send "minus everything")
	DirAccess.remove_absolute(SAVE_PATH_ABS())
	gs.reset_state()
	_close()
	await get_node("/root/Places").go("cellar", "", true)

func SAVE_PATH_ABS() -> String:
	return "user://save.json"

func _on_continue() -> void:
	_close()  # Places already put the saved place on screen at launch

# The settings live in the fuse cabinet of the stairwell (#671), its comfort switches in the box under it (#672).
# From the pause menu you see the same cabinet at once.
func _settings_screen(page := "cabinet") -> void:
	var fresh := _to_cabinet(page != "cabinet")
	_stair.open_cabinet(_set_cfg, func(id: String) -> Variant: return _settings[id], _set_setting, _cfg["cabinet"].merged(_cfg["buttons"]), fresh, page)

func _comfort_screen() -> void:
	_settings_screen("comfort")

# Klawiszologia: the typed list of keys glued inside the cabinet's door (menu_keys.gd).
func _keys_screen() -> void:
	var fresh := _to_cabinet(true)
	_keys = MenuKeys.new()
	_keys.open(_stair, _cfg["texts"], _cfg["buttons"]["back"], fresh, func() -> void: _set_setting("keys", ControlsScript.overrides()))

# Leaves whatever was on screen for a part of the stairwell. True = there was no stairwell yet, so there is nowhere to walk from.
func _to_cabinet(part: bool) -> bool:
	var fresh := _stair == null
	var inside: bool = not fresh and _stair.screen.is_open()
	_clear()
	_in_sub = true
	_under = part and inside
	if fresh:
		_make_stair()
	return fresh

func _set_setting(key: String, v: Variant) -> void:
	_settings[key] = v
	_apply_settings()
	_save_settings()

# The papers on the stairwell's notice board (#673).
func _credits_screen() -> void:
	_clear()
	_in_sub = true
	_stair.open_board(_cfg["buttons"]["back"])
