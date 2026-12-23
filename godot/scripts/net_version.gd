# Do the host and the guest run the same game (#1038)? A child of the Net autoload ("Net/NetVersion").
# This is the one handshake an older and a newer build must BOTH understand: NEVER add, rename or change an RPC in this
# file (Godot numbers them by name; a change and the two builds can no longer tell each other what they are).
# Compared: data/net.json NET.version and NET.protocol, the save's format, and a print of the game's own scripts and data,
# so two different downloads are told apart even when nobody raised the version number.
class_name NetVersion
extends Node

# {"version", "protocol", "save", "source", "print"}; read the first time a room is used (it reads every file). Tests overwrite it.
var mine: Dictionary:
	get:
		if mine.is_empty():
			mine = _build_info()
		return mine
var theirs := {}     # host: guest id -> his; guest: 1 -> the host's
var _net: Node

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS

static func _build_info() -> Dictionary:
	var cfg: Dictionary = preload("res://scripts/game_data.gd").load_data("net")["NET"]
	return {"version": str(cfg["version"]), "protocol": int(cfg["protocol"]),
		"save": int(preload("res://scripts/save_state.gd").SAVE_VERSION),
		"source": not OS.has_feature("template"), "print": build_print()}

# Six letters out of every script and data file (line ends aside: Windows checkouts differ only in those).
static func build_print() -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	for dir: String in ["res://scripts", "res://data"]:
		_feed(hash, dir)
	return hash.finish().hex_encode().left(6)

static func _feed(hash: HashingContext, dir: String) -> void:
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f: String in files:
		if f.get_extension() in ["gd", "gdc", "json"]:
			var bytes := FileAccess.get_file_as_bytes(dir.path_join(f))
			if f.get_extension() != "gdc":
				bytes = bytes.get_string_from_utf8().replace("\r", "").to_utf8_buffer()
			hash.update(f.to_utf8_buffer())
			hash.update(bytes)
	var dirs := Array(DirAccess.get_directories_at(dir))
	dirs.sort()
	for d: String in dirs:
		_feed(hash, dir.path_join(d))

# The same package? A run from the sources and an exported one have other files, so their prints don't compare.
static func same(a: Dictionary, b: Dictionary) -> bool:
	for k in ["version", "protocol", "save"]:
		if str(a.get(k)) != str(b.get(k)):
			return false
	return a.get("source") != b.get("source") or a.get("print") == b.get("print")

func label(v: Dictionary) -> String:
	if v.is_empty():
		return _net.text("oldVersion")
	return "%s (%s)" % [str(v.get("version", "?")), str(v.get("print", "?")).left(6)]

## May this one be in the room with me? Nothing heard from him = an older game.
func accepts(id: int) -> bool:
	return theirs.has(id) and same(mine, theirs[id])

## Guest, as soon as the line is up and before anything else.
func greet() -> void:
	theirs = {}
	_mine.rpc_id(1, mine)

@rpc("any_peer", "call_remote", "reliable")
func _mine(info: Dictionary) -> void:
	if _net.is_host:
		theirs[multiplayer.get_remote_sender_id()] = info
		_hosts.rpc_id(multiplayer.get_remote_sender_id(), mine)

@rpc("authority", "call_remote", "reliable")
func _hosts(info: Dictionary) -> void:
	theirs[1] = info

## Host: the door stays shut for him, and he hears why.
func refuse(id: int) -> void:
	if theirs.has(id):
		_refused.rpc_id(id, mine)

@rpc("authority", "call_remote", "reliable")
func _refused(info: Dictionary) -> void:
	theirs[1] = info
	_net.wrong_version()
