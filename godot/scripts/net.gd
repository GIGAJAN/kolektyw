# Multiplayer connection, autoload "Net" (#546, plan: docs/GODOT_MULTIPLAYER.md, stage M1).
# One player hosts a room (server = player 1), up to NET.maxPlayers join by address. Offline the game is
# untouched: `online` is false and nothing here runs.
#
#   Net.host(name) / Net.join("1.2.3.4[:port]", name) / Net.leave()
#   Net.online, Net.is_host, Net.players  { id: { "name": String, "colour_idx": int } }
#   signals: player_joined(id, info), player_left(id), room_changed, address_changed, left_room(reason),
#            pose_received(id, place, pos, yaw, crouch)
#
# ONLY this file touches ENetMultiplayerPeer, so the pipe can be swapped later (WebRTC / Steam: plan section 3).
# It talks through `multiplayer` of its own node, so a test can run a host and a guest in one process
# (SceneTree.set_multiplayer with a separate root path for each).
# Two ways to host (docs/GODOT_MULTIPLAYER.md, "Tryby gospodarza"):
#   A) host with a head: the host is a player (id 1), has a figure and counts toward NET.maxPlayers;
#   B) dedicated server, started `Godot --headless -- --server [--port N]`: id 1 is NOT a player (not in `players`,
#      no figure, not counted), no menu, no local player, no place loaded; it only relays and logs to stdout.
# Either way guests talk only to id 1 and the host relays: there are no guest-to-guest messages.
# The host opens the router port with UPnP on a worker thread; when that fails the lobby tells the player
# in plain words to use Radmin VPN and shows the Radmin address. UPnP is skipped when headless.
extends Node

signal player_joined(id: int, info: Dictionary)
signal player_left(id: int)
signal room_changed
signal address_changed
signal left_room(reason: String)
signal pose_received(id: int, place: String, pos: Vector3, yaw: float, crouch: bool)

const GameData := preload("res://scripts/game_data.gd")
const CONFIG_PATH := "user://net.cfg"

var online := false
var is_host := false
var players := {}        # id -> { "name": String, "colour_idx": int }
var local_name := ""
var last_address := ""
var status := ""         # key of NET texts: what the lobby says now ("", "joining", "joined", "failed", "full", ...)
var upnp_state := ""     # "", "wait", "ok", "fail" (host only)
var upnp_address := ""   # "ip:port" the friends can use when UPnP worked
var skip_upnp := false   # tests set this; headless skips it too
var dedicated := false   # mode B: this process is a server only, not a player
var port := 0            # the UDP port we host on (NET.port unless --port says otherwise)

var _cfg: Dictionary
var _texts: Dictionary
var _peer: ENetMultiplayerPeer
var _pending := {}       # host: id -> colour_idx, connected but no hello yet (the slot is reserved)
var _my_id := 0
var _joining := 0.0      # seconds left to connect (0 = not joining)
var _refused := ""       # reason the host gave before closing the door on us
var _upnp: UPNP
var _upnp_gen := 0       # which hosting session a UPnP result belongs to
var _upnp_mapped := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the menu pauses the game, the network must go on
	_cfg = GameData.load_data("net")["NET"] as Dictionary
	_texts = GameData.load_data("net")["TEXTS"] as Dictionary
	port = int(_cfg["port"])
	_load_config()
	if local_name == "":
		local_name = String(_texts["nameDefault"])
	var view := preload("res://scripts/net_avatars.gd").new()   # friends' figures and the room badge
	view.name = "NetView"
	add_child(view)
	view.setup(self)
	var args := _server_args()
	if args.has("server"):
		_start_dedicated(int(args.get("port", port)))

## --server and --port N / --port=N after the `--` on the command line.
func _server_args() -> Dictionary:
	var out := {}
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		var s := String(a[i])
		if s == "--server":
			out["server"] = true
		elif s == "--port" and i + 1 < a.size():
			out["port"] = int(a[i + 1])
		elif s.begins_with("--port="):
			out["port"] = int(s.get_slice("=", 1))
	return out

## Mode B: host with no player, no menu, no scene. The main scene is freed and Places is told not to load the save.
func _start_dedicated(on_port: int) -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.set("autostart", false)
	if host_dedicated(on_port) != OK:
		push_error("Net: could not open the server port %d (is another server running?)" % on_port)
		get_tree().quit(1)
		return
	_strip_world.call_deferred()

func _strip_world() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		scene.queue_free()   # no cellar, no player: this process only relays
	var menu := get_node_or_null("/root/Menu")
	if menu != null:
		menu.queue_free()

func _exit_tree() -> void:
	if online:
		leave()

func _process(delta: float) -> void:
	if _joining > 0.0:
		_joining -= delta
		if _joining <= 0.0:
			_fail("failed")

func text(key: String) -> String:
	return String(_texts.get(key, key))

func max_players() -> int:
	return int(_cfg["maxPlayers"])

func my_id() -> int:
	return _my_id

## True when the host is also a playing person (mode A), false for a dedicated server (B) or when offline.
func is_player_host() -> bool:
	return is_host and not dedicated

# ---- room: host / join / leave ----

## Opens a room on the NET.port port and starts finding a way in for friends. Returns an Error.
func host(player_name: String = "", on_port := 0) -> Error:
	return _host(player_name, on_port, false)

## Mode B: a server that is not a player (see the top of the file). Returns an Error.
func host_dedicated(on_port := 0) -> Error:
	return _host("", on_port, true)

func _host(player_name: String, on_port: int, as_server: bool) -> Error:
	if online or _peer != null:
		return ERR_ALREADY_IN_USE
	if not as_server:
		_set_name(player_name)
	if on_port > 0:
		port = on_port
	var peer := ENetMultiplayerPeer.new()
	# One spare slot beyond the room size: the visitor over the limit gets a polite "full" instead of a dead line.
	var err := peer.create_server(port, max_players() + 1)
	if err != OK:
		status = "failed"
		room_changed.emit()
		return err
	_open(peer)
	is_host = true
	dedicated = as_server
	online = true
	_my_id = 1
	players = {} if as_server else {1: {"name": local_name, "colour_idx": 0}}
	status = "hosting"
	_upnp_gen += 1
	upnp_address = ""
	if skip_upnp or as_server or DisplayServer.get_name() == "headless":
		upnp_state = ""
	else:
		upnp_state = "wait"
		_start_upnp(_upnp_gen)
	if as_server:
		print("[serwer] Serwer dedykowany nasluchuje na UDP, port %d (max %d graczy). UPnP wylaczone: port musi byc otwarty recznie." % [port, max_players()])
	else:
		player_joined.emit(1, players[1])
	room_changed.emit()
	address_changed.emit()
	return OK

## Joins a room at "host", "host:port". The answer comes as room_changed (status "joined" / "failed" / "full").
func join(address: String, player_name: String = "") -> Error:
	if online or _peer != null:
		return ERR_ALREADY_IN_USE
	var host_part := address.strip_edges()
	var join_port := int(_cfg["port"])
	if host_part.contains(":") and host_part.count(":") == 1:
		join_port = int(host_part.get_slice(":", 1))
		host_part = host_part.get_slice(":", 0)
	if host_part == "":
		status = "badAddress"
		room_changed.emit()
		return ERR_INVALID_PARAMETER
	_set_name(player_name)
	last_address = address.strip_edges()
	_save_config()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_part, join_port)
	if err != OK:
		status = "failed"
		room_changed.emit()
		return err
	_open(peer)
	is_host = false
	_refused = ""
	status = "joining"
	_joining = float(_cfg["joinSeconds"])
	room_changed.emit()
	return OK

## Leaves the room (or stops hosting) and forgets everyone. Safe to call when offline.
func leave(reason := "") -> void:
	var was_online := online
	var gone: Array = []
	for id in players:
		if id != _my_id:
			gone.append(id)
	_drop_upnp()
	if _peer != null:
		for sig in [multiplayer.peer_connected, multiplayer.peer_disconnected, multiplayer.connected_to_server,
				multiplayer.connection_failed, multiplayer.server_disconnected]:
			for c in sig.get_connections():
				sig.disconnect(c["callable"])
		_peer.close()
		multiplayer.multiplayer_peer = null
		_peer = null
	online = false
	is_host = false
	dedicated = false
	players = {}
	_pending = {}
	_my_id = 0
	_joining = 0.0
	upnp_state = ""
	upnp_address = ""
	status = reason
	for id in gone:
		player_left.emit(id)
	if was_online:
		left_room.emit(reason)
	room_changed.emit()
	address_changed.emit()

func _open(peer: ENetMultiplayerPeer) -> void:
	_peer = peer
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _fail(reason: String) -> void:
	var was_refused := _refused
	leave(was_refused if was_refused != "" else reason)

func _set_name(player_name: String) -> void:
	var n := player_name.strip_edges()
	if n == "":
		n = local_name if local_name != "" else String(_texts["nameDefault"])
	local_name = n.substr(0, int(_cfg["nameMax"]))
	_save_config()

func _load_config() -> void:
	var f := ConfigFile.new()
	if f.load(CONFIG_PATH) == OK:
		local_name = String(f.get_value("net", "name", ""))
		last_address = String(f.get_value("net", "address", ""))

func _save_config() -> void:
	if DisplayServer.get_name() == "headless":
		return   # tests must not write into the player's profile
	var f := ConfigFile.new()
	f.set_value("net", "name", local_name)
	f.set_value("net", "address", last_address)
	f.save(CONFIG_PATH)

# ---- connection events ----

func _on_peer_connected(id: int) -> void:
	if not is_host:
		return
	if players.size() + _pending.size() >= max_players():
		_full.rpc_id(id)
		# The visitor leaves by himself when he reads the message; this only closes the door on one that does not.
		get_tree().create_timer(1.0).timeout.connect(func():
			if _peer != null and not players.has(id):
				_peer.disconnect_peer(id))
		return
	_pending[id] = _free_colour()

func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return   # a guest only ever loses the host: server_disconnected says so
	_pending.erase(id)
	if players.has(id):
		if dedicated:
			print("[serwer] wyszedl: %s (id %d), zostalo %d" % [players[id]["name"], id, players.size() - 1])
		players.erase(id)
		_send_roster()
		player_left.emit(id)
		room_changed.emit()

func _on_connected_to_server() -> void:
	_my_id = multiplayer.get_unique_id()
	_hello.rpc_id(1, local_name)

func _on_connection_failed() -> void:
	_fail("failed")

func _on_server_disconnected() -> void:
	_fail("hostGone")

func _free_colour() -> int:
	var used := []
	for id in players:
		used.append(int(players[id]["colour_idx"]))
	for id in _pending:
		used.append(int(_pending[id]))
	for i in max_players():
		if not used.has(i):
			return i
	return 0

# ---- messages ----

# A guest says hello once connected; the host fills the reserved slot and tells everybody.
@rpc("any_peer", "call_remote", "reliable")
func _hello(guest_name: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _pending.has(id):
		return
	var n := guest_name.strip_edges().substr(0, int(_cfg["nameMax"]))
	if n == "":
		n = String(_texts["nameDefault"])
	players[id] = {"name": n, "colour_idx": _pending[id]}
	_pending.erase(id)
	if dedicated:
		print("[serwer] dolaczyl: %s (id %d), jest %d" % [n, id, players.size()])
	_send_roster()
	player_joined.emit(id, players[id])
	room_changed.emit()

func _send_roster() -> void:
	for id in players:
		if id != 1:
			_roster.rpc_id(id, players)

# The host's list of who is in the room; a guest takes it over whole and works out who came and went.
@rpc("authority", "call_remote", "reliable")
func _roster(list: Dictionary) -> void:
	var first := not online
	var old := players
	players = list
	if first:
		online = true
		_joining = 0.0
		status = "joined"
	for id in list:
		if not old.has(id):
			player_joined.emit(id, list[id])
	for id in old:
		if not list.has(id):
			player_left.emit(id)
	room_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _full() -> void:
	_refused = "full"
	_fail.call_deferred("full")

## Sends where I am: place id, position, yaw and crouch. The host relays to the others. Unreliable on
## purpose: a lost packet is replaced by the next one 0.1 s later.
func send_pose(place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	if not online or dedicated:
		return   # a dedicated server is nobody's figure
	if is_host:
		_pose_down.rpc(1, place, pos, yaw, crouch)
	else:
		_pose_up.rpc_id(1, place, pos, yaw, crouch)

@rpc("any_peer", "call_remote", "unreliable")
func _pose_up(place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()   # taken from the connection, a guest cannot pose as another
	if not players.has(id):
		return
	pose_received.emit(id, place, pos, yaw, crouch)
	for other in players:
		if other != 1 and other != id:
			_pose_down.rpc_id(other, id, place, pos, yaw, crouch)

@rpc("authority", "call_remote", "unreliable")
func _pose_down(from: int, place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	pose_received.emit(from, place, pos, yaw, crouch)

# ---- finding a way in: addresses and UPnP ----

## What the lobby shows under the room: the right address(es) in plain words.
func address_text() -> String:
	if not is_host:
		return ""
	var lines: Array[String] = []
	match upnp_state:
		"wait":
			lines.append(text("hostingWait"))
		"ok":
			lines.append(text("upnpOk"))
			lines.append(upnp_address)
		"fail":
			lines.append(text("upnpFail"))
			var radmin := _radmin_address()
			if radmin != "":
				lines.append("%s:%d" % [radmin, port])
			else:
				lines.append(text("radminHint"))
	var lan := _lan_address()
	if lan != "":
		lines.append(text("lanHint"))
		lines.append("%s:%d" % [lan, port])
	return "\n".join(lines)

## The one address worth copying right now.
func best_address() -> String:
	if upnp_state == "ok":
		return upnp_address
	var radmin := _radmin_address()
	if radmin != "":
		return "%s:%d" % [radmin, port]
	var lan := _lan_address()
	return "%s:%d" % [lan, port] if lan != "" else ""

static func _local_ipv4() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.count(".") == 3 and not s.begins_with("127.") and not s.begins_with("169.254."):
			out.append(s)
	return out

func _radmin_address() -> String:
	for a in _local_ipv4():
		if a.begins_with("26."):
			return a
	return ""

func _lan_address() -> String:
	for a in _local_ipv4():
		if not a.begins_with("26."):
			return a
	return ""

func _start_upnp(gen: int) -> void:
	_upnp = UPNP.new()
	var u := _upnp
	var upnp_port := port
	var done := _upnp_done   # taken here: the thread must not look at `self`, the game may be closing
	var wait_ms := int(float(_cfg["upnpSeconds"]) * 1000.0)
	# discover() blocks for seconds: a worker thread, the game must not freeze. It only touches `u`.
	WorkerThreadPool.add_task(func():
		var ok := false
		var ext := ""
		if u.discover(wait_ms) == UPNP.UPNP_RESULT_SUCCESS:
			var gw := u.get_gateway()
			if gw != null and gw.is_valid_gateway() and u.add_port_mapping(upnp_port, upnp_port, "Zlomiarz", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
				ext = u.query_external_address()
				ok = ext != ""
		done.call_deferred(gen, ok, ext, u))

func _upnp_done(gen: int, ok: bool, ext: String, u: UPNP) -> void:
	if gen != _upnp_gen or not is_host:
		if ok:
			var closed_port := port   # the room closed while we were asking the router: close the door again
			WorkerThreadPool.add_task(func(): u.delete_port_mapping(closed_port, "UDP"))
		return
	_upnp_mapped = ok
	upnp_state = "ok" if ok else "fail"
	upnp_address = "%s:%d" % [ext, port] if ok else ""
	address_changed.emit()
	room_changed.emit()

func _drop_upnp() -> void:
	_upnp_gen += 1
	if _upnp != null and _upnp_mapped:
		var u := _upnp
		var mapped_port := port
		WorkerThreadPool.add_task(func(): u.delete_port_mapping(mapped_port, "UDP"))
	_upnp = null
	_upnp_mapped = false
