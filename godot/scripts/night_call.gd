# The night call (#1133, magical realism: the game never says whether it happened). Some nights the telephone at home rings;
# in the handset are wheels on rails, or your own cellar. No note, reward, Heat or noise for the guards.
# The deciding is the static functions (state + rng in, answer out); the node rings. Child of phone_station.gd.
# Each player's machine decides alone, nothing goes over the network. Numbers: data/phone.json "NIGHT".
extends Node

signal ring_changed(on: bool)

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sound := preload("res://scripts/night_call_sound.gd")
const RadioKnows := preload("res://scripts/radio_knows.gd")
const KEY := "nightCall"   # in GameState.state
const NEVER := -10         # no night has this number

static var _guest_memory := {}   # a guest never touches the save: it is the host's cellar he is in

var cfg: Dictionary
var ringing := false
var listening := false
var variant := ""            # what the current call has on the line
var force_variant := ""      # for the test
var wait_left := -1.0        # real seconds until the bell, < 0 = not counting
var rings := 0
var rng := RandomNumberGenerator.new()
var bell: AudioStreamPlayer3D
var line: AudioStreamPlayer
var _night := NEVER          # the night the count or the bell belongs to
var _to_next := 0.0
var _task := -1
var _made: AudioStreamWAV    # the handset sound, of the variant _made_for
var _made_for := ""
var _bell_made: AudioStreamWAV

# A night spans midnight: its number is the day it began on. -1 = not the time for calls. Minutes past midnight.
static func night_of(day: int, minutes: float, c: Dictionary) -> int:
	if minutes >= float(c["fromMinutes"]):
		return day
	return day - 1 if minutes < float(c["toMinutes"]) else -1

# Is there a call tonight? Rolled once a night and remembered in `mem`. The very first one is certain (alone), then
# `chance`, never two nights running.
static func decide(mem: Dictionary, night: int, company: bool, dice: RandomNumberGenerator, chance: float) -> bool:
	var rang := int(mem.get("rang", NEVER))
	if int(mem.get("rolled", NEVER)) != night:
		mem["rolled"] = night
		var yes := false
		if rang != night - 1:
			yes = (rang == NEVER and not company) or dice.randf() < chance
		mem["yes"] = yes
	return bool(mem.get("yes", false)) and rang != night

# Random the first time, then never the same twice running.
static func next_variant(last: String, dice: RandomNumberGenerator) -> String:
	var others := Sound.VARIANTS.filter(func(v: String) -> bool: return v != last)
	return others[dice.randi() % others.size()]

func setup(phone: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cfg = (GameData.load_data("phone")["NIGHT"] as Dictionary).duplicate(true)
	rng.randomize()  # not worldSeed: that one is shared by the room
	bell = AudioStreamPlayer3D.new()
	bell.unit_size = float(cfg["bellUnitSize"])
	bell.max_distance = float((GameData.load_data("audio")["AUDIO"] as Dictionary)["maxDistance"])
	phone.add_child(bell)
	line = AudioStreamPlayer.new()
	line.process_mode = Node.PROCESS_MODE_ALWAYS  # the game stands still while you listen
	line.finished.connect(_dead_line)
	add_child(line)

func memory() -> Dictionary:
	var gs := _gs()
	if gs.net_guest:
		return _guest_memory
	if not gs.state.get(KEY) is Dictionary:
		gs.state[KEY] = {}
	return gs.state[KEY]

# Something else has you: wait.
func blocked() -> bool:
	if get_tree().paused or bool(_gs().state.get("policeDue", false)):
		return true
	var station := get_parent()
	var site := station.get_parent()
	var bed := site.get_node_or_null("Bed")
	if bed != null and (bed.busy or bed.is_open):
		return true
	var raid := site.get_node_or_null("PoliceRaid")
	if raid != null and raid.running:
		return true
	var net := get_node_or_null("/root/Net")
	if net != null and net.state_sync != null and net.state_sync.film_on:
		return true
	if station.view.is_open() or (DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
		return true
	# a film or a walked-up view looks through its own camera
	var player := site.get_node_or_null("Player")
	return player != null and get_viewport().get_camera_3d() != player.get_node_or_null("Head/Camera3D")

# Home: in the cellar, or out on the allotments close enough to the hut to hear it.
func _near() -> bool:
	var player := get_parent().get_parent().get_node_or_null("Player") as Node3D
	return player != null and player.global_position.distance_to(bell.global_position) <= float(cfg["nearMeters"])

func _process(delta: float) -> void:
	var gs := _gs()
	var night := night_of(int(gs.state["day"]), float(gs.state["minutes"]), cfg)
	if ringing:
		var raid := get_parent().get_parent().get_node_or_null("PoliceRaid")
		if night != _night or (raid != null and raid.running):  # slept past it, or the militia
			stop_ring()
		else:
			_ring_on(delta)
		return
	if night < 0 or not _near() or RadioKnows.quiet_night(gs, night):  # not after the radio's line (#1134)
		wait_left = -1.0
		return
	var net := get_node_or_null("/root/Net")
	var company: bool = net != null and net.online and net.players.size() > 1
	if not decide(memory(), night, company, rng, float(cfg["chance"])):
		wait_left = -1.0
		return
	if wait_left < 0.0 or night != _night:
		_night = night
		wait_left = rng.randf_range(float(cfg["waitSeconds"][0]), float(cfg["waitSeconds"][1]))
		_prepare()
	wait_left = maxf(wait_left - delta, 0.0)
	if wait_left <= 0.0 and not blocked():
		_start_ring()

func _start_ring() -> void:
	ringing = true
	rings = 0
	_to_next = 0.0
	wait_left = -1.0
	memory()["rang"] = _night
	_finish()
	bell.stream = _bell_made
	ring_changed.emit(true)

func _ring_on(delta: float) -> void:
	_to_next -= delta
	if _to_next > 0.0:
		return
	if rings >= int(cfg["rings"]):
		stop_ring()  # nobody answered; nothing is said about it
		return
	var soft: Array = cfg["softStart"]
	var scale := float(soft[rings]) if rings < soft.size() else 1.0
	rings += 1
	_to_next = float(cfg["ringEverySeconds"])
	bell.volume_db = Sfx.db(float(cfg["bellVolume"]) * scale)
	bell.bus = Acoustics.world_bus()
	Acoustics.muffle(bell)
	if Sfx.available():
		bell.play()

func stop_ring() -> void:
	if not ringing:
		return
	ringing = false
	bell.stop()
	ring_changed.emit(false)

# The sounds are made on a worker thread while the count runs, so nothing stutters when the bell starts.
func _prepare() -> void:
	variant = force_variant if force_variant != "" else next_variant(String(memory().get("last", "")), rng)
	if variant == _made_for:
		return
	_finish()
	_made_for = variant
	var which := variant
	var from := Sound.clips()
	_task = WorkerThreadPool.add_task(func() -> void:
		if _bell_made == null:
			_bell_made = Sound.bell()
		_made = Sound.handset(which, from))

func _finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

# Answered: the bell stops, the line is in your ear.
func answer() -> void:
	stop_ring()
	listening = true
	memory()["last"] = variant
	_finish()
	line.stream = _made
	line.volume_db = Sfx.db(float(cfg["lineVolume"]))
	if Sfx.available():
		line.play()

func _dead_line() -> void:
	if not listening:
		return
	line.stream = Sound.dead_line()
	line.play()

func hang_up() -> void:
	listening = false
	line.stop()
	line.stream = null

func _exit_tree() -> void:
	_finish()
	_made = null
	_made_for = ""
	_bell_made = null
	hang_up()
	bell.stop()
	bell.stream = null
	ringing = false

func _gs() -> Node:
	return get_node("/root/GameState")
