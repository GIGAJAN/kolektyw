# "Gra ze znajomymi" (#546) at the mailboxes of the title stairwell (#674): what stands on the boxes and on the slip of paper,
# and what happens when you pick or write something. The state lives in the Net autoload; this only shows it and writes everything
# anew when Net says something changed. Where things are: title_mailboxes.gd; camera, picking and typing: world_screen.gd.
extends RefCounted

const PixelFont := preload("res://scripts/pixel_font.gd")
const ADDRESS_MAX := 60    # an address can be a long name; the slip shows the end of it
const ON_LINE := 30        # letters that fit on the line of the slip
const RED := ["failed", "full", "hostGone", "badAddress", "wrongVersion"]

var _menu: Node
var _net: Node
var _stair: Control        # the stairwell our signals are connected to
var _name_text := ""
var _addr_text := ""
var _warned := false       # a guest picked "leave" once in the middle of a raid: the next pick leaves (#1266)

func _init(menu: Node, net: Node = null) -> void:  # a test may bring its own net
	_menu = menu
	_net = net if net != null else menu.get_node("/root/Net")
	_net.room_changed.connect(_on_net_changed)
	_net.address_changed.connect(_on_net_changed)
	_name_text = _net.local_name
	_addr_text = _net.last_address

## True while the mailboxes are what you look at.
func _showing() -> bool:
	var s: Control = _menu._stair
	return s != null and is_instance_valid(s) and s == _stair and s.at_mail()

func _on_net_changed() -> void:
	if _showing():
		_write(false)

func open() -> void:
	var fresh: bool = _menu._to_cabinet(false)
	_stair = _menu._stair
	_warned = false
	if not _stair.screen.changed.is_connected(_on_typed):
		_stair.screen.changed.connect(_on_typed)
		_stair.screen.focus_changed.connect(_refresh.unbind(1))
	_write(fresh)

# A thing was picked. False = it is not ours.
func act(id: String) -> bool:
	match id:
		"host": _net.host(_name_text)
		"join": _net.join(_addr_text, _name_text)
		"leave": _leave()
		"copy": _copy()
		"start": _start()
		_: return false
	return true

# Mid-raid leaving costs a guest a share of the bag: say it first, leave on the second pick.
func _leave() -> void:
	if not _warned and _costs():
		_warned = true
		var tree: SceneTree = _menu.get_tree()
		if not tree.process_frame.is_connected(_watch_warning):
			tree.process_frame.connect(_watch_warning)
		_write(false)
		return
	_warned = false
	_net.leave()

# The warning goes when there is nothing to lose any more (the raid ended, or the line died).
func _watch_warning() -> void:
	if _warned and _costs():
		return
	_menu.get_tree().process_frame.disconnect(_watch_warning)
	if _warned:
		_warned = false
		_on_net_changed()

func _costs() -> bool:  # the made-up net of the pictures and tests (tools/fake_net.gd) has no room state
	var sync: Variant = _net.get("state_sync")
	return sync != null and sync.leaving_costs()

func _copy() -> void:
	DisplayServer.clipboard_set(_net.best_address())
	_net.status = "copied"
	_on_net_changed()

func _start() -> void:  # the host goes down to the cellar; friends who joined are in the same place as he is
	if not _net.is_host:
		return
	if _menu.get_node("/root/GameState").has_save():
		_menu._on_continue()
	else:
		_menu._start_new()

# ---- what stands there ----

func _write(instant: bool) -> void:
	var t := func(key: String) -> String: return _net.text(key)
	var back: String = _menu._cfg["buttons"]["back"]
	_stair.open_mail(_room(), {"name": t.call("nameLabel"), "addr": t.call("friendAddress"), "host": t.call("host"), "join": t.call("join"),
		"leave": t.call("leaveAnyway" if _warned and _costs() else "leave"), "copy": t.call("copy"), "start": t.call("start"), "back": back}, instant)
	_refresh()

func _room() -> Dictionary:
	var online: bool = _net.online
	var hosting: bool = online and _net.is_host
	var joining: bool = not online and _net.status == "joining"
	var bad: bool = not online and _net.status in RED
	var r := {"me": 0, "names": {}, "host": 0 if online else -1, "hostMark": _net.text("hostMark"), "action": {}, "start": _net.text("start") if hosting else "",
		"head": _net.text("addressLabel"), "line": {}, "says": _status_text(), "join": "", "status": _status_text(), "bad": bad,
		"cross": bad and _net.status == "failed" and _net.last_address != "", "full": bad and _net.status == "full", "back": _menu._cfg["buttons"]["back"]}
	if online:
		for id: int in _net.players:  # everybody keeps his box, whoever leaves
			var p: Dictionary = _net.players[id]
			r["names"][int(p["colour_idx"])] = _inked(p["name"])
			if id == _net.my_id():
				r["me"] = int(p["colour_idx"])
		r["action"] = {"id": "leave", "text": _net.text("leave")}
		r["head"] = _net.text("friendAddress")
		r["line"] = {"text": _tail(_net.last_address)}
		if _warned and _costs():
			r["action"]["text"] = _net.text("leaveAnyway")
			r["says"] = _net.text("leaveWarn")
			r["status"] = r["says"]
			r["bad"] = true
	else:
		r["names"] = {0: _name_text}
		if not joining:  # while it is knocking on the other side there is nothing to do but wait
			r["name"] = {"get": func() -> String: return _name_text, "set": func(v: String) -> void: _name_text = v, "max": int(_net._cfg["nameMax"]), "letters": PixelFont.ORDER}
			r["action"] = {"id": "host", "text": _net.text("host")}
			r["join"] = _net.text("join")
			r["line"] = {"get": func() -> String: return _addr_text, "set": func(v: String) -> void: _addr_text = v, "max": ADDRESS_MAX, "letters": PixelFont.ORDER.substr(1), "enter": "join"}
		else:
			r["line"] = {"text": _tail(_addr_text)}
	if hosting:
		var best: String = _net.best_address()
		r["head"] = _net.text("copied" if _net.status == "copied" else "myAddress")
		r["says"] = _ways()
		r["line"] = {"id": "copy", "text": _spoken(best)} if best != "" else {}
	return r

func _status_text() -> String:
	if _net.status == "" or _net.status == "hosting":
		return _net.text("hosting") if _net.is_host else _net.text("idle")
	return _net.text(_net.status)

# What to read to a friend: the port only when it is not the usual one, Net.join() adds that one by itself.
func _spoken(address: String) -> String:
	return address.trim_suffix(":%d" % int(_net._cfg["port"]))

# How friends get in (Net.address_text), without the address that already stands in big letters above.
func _ways() -> String:
	var out: Array[String] = []
	for l: String in _net.address_text().split("\n", false):
		if not out.is_empty() and out[-1].ends_with(":") and (l == _net.best_address() or not l[0].is_valid_int()):
			out[-1] = out[-1].trim_suffix(":") + "."  # no address comes after it here
		if l != _net.best_address():
			out.append(_spoken(l))
	return " ".join(out)

func _inked(text: String) -> String:  # a friend's name may have letters our typewriter lacks
	var out := ""
	for l in text:
		out += l if PixelFont.ORDER.contains(l) else "?"
	return out

func _tail(text: String) -> String:
	return text if text.length() <= ON_LINE else "…" + text.right(ON_LINE - 1)

# ---- writing ----

func _on_typed(id: String) -> void:
	if not _showing():
		return
	if id == "addr":  # the red pencil and the stamp were about the old one
		_stair.uncross()
	_refresh()

func _refresh() -> void:  # the words you write, with a mark where the next letter comes
	if not _showing():
		return
	for id: String in ["name", "addr"]:
		var c: Dictionary = _stair.screen.control(id)
		if c.get("kind", "") == "text":
			var here: bool = _stair.screen.focused == id
			var words := _name_text if id == "name" else _addr_text
			if id == "addr":
				words = _tail(words + ("_" if here or words == "" else ""))
			elif here and words.length() < int(c["max"]):
				words += "_"
			_stair.screen.say(id, {"text": words})
