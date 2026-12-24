# Sleep in company (#1038), a child of the Net autoload ("Net/NetSleep"; RPCs need the same path on every peer).
# Somebody lies down (bed_station.gd) and the room votes, with the joint raid's vote (net_raid.gd: host runs it, one at a
# time, T / N, silence = no). All yes = the host moves the shared clock to the hour announced, and every player sleeps in
# his own game: the black screen, legs and arms mended by the same rules as alone (player_health.rest), the splint off
# and the vodka slept off after a long one; Heat cools once, on the host. Somebody watching the elevator film or still
# out on a raid: the vote is called off with a line. Alone, the bed never comes here.
class_name NetSleep
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Clock := preload("res://scripts/world_clock.gd")

var health_fn: Callable   # () -> my own Health node; default: the Player in this scene (tests give each side one)
var busy_fn: Callable     # () -> "" or the text key why I can't sleep now (tests replace it)
var last_note := ""       # the wake-up note of the last sleep in this room
var _net: Node
var _said_busy := false

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	net.raid.vote_changed.connect(_on_vote)

func _bed_cfg() -> Dictionary:
	return GameData.load_data("cellar")["BED"]

func busy_reason() -> String:
	if busy_fn.is_valid():
		return busy_fn.call()
	var scene := get_tree().current_scene
	if _net.state_sync.film_on or scene != null and scene.find_child("Ending", true, false) != null:  # film_on: also the copy of the plots (#1037)
		return "sleepFilm"
	return "raidBusy" if _net.state_sync.is_away() else ""

## The bed was used in a room with friends: ask the host for the vote. `key`: "morning" / "evening" / "short".
func propose(key: String) -> void:
	if _net.is_host:
		_server_propose(1, key)
	else:
		_propose.rpc_id(1, key)

@rpc("any_peer", "call_remote", "reliable")
func _propose(key: String) -> void:
	if _net.is_host:
		_server_propose(multiplayer.get_remote_sender_id(), key)

func _server_propose(id: int, key: String) -> void:
	if not (key in ["morning", "evening", "short"]):
		return
	var why := busy_reason()
	if why != "" and not _net.raid.vote_open:
		_net.raid._tell(id, why)
		return
	var gs: Node = _net.state_sync.gs
	var planned: float = load("res://scripts/bed_station.gd").plan_minutes(gs, key, _bed_cfg())
	var end := fposmod(float(gs.state["minutes"]) + planned, 1440.0)
	_net.raid.start_vote("sleep", id, Clock.time_text(end), {"end": end, "planned": planned})

# A vote to sleep has opened: if I am in the middle of something that sleep would break, say so at once.
func _on_vote() -> void:
	if not _net.raid.vote_open or _net.raid.vote_kind != "sleep":
		_said_busy = false
		return
	if _said_busy:
		return
	var why := busy_reason()
	if why == "":
		return
	_said_busy = true
	if _net.is_host:
		_net.raid.cancel_vote(why)
	else:
		_busy.rpc_id(1, why)

@rpc("any_peer", "call_remote", "reliable")
func _busy(why: String) -> void:
	if _net.is_host and _net.players.has(multiplayer.get_remote_sender_id()) and why in ["sleepFilm", "raidBusy"] and _net.raid.vote_kind == "sleep":
		_net.raid.cancel_vote(why)

## Host: everybody said yes. The clock goes to the announced hour (a vote takes a moment of game time), once.
func passed(vote: Dictionary) -> void:
	var gs: Node = _net.state_sync.gs
	var planned := float(vote["planned"])
	var jump := fposmod(float(vote["end"]) - float(gs.state["minutes"]), 1440.0)
	if jump > planned + 1.0:
		jump = 0.0   # the hour went by while they were making up their minds
	var day_before := int(gs.state["day"])
	Clock.advance(gs, jump)
	load("res://scripts/bed_station.gd").cool(gs, planned, day_before, _bed_cfg())
	_net.state_sync.flush()   # the new day, prices and Heat reach the guests before the black screen
	_go.rpc(float(gs.state["minutes"]), int(gs.state["day"]), planned)

@rpc("authority", "call_local", "reliable")
func _go(minutes: float, day: int, planned: float) -> void:
	_net.raid._close_vote()
	var gs: Node = _net.state_sync.gs
	if not _net.is_host:
		gs.state["minutes"] = minutes
		gs.state["day"] = maxi(day, int(gs.state["day"]))
	var bed := get_tree().get_first_node_in_group("bed")
	if bed != null and DisplayServer.get_name() != "headless":
		bed.room_sleep(_wake.bind(planned))
	else:
		_wake(planned)

# My own night: wounds, the save (a guest's: only what is his), the note.
func _wake(planned: float) -> String:
	var gs: Node = _net.state_sync.gs
	var health: Node = health_fn.call() if health_fn.is_valid() else null
	if health == null and get_tree().current_scene != null:
		health = get_tree().current_scene.get_node_or_null("Player/Health")
	var mended: String = health.rest(planned, float(_bed_cfg()["coolMinMinutes"])) if health != null else ""
	gs.save_game()
	last_note = load("res://scripts/bed_station.gd").wake_text(gs, mended)
	return last_note
