# Title screen, pause and settings (look rules: docs/MOODBOARD.md "Menus"). Autoload "Menu"; words and numbers in data/menu.json.
# The title screen itself is a place, not a list: a night stairwell whose things are the options (title_stairwell.gd, #655);
# the settings are inside its fuse cabinet (#671, #672), the credits on its notice board, "new game?" is asked with the cellar key
# (#673), friends are at its mailboxes (#674). Esc during play is the pause: you raise your arm and look at your watch, the choices
# stand round it (pause_watch.gd, #675). Alone the game stands still; with friends in the room their world goes on, so only you do.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const TitleStairwell := preload("res://scripts/title_stairwell.gd")
const PauseWatch := preload("res://scripts/pause_watch.gd")
const NetLobby := preload("res://scripts/net_lobby.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const SETTINGS_PATH := "user://settings.json"
# Bumped when a setting's numbers change their meaning: an older file's values for RETUNED keys go back to the default, once.
# 2 (#824): the mouse turned 3.6x too fast, so every saved sensitivity was fighting that base; the field of view was 107 degrees
# wide and the dial had another range.
const SETTINGS_VERSION := 2
const RETUNED := ["mouse", "fov"]

var _cfg: Dictionary
var _set_cfg: Dictionary
var _root: Control
var _mode := ""  # "", "title", "pause"
var _settings := {}
var _watch: PauseWatch  # the raised arm, only in pause mode
var _still: Node     # the player who must not move while the world goes on
var _deaf: Array = []   # [node, had _input, had _unhandled_input, had _unhandled_key_input]: his place, while he must not hear keys
var _friends := false   # was a room open when the pause last looked
var _lobby: RefCounted  # net_lobby.gd: what stands on the mailboxes, made on first use
var _stair: Control  # the title's stairwell (#655), only in title mode
var _keys: RefCounted  # menu_keys.gd: the list of keys inside the cabinet's door, while you read it

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS  # must keep working while the game is paused
	var d := GameData.load_data("menu")
	_cfg = d["MENU"] as Dictionary
	_set_cfg = d["SETTINGS"] as Dictionary
	_load_settings()
	ControlsScript.register(_settings["keys"] as Dictionary)  # all game keys live in the InputMap
	_apply_settings()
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
		"fullscreen": bool(_set_cfg["fullscreen"]["def"]),
		"keys": {},  # own key choices: action id -> physical keycode (only those that differ from the defaults)
	}
	if FileAccess.file_exists(SETTINGS_PATH):
		var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if p is Dictionary:
			var old := int(p.get("version", 1)) < SETTINGS_VERSION
			for k in _settings.keys():
				if p.has(k) and typeof(p[k]) == typeof(_settings[k]) and not (old and k in RETUNED):
					_settings[k] = p[k]

func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_settings.merged({"version": SETTINGS_VERSION})))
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
	_apply_window(bool(_settings["fullscreen"]))
	for n in get_tree().get_nodes_in_group("retro_pass"):
		n.call("set_user_enabled", bool(_settings["retro"]))

# Exclusive fullscreen: on Windows it skips the desktop compositor, so the mouse and picture lag the least.
func _apply_window(full: bool) -> void:
	var mode := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED
	Engine.set_meta("window_mode", mode)
	# Tests and tools (headless, or started with a script: screenshots, measurements) keep their own window.
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless" or "-s" in args or "--script" in args:
		return
	var now := DisplayServer.window_get_mode()
	var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if full != is_full:  # a maximised window stays maximised
		DisplayServer.window_set_mode(mode)

# ---- open / close ----

func open_title() -> void:
	_mode = "title"
	_show_root(true)
	_home()

func open_pause() -> void:
	_mode = "pause"
	_show_root(false)
	_home()

func _show_root(title: bool) -> void:
	if _root != null:
		_root.queue_free()
	_watch = null
	_hold_world()
	get_tree().call_group("center_dot", "hide")  # no aiming dot over the menu
	get_tree().call_group("debug_hud", "hide")  # the debug line "WINDA, etap..." must not show over the menu
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if title or DisplayServer.get_name() == "headless" else Input.MOUSE_MODE_HIDDEN  # the pause has a pointer of its own
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_stair = null
	if title:
		_make_stair()
	else:
		_watch = PauseWatch.new()
		_watch.setup(["resume", "settings", "keys", "toMenu"].map(func(id: String) -> Dictionary: return {"id": id, "text": _cfg["buttons"][id]}), _cfg["texts"]["worldRuns"])
		_watch.picked.connect(_on_pause)
		_root.add_child(_watch)
		_watch.world_goes_on(_friends)

func _make_stair() -> void:
	_stair = TitleStairwell.new()
	var view: Dictionary = _cfg["stairwell"]
	if _cfg["titleView"] == "gate":  # sample (#1049): the same things at the gate of the allotments
		view = view.merged(_cfg["gate"], true)
	_stair.setup(view, (_cfg["buttons"] as Dictionary).duplicate(), _title_off(), GameData.load_data("credits")["CREDITS"])
	_stair.picked.connect(_on_thing)
	_root.add_child(_stair)

# ---- the world while the menu is open ----

func _room_open() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.online

# The title and a pause alone stop the game. In a pause with a room open it goes on, and only our own player stands still.
func _hold_world() -> void:
	_friends = _room_open()
	var goes_on := _mode == "pause" and _friends
	get_tree().paused = _mode != "" and not goes_on
	_hold_player(goes_on)
	if _watch != null:
		_watch.world_goes_on(goes_on)

# Muted keys stop what asks "is it pressed"; whatever listens in his place (arms, bag, map, stations) is deafened, clicks too.
func _hold_player(on: bool) -> void:
	ControlsScript.mute(on)
	for d: Array in _deaf:
		if is_instance_valid(d[0]):
			d[0].set_process_input(d[1])
			d[0].set_process_unhandled_input(d[2])
			d[0].set_process_unhandled_key_input(d[3])
	_deaf = []
	_still = get_tree().get_first_node_in_group("player") if on else null
	if _still == null:
		return
	var place := _still
	while place.get_parent() != get_tree().root:
		place = place.get_parent()
	for n: Node in [place] + place.find_children("*", "", true, false):
		if n.is_processing_input() or n.is_processing_unhandled_input() or n.is_processing_unhandled_key_input():
			_deaf.append([n, n.is_processing_input(), n.is_processing_unhandled_input(), n.is_processing_unhandled_key_input()])
			n.set_process_input(false)
			n.set_process_unhandled_input(false)
			n.set_process_unhandled_key_input(false)

func _process(_delta: float) -> void:
	if _mode != "pause":
		return
	if _room_open() != _friends:  # somebody came in or left
		_hold_world()
	elif _friends and _still != get_tree().get_first_node_in_group("player"):  # the host took us to another place
		_hold_player(true)
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _close() -> void:
	_mode = ""
	if _root != null:
		_root.queue_free()
		_root = null
		_stair = null
		_watch = null
	_hold_world()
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
	_watch.put_away(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

# What stands round the watch.
func _on_pause(id: String) -> void:
	match id:
		"resume": _close()
		"settings": _settings_screen()
		"keys": _keys_screen()
		"toMenu":
			get_node("/root/GameState").save_game()
			open_title()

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
	var places := get_node("/root/Places")
	# A way home may stand half done (the title was opened over it): go_home() would do nothing while it lasts, so let it end
	# first, without its note from the old game (#1208). A loading screen a room may dismiss is go()'s own business.
	places.pending_note = ""
	while places.fading and not places.loading.can_dismiss():
		await get_tree().process_frame
	await places.go_home()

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
		_watch.put_away(true)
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
