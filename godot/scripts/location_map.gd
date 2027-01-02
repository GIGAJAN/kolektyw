# The travel map on the cellar wall: look at it, press E and you walk up to it (#680). Which places there are, which you can go to
# and what going does. Ported places travel (scripts/travel.gd), the rest are only pencilled in.
# The map itself: wall_map.gd; standing in front of it, torch and keys: wall_map_view.gd. Places: data/travel_places.json.
# Esc steps back from the wall. Placed by hand in cellar.tscn (and by bake_place.gd from place_setup.json "mapBoard").
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const TravelScript := preload("res://scripts/travel.gd")
const ScrapyardScript := preload("res://scripts/scrapyard_panel.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const VehicleLogic := preload("res://scripts/vehicle_logic.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")
const WorldClock := preload("res://scripts/world_clock.gd")
const WallMap := preload("res://scripts/wall_map.gd")
const WallMapView := preload("res://scripts/wall_map_view.gd")
const WallMapArt := preload("res://scripts/wall_map_art.gd")

@export var max_distance := 2.6
@export var look_cone_deg := 35.0

var _label: Label
var _map: WallMap
var _view: WallMapView
var _places: Array = []
var _selected := ""
var _open := false
var _busy := false
var _left_note := ""  # what did not fit on the vehicle you have just picked
var _seats_note := ""  # ...or why you could not pick it (#1291): goes away when the room changes
var _player: Node
var _scrapyard: Node  # the scrapyard screen, opened by a place with "screen": "scrapyard"

func _ready() -> void:
	_places = GameData.load_data("travel_places")["places"] as Array
	var old := get_parent().get_node_or_null("Look/wall_map") as Node3D  # the flat board baked into the room from the JS game
	if old != null:
		old.visible = false
	_map = WallMap.new()
	add_child(_map)
	_view = WallMapView.new()
	add_child(_view)
	_view.focus_changed.connect(_show)
	_view.picked.connect(func(id: String) -> void:
		_selected = id
		_on_go())
	_view.left.connect(_give_back)
	_build_prompt()
	var net := get_node_or_null("/root/Net")
	if net != null:
		net.state_sync.left_behind.connect(_on_left_behind)
		net.state_sync.changed.connect(_rewrite)  # a friend took another vehicle while you look at the map
		net.room_changed.connect(_on_room_changed)  # somebody came or went: the seats count anew
	_refresh_marks.call_deferred()  # the scene we stand in is known only after this frame

# --- prompt ---

func _build_prompt() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	_label = Label.new()
	_label.text = "[%s]  Mapa wypraw" % ControlsScript.label("interact")
	_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 22)
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = -140.0
	_label.visible = false
	hud.add_child(_label)

# --- the places ---

func _current_id() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() if scene != null else ""

func _place(id: String) -> Dictionary:
	for p: Dictionary in _places:
		if String(p["id"]) == id:
			return p
	return {}

# "here", "open" (you can go), "shut" (not now), "soon" (not in the game yet): wall_map_marks.gd draws each its own way.
func state_of(p: Dictionary) -> String:
	if String(p.get("screen", "")) != "":
		return "open"
	if p["scene"] == null:
		return "soon"
	if String(p["id"]) == _current_id():
		return "here"
	return "open" if _block(p) == "" else "shut"

func can_go(id: String) -> bool:
	return not _place(id).is_empty() and state_of(_place(id)) == "open"

func _block(p: Dictionary) -> String:
	var why := _vehicle_block(p)
	return why if why != "" else _night_block(p)

# The vehicle you ride can't get there: "" or the reason (port of mapAccess.js accessOf).
# A raid is driven by the whole crew of the room, so it must also have a seat for each (#1291).
func _vehicle_block(p: Dictionary) -> String:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return ""
	var acc := VehicleLogic.access_of(gs, p)
	if bool(acc["locked"]):
		return "za daleko dla twojego pojazdu (wymaga: %s)" % acc["need"]
	return VehicleLogic.seats_block(VehicleLogic.current_id(gs), _crew()) if bool(p.get("raid", false)) else ""

func _crew() -> int:
	return VehicleLogic.crew(get_node_or_null("/root/Net"))

# Night-only places: "" or the reason you can't go now, judged at arrival time (#431). The depot waits instead (#816).
func _night_block(p: Dictionary) -> String:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not NightGate.has_rule(String(p["id"])):
		return ""
	return NightGate.trip_block(String(p["id"]), gs, TravelScript.minutes_for(p, gs))

# Time moves between visits: the owner writes the map anew each time you come up to it.
func _refresh_marks() -> void:
	var marks: Array = []
	for p: Dictionary in _places:
		marks.append({"id": String(p["id"]), "name": String(p["name"]), "at": WallMapArt.at(Vector2(p["pin"][0], p["pin"][1])), "state": state_of(p)})
	_map.show_marks(marks)

# --- in front of the map ---

func _select(id: String) -> void:
	if _view.is_open():
		_view.screen.focus(id)

# What the torch has found, in words.
func _show(id: String) -> void:
	if id != _selected:
		_left_note = ""
	_selected = id
	var gs := get_node_or_null("/root/GameState")
	var foot := (WorldClock.time_text(float(gs.state["minutes"])) + "    ") if gs != null else ""
	var p := _place(id)
	if p.is_empty():
		_view.caption.write("", ("Poświeć na miejsce, żeby przypomnieć sobie, co tam jest." if _left_note == "" else _left_note) + _vehicle_line(gs, p), foot + "Esc: odejdź od mapy")
		return
	var lines := (String(p["blurb"]) if _left_note == "" else _left_note) + "\n"  # in its place: one more line would cover the lowest pin
	match state_of(p):
		"soon": lines += "Jeszcze niedostępne: to miejsce nie jest gotowe w tej wersji."
		"here": lines += "Jesteś tutaj."
		"shut": lines += "Dojazd: %d min. Zamknięte: %s." % [TravelScript.minutes_for(p, gs), _block(p)]
		_:
			lines += "Bez dojazdu: otwiera ekran skupu." if String(p.get("screen", "")) != "" else "Dojazd: %d min." % TravelScript.minutes_for(p, gs) + (" Powrót: %d min." % TravelScript.minutes_for(p, gs) if bool(p.get("raid", false)) else "")
			var wait := NightGate.wait_text(String(p["id"]), gs, TravelScript.minutes_for(p, gs)) if gs != null else ""
			if wait != "":
				lines += " " + wait
	if p["scene"] != null and state_of(p) != "here":
		lines += _vehicle_line(gs, p)
	_view.caption.write(String(p["name"]), lines, foot + ("Kliknij albo Enter: jedź    " if can_go(id) else "") + "Esc: odejdź od mapy")

# What you can drive there: the minutes, the load and the seats of each vehicle you own (#1210, #1291). With one vehicle
# there is nothing to choose: alone no line, in company who rides how.
func _vehicle_line(gs: Node, p: Dictionary) -> String:
	if gs == null:
		return ""
	var riders := _crew()
	if VehicleLogic.owned(gs).size() < 2:
		var only := VehicleLogic.current_id(gs)
		return "" if riders <= 1 else "\nJedziecie: %s, %s." % [VehicleLogic.vehicles()[only]["name"], VehicleLogic.seats_text(only, riders)]
	var out := ""
	var n := 0
	for id: String in VehicleLogic.owned(gs):
		n += 1
		var way := "" if p.is_empty() else "%d min, " % TravelScript.minutes_for(p, gs, id)
		out += "\n%s %s: %s%d kg, %s%s" % ["[%d]" % n, VehicleLogic.vehicles()[id]["name"], way, int(gs.bag_capacity(id)), VehicleLogic.seats_text(id, riders), "  < jedziesz tym" if id == VehicleLogic.current_id(gs) else ""]
	return out

# 1, 2, 3 at the map: the n-th vehicle you own. In a room it is everybody's (net_state.gd), as in the garage.
func _take_vehicle(n: int) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or n > VehicleLogic.owned(gs).size() or VehicleLogic.owned(gs).size() < 2:
		return
	var id: String = VehicleLogic.owned(gs)[n - 1]
	if id == VehicleLogic.current_id(gs):
		return
	_seats_note = VehicleLogic.seats_note(id, _crew())
	if _seats_note != "":
		_left_note = _seats_note  # not taken: the crew would not fit (#1291)
		_rewrite()
		return
	_left_note = VehicleLogic.select(gs, id)
	gs.save_game()
	_rewrite()

func _on_room_changed() -> void:
	if _left_note == _seats_note:
		_left_note = ""  # it named the old number of riders
	_rewrite()

# A friend took a smaller vehicle and part of my bag went home: on the map, or as a note when I am elsewhere on the plots.
func _on_left_behind(text: String) -> void:
	if _open and _view.is_open():
		_left_note = text
		_rewrite()
		return
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.show_note(text, 4.0)

func _rewrite() -> void:
	if not _open or not is_inside_tree() or not _view.is_open():  # quitting in a room: it closes after the map has left the tree
		return
	_refresh_marks()  # another vehicle reaches other places
	_show(_selected)

func _on_go() -> void:
	if _busy or not can_go(_selected):
		return
	var p := _place(_selected)
	if String(p.get("screen", "")) == "scrapyard":
		_open_scrapyard()
		return
	var net := get_node_or_null("/root/Net")
	if net != null and net.online and bool(p.get("raid", false)):
		_close(true)  # online a raid needs everybody's yes: the host runs a vote (net_raid.gd)
		net.raid.propose(String(p["id"]))
		return
	_busy = true
	TravelScript.go(self, p)

# The scrapyard is a screen, not a place: you are back from the map and the screen opens (Esc there returns to the cellar).
func _open_scrapyard() -> void:
	_close(true)
	if _scrapyard == null:
		_scrapyard = ScrapyardScript.new()
		_scrapyard.name = "Scrapyard"
		add_child(_scrapyard)
	_scrapyard.open()

# --- opening / closing ---

func can_use() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to_board := global_position - cam.global_position
	if to_board.length() > max_distance:
		return false
	return (-cam.global_transform.basis.z).angle_to(to_board) <= deg_to_rad(look_cone_deg)

func _process(_delta: float) -> void:
	_label.visible = not _open and not _busy and not _view.is_open() and can_use()
	_label.text = "[%s]  Mapa wypraw" % ControlsScript.label("interact")

func open(instant := false) -> void:
	if _open or _view.is_open():
		return
	_open = true
	_left_note = ""
	_label.visible = false
	_player = get_parent().get_node_or_null("Player")
	if _player != null:  # no walking or looking meanwhile, and a click must not grab the mouse back
		_player.set_process_input(false)
		_player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_marks()
	_view.enter(_player as Node3D, _map.controls(), instant)

func _close(instant := false) -> void:
	if not _open or _busy:
		return
	_open = false
	_view.leave(instant)

# Your eyes are back in your head: you can walk again.
func _give_back() -> void:
	if _player != null:
		_player.set_process_input(true)
		_player.set_physics_process(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if OS.is_debug_build() and not _open and k.physical_keycode == KEY_F10:  # debug: the garage until the phone's "Garaż" call opens it
		GaragePanel.open_in(get_parent())
		return
	if _open and k.physical_keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
	elif _open and not _busy and _view.is_open() and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
		_take_vehicle(k.physical_keycode - KEY_0)
		get_viewport().set_input_as_handled()
	elif not _open and not _busy and not _view.is_open() and k.is_action_pressed("interact") and can_use():
		open()
		get_viewport().set_input_as_handled()
