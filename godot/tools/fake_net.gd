# A network that is only pretended, for pictures and tests of the mailboxes (#674): the real net.gd with its texts and limits,
# never put in the tree, so nothing is opened or sent. The addresses are from the ranges set aside for examples.
#   pretend("host", 2) = as if we had a room with two friends in it; `calls` = what was asked of it
extends "res://scripts/net.gd"

const FRIENDS := ["Zdzichu", "Wiesiek Kabel"]

var calls := []

func _init() -> void:
	_cfg = GameData.load_data("net")["NET"]
	_texts = GameData.load_data("net")["TEXTS"]
	local_name = "Maciek"
	port = int(_cfg["port"])

func host(player_name: String = "", _on_port := 0) -> Error:
	calls.append(["host", player_name])
	local_name = player_name
	pretend("host", 0)
	return OK

func join(address: String, player_name: String = "") -> Error:
	calls.append(["join", address, player_name])
	last_address = address
	pretend("joining", 0)
	return OK

func leave(reason := "") -> void:
	calls.append(["leave"])
	pretend("idle" if reason == "" else reason, 0)

func pretend(what: String, friends := 0) -> void:
	is_host = what.begins_with("host") and what != "hostGone" or what == "copied"
	online = is_host or what == "guest"
	status = {"idle": "", "typing": "", "guest": "joined", "copied": "copied"}.get(what, "hosting" if is_host else what)
	upnp_state = {"hostWait": "wait", "hostRadmin": "fail", "hostFail": "fail"}.get(what, "ok") if is_host else ""
	upnp_address = "203.0.113.87:24680" if upnp_state == "ok" else ""
	_radmin = "26.120.33.104" if what == "hostRadmin" else ""
	_my_id = 0
	players = {}
	if online:
		_my_id = 1 if is_host else 7
		players[1] = {"name": local_name if is_host else FRIENDS[0], "colour_idx": 0}
		if not is_host:
			last_address = "203.0.113.87"
			players[7] = {"name": local_name, "colour_idx": 1}
			friends -= 1
		for i in friends:
			var box := i + (1 if is_host else 2)
			players[20 + i] = {"name": FRIENDS[box - 1], "colour_idx": box}
	room_changed.emit()

var _radmin := ""

func _radmin_address() -> String:
	return _radmin

func _lan_address() -> String:
	return "192.168.0.15"
