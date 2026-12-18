# Joint raids (#550), a child of the Net autoload ("Net/NetRaid"; RPCs need the same path on every peer).
# Online, nobody drives off alone:
#   1. Departure: a player picks a raid place on the cellar map -> propose(). The HOST owns the vote, one at a time:
#      the proposer counts as yes, everybody else answers T / N on a paper panel; all yes = everybody travels at once
#      (the same trip card and world-clock minutes as offline, travel.gd), any N, a player leaving or 30 s of silence
#      (net.json VOTE.timeoutSeconds) = cancelled.
#   2. During the raid each player ends alone (raid_run.gd: car, time up, caught) and is paid / punished at that moment
#      as offline. finish() then either lets the caller go home (offline, or everyone else is done: no waiting
#      screen flash) or puts the player on the waiting screen and takes his body out of the raid (his figure
#      disappears for the others: place id "waiting").
#   3. The host tracks who is done (a player who disconnects counts as done). When all are done everybody goes to the
#      cellar together, and each sees his own pending note there.
# Offline (Net.online false) none of this runs and the game is exactly as before.
# Messages go guest -> host -> everybody, never guest to guest. Tests replace trip_fn / home_fn so no scene is loaded.
class_name NetRaid
extends Node

const GameData := preload("res://scripts/game_data.gd")
const MenuArt := preload("res://scripts/menu_art.gd")
const HudTape := preload("res://scripts/hud_tape.gd")
const Travel := preload("res://scripts/travel.gd")
const VOTE_LAYER := 47   # over the HUD, under the menu (50)
const WAIT_LAYER := 49   # a full dark screen, still under the menu so Esc works

var timeout := 30.0
var trip_fn: Callable      # (place: Dictionary) -> start the trip; default: travel.gd on the current scene
var home_fn: Callable      # () -> everybody back to the cellar; default: Places.go("cellar")

var raid_place := ""       # the joint raid I am part of ("" = none)
var raid_states := {}      # id -> "inside" | "clean" | "time" | "caught" | "gone" (copy of the host's list)
var waiting := false       # on the waiting screen: out of the raid, in no place
var vote_open := false     # a vote panel is on screen (or would be)
var vote_place := ""
var vote_proposer := 0
var vote_yes: Array = []   # ids that said yes (the proposer from the start)
var last_message := ""     # the latest line shown as a note (tests read it)

var _net: Node
var _vote := {}            # host only: {place, proposer, yes, left}
var _raid := {}            # host only: {place, states}
var _answered := false
var _vote_left := 0.0
var _vote_layer: CanvasLayer
var _vote_panel: Control
var _vote_label: Label
var _wait_layer: CanvasLayer
var _wait_label: Label
var _wait_sheet: TextureRect
var _wait_since := 0.0     # ticks (ms) when I went to wait
var _wait_remaining := 0.0 # my raid clock then (the friends' clocks started with mine)
var _refresh := 0.0

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	timeout = float(GameData.load_data("net").get("VOTE", {}).get("timeoutSeconds", 30))
	trip_fn = _default_trip
	home_fn = _default_home
	net.player_left.connect(_on_player_left)
	net.left_room.connect(func(_r): _reset())

# ---- places ----

static func place_info(place_id: String) -> Dictionary:
	for p in (GameData.load_data("travel_places")["places"] as Array):
		if String(p["id"]) == place_id:
			return p
	return {}

static func is_raid_place(place_id: String) -> bool:
	return bool(place_info(place_id).get("raid", false))

func _name_of(id: int) -> String:
	return String(_net.players[id]["name"]) if _net.players.has(id) else "?"

# ---- 1. the vote ----

## Asks the host to start a vote to drive to a raid place. True when the request was sent or started.
func propose(place_id: String) -> bool:
	if not _net.online or not is_raid_place(place_id):
		return false
	if _net.is_host:
		_server_propose(1, place_id)
	else:
		_propose.rpc_id(1, place_id)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _propose(place_id: String) -> void:
	if _net.is_host:
		_server_propose(multiplayer.get_remote_sender_id(), place_id)

func _server_propose(id: int, place_id: String) -> void:
	if not _net.players.has(id) or not is_raid_place(place_id):
		return
	if not _vote.is_empty():
		_tell(id, "voteBusy")
		return
	if not _raid.is_empty():
		_tell(id, "raidBusy")
		return
	_vote = {"place": place_id, "proposer": id, "yes": [id], "left": timeout}
	_vote_start.rpc(place_id, id, timeout)
	_check_vote()

# A one-line answer to one player (the host shows his own at once).
func _tell(id: int, key: String, arg := "") -> void:
	if id == 1:
		_note(key, arg)
	else:
		_note_rpc.rpc_id(id, key, arg)

@rpc("authority", "call_remote", "reliable")
func _note_rpc(key: String, arg: String) -> void:
	_note(key, arg)

func _note(key: String, arg := "") -> void:
	var t: String = _net.text(key)
	if arg != "":
		t = t % arg
	last_message = t
	var places := get_node_or_null("/root/Places")
	if places != null and places.has_method("show_note") and DisplayServer.get_name() != "headless":
		places.show_note(t, 4.0)

@rpc("authority", "call_local", "reliable")
func _vote_start(place_id: String, proposer: int, seconds: float) -> void:
	vote_open = true
	vote_place = place_id
	vote_proposer = proposer
	vote_yes = [proposer]
	_vote_left = seconds
	_answered = proposer == _net.my_id()   # the proposer already said yes by asking
	_build_vote_panel()
	_refresh_vote()

## My own answer to the open vote (T = true, N = false).
func answer(yes: bool) -> void:
	if not vote_open or _answered:
		return
	_answered = true
	if _net.is_host:
		_server_answer(1, yes)
	else:
		_answer.rpc_id(1, yes)
	_refresh_vote()

@rpc("any_peer", "call_remote", "reliable")
func _answer(yes: bool) -> void:
	if _net.is_host:
		_server_answer(multiplayer.get_remote_sender_id(), yes)

func _server_answer(id: int, yes: bool) -> void:
	if _vote.is_empty() or not _net.players.has(id) or (_vote["yes"] as Array).has(id):
		return
	if not yes:
		_vote_end.rpc("voteSaidNo", _name_of(id))
		_vote = {}
		return
	(_vote["yes"] as Array).append(id)
	_vote_sync.rpc(_vote["yes"])
	_check_vote()

@rpc("authority", "call_local", "reliable")
func _vote_sync(yes: Array) -> void:
	vote_yes = yes.duplicate()
	_refresh_vote()

# Everybody in the room has said yes: go, all together.
func _check_vote() -> void:
	if _vote.is_empty():
		return
	for id in _net.players:
		if not (_vote["yes"] as Array).has(id):
			return
	var place: String = _vote["place"]
	_vote = {}
	var states := {}
	for id in _net.players:
		states[id] = "inside"
	_raid = {"place": place, "states": states}
	_go.rpc(place, states)

@rpc("authority", "call_local", "reliable")
func _go(place_id: String, states: Dictionary) -> void:
	_close_vote()
	raid_place = place_id
	raid_states = states.duplicate()
	waiting = false
	trip_fn.call(place_info(place_id))

@rpc("authority", "call_local", "reliable")
func _vote_end(key: String, arg: String) -> void:
	_close_vote()
	_note(key, arg)

func _close_vote() -> void:
	vote_open = false
	if _vote_layer != null:
		_vote_layer.queue_free()
		_vote_layer = null

func _on_player_left(id: int) -> void:
	if not _net.is_host:
		return
	if not _vote.is_empty():
		if int(_vote["proposer"]) == id:
			_vote = {}
			_vote_end.rpc("voteGone", "")
		else:
			(_vote["yes"] as Array).erase(id)
			_vote_sync.rpc(_vote["yes"])
			_check_vote()   # the one who left was the only one still thinking
	if not _raid.is_empty() and (_raid["states"] as Dictionary).has(id) and _raid["states"][id] == "inside":
		_raid["states"][id] = "gone"   # a player who disconnects counts as finished
		_raid_sync.rpc(_raid["place"], _raid["states"])
		_check_raid_done()

func _process(delta: float) -> void:
	if _net == null or not _net.online:
		return
	if not _vote.is_empty():
		_vote["left"] = float(_vote["left"]) - delta
		if float(_vote["left"]) <= 0.0:
			_vote = {}
			_vote_end.rpc("voteTimeout", "")
	if vote_open:
		_vote_left -= delta
		_refresh += delta
		if _refresh >= 0.25:
			_refresh = 0.0
			_refresh_vote()
	elif waiting:
		_refresh += delta
		if _refresh >= 0.5:
			_refresh = 0.0
			_refresh_wait()

func _input(event: InputEvent) -> void:
	if not vote_open or _answered or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_T:
		answer(true)
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_N:
		answer(false)
		get_viewport().set_input_as_handled()

# ---- 2. the end of my raid ----

## Called by raid_run.gd when MY raid ends ("clean", "time" or "caught"). True = the waiting screen took over: the
## caller must not go home. False = go home as usual (offline, not a joint raid, or I was the last one).
func finish(outcome: String, remaining: float) -> bool:
	if _net == null or not _net.online or raid_place == "":
		return false
	var me: int = _net.my_id()
	raid_states[me] = outcome
	if _net.is_host:
		_server_finished(1, outcome)
	else:
		_finished.rpc_id(1, outcome)
	for id in raid_states:
		if id != me and raid_states[id] == "inside" and _net.players.has(id):
			_enter_waiting(remaining)
			return true
	raid_place = ""   # everybody else is done: straight home, no waiting screen
	return false

@rpc("any_peer", "call_remote", "reliable")
func _finished(outcome: String) -> void:
	if _net.is_host:
		_server_finished(multiplayer.get_remote_sender_id(), outcome)

func _server_finished(id: int, outcome: String) -> void:
	if _raid.is_empty() or not (_raid["states"] as Dictionary).has(id) or _raid["states"][id] != "inside":
		return
	_raid["states"][id] = outcome
	_raid_sync.rpc(_raid["place"], _raid["states"])
	_check_raid_done()

@rpc("authority", "call_local", "reliable")
func _raid_sync(place_id: String, states: Dictionary) -> void:
	raid_place = place_id
	raid_states = states.duplicate()
	if waiting:
		_refresh_wait()

func _check_raid_done() -> void:
	for id in _raid["states"]:
		if _raid["states"][id] == "inside":
			return
	_raid = {}
	_all_home.rpc()

@rpc("authority", "call_local", "reliable")
func _all_home() -> void:
	var was_waiting := waiting
	raid_place = ""
	raid_states = {}
	_hide_wait()
	if was_waiting:
		home_fn.call()

func _reset() -> void:
	var was_waiting := waiting
	_vote = {}
	_raid = {}
	raid_place = ""
	raid_states = {}
	_close_vote()
	_hide_wait()
	if was_waiting:
		home_fn.call()   # the room is gone: nobody is left to wait for

func _default_trip(place: Dictionary) -> void:
	var scene := get_tree().current_scene
	if scene != null and not place.is_empty():
		Travel.go(scene, place)

func _default_home() -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.go("cellar")

# ---- looks: the vote panel and the waiting screen ----

func _font() -> Font:
	var menu := get_node_or_null("/root/Menu")
	if menu != null and menu.get("_font") != null:
		return menu.get("_font")
	return HudTape.marker_font()

func _label(parent: Control, text: String, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	# No wrapping: the lines are short and set by us, so the sheet can be cut to the exact text size (_fit).
	parent.add_child(l)
	return l

# A torn sheet of paper (menu_art.gd) with the question on it, pinned top left under the room badge.
func _build_vote_panel() -> void:
	if _vote_layer != null:
		_vote_layer.queue_free()
	_vote_layer = CanvasLayer.new()
	_vote_layer.layer = VOTE_LAYER
	add_child(_vote_layer)
	_vote_panel = TextureRect.new()
	_vote_panel.position = Vector2(24, 56)
	_vote_panel.rotation = deg_to_rad(-1.2)
	_vote_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vote_layer.add_child(_vote_panel)
	var box := VBoxContainer.new()
	box.position = Vector2(34, 26)
	box.add_theme_constant_override("separation", 4)
	_vote_panel.add_child(box)
	_vote_label = _label(box, "", 20, Palette.PANEL_DARK)

# The sheet is cut to the text: its torn texture is made for the label's size (rounded up so the cache stays small).
func _fit(sheet: TextureRect, label: Label, size_px: int, pad: Vector2, rnd_seed: int) -> void:
	var text_size := _font().get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)   # exact now, a Label's own minimum size lags a frame
	var need := text_size + Vector2(0.0, float(label.text.count("\n") + 1) * 6.0) + pad * 2.0
	var w := int(ceil(need.x / 20.0)) * 20   # screen pixels, rounded up
	var h := int(ceil(need.y / 20.0)) * 20
	var tex: ImageTexture = MenuArt.scrap("paper", w, h, rnd_seed)["tex"]
	sheet.texture = tex
	sheet.size = tex.get_size()
	sheet.pivot_offset = tex.get_size() * 0.5

func _refresh_vote() -> void:
	if _vote_label == null or not vote_open:
		return
	var info := place_info(vote_place)
	var lines: Array[String] = []
	lines.append(_net.text("voteAsk") % [_name_of(vote_proposer), String(info.get("name", vote_place))])
	lines.append(_net.text("voteWaiting") if _answered else _net.text("voteQuestion") + "   " + _net.text("voteKeys"))
	for id in _net.players:
		lines.append("  %s: %s" % [_name_of(id), _net.text("voteYes") if vote_yes.has(id) else _net.text("voteMaybe")])
	lines.append(_net.text("voteSeconds") % maxi(0, ceili(_vote_left)))
	_vote_label.text = "\n".join(lines)
	_fit(_vote_panel as TextureRect, _vote_label, 20, Vector2(34, 26), 77)

func _enter_waiting(remaining: float) -> void:
	waiting = true
	_wait_since = Time.get_ticks_msec() / 1000.0
	_wait_remaining = remaining
	# Out of the raid: no walking, and far away, so guards and friends no longer see this body.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.set_physics_process(false)
		player.set_process_input(false)
		player.global_position = Vector3(0.0, -400.0, 0.0)
	_wait_layer = CanvasLayer.new()
	_wait_layer.layer = WAIT_LAYER
	add_child(_wait_layer)
	var dark := ColorRect.new()
	dark.color = Palette.PANEL_DARK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wait_layer.add_child(dark)
	var title := HudTape.make(26, 9, null, "center", -0.02)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 70.0
	title.offset_bottom = 70.0
	_wait_layer.add_child(title)
	HudTape.set_text(title, _net.text("waitTitle"), Palette.FOG_CELLAR)
	var sheet := TextureRect.new()
	sheet.rotation = deg_to_rad(0.8)
	_wait_layer.add_child(sheet)
	_wait_sheet = sheet
	var box := VBoxContainer.new()
	box.position = Vector2(44, 34)
	box.add_theme_constant_override("separation", 6)
	sheet.add_child(box)
	_wait_label = _label(box, "", 22, Palette.PANEL_DARK)
	_refresh_wait()

func _refresh_wait() -> void:
	if _wait_label == null:
		return
	var left := maxf(0.0, _wait_remaining - (Time.get_ticks_msec() / 1000.0 - _wait_since))
	var lines: Array[String] = []
	for id in raid_states:
		if id == _net.my_id() or not _net.players.has(id):
			continue
		var status: String
		match String(raid_states[id]):
			"inside":
				status = _net.text("waitInside") % _clock(left)
			"clean":
				status = _net.text("waitClean")
			"caught":
				status = _net.text("waitCaught")
			"gone":
				status = _net.text("waitGone")
			_:
				status = _net.text("waitTime")
		lines.append("%s: %s" % [_name_of(id), status])
	lines.append("")
	lines.append(_net.text("waitHome"))
	_wait_label.text = "\n".join(lines)
	_fit(_wait_sheet, _wait_label, 22, Vector2(44, 34), 78)
	var view := get_viewport().get_visible_rect().size
	_wait_sheet.position = view * 0.5 - _wait_sheet.size * 0.5 + Vector2(0.0, 20.0)

# "3:12" like the raid clock (raid_run.gd clock_text without loading that script).
static func _clock(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]

func _hide_wait() -> void:
	waiting = false
	if _wait_layer != null:
		_wait_layer.queue_free()
		_wait_layer = null
	_wait_label = null
