# A telephone in depot 6 sometimes rings on a raid (#1150): find it by ear, lift the handset with E, listen. Never explained
# (moodboard "Oddities"): no message, reward, Heat or noise for the guards. Only telephones that are really drawn: the desks
# Depot6OfficeParts noted and the wall telephone of the bar. One bell, one handset and one thing to press E on, moved to
# whichever rings. Each machine decides alone (own rng, nothing over the network). Numbers: data/depot6/phones.json.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Sound := preload("res://scripts/night_call_sound.gd")  # the bell and the handset of the call at home (#1133)
const InteractableScript := preload("res://scripts/interactable.gd")

static var last_spot := Vector3.INF  # the one that rang last time: not twice running, forgotten when the game closes
static var _bell_made: AudioStreamWAV

var cfg: Dictionary
var rng := RandomNumberGenerator.new()
var marks: Array = []      # {pos, floor, zone}
var state := "done"        # "waiting" | "ringing" | "listening" | "done"
var wait := 0.0            # s until it rings (waiting), s it has rung (ringing)
var rings := 0
var variant := ""
var spot := -1             # index into marks of the one in use
var bell: AudioStreamPlayer3D
var line: AudioStreamPlayer
var spot_it: InteractableScript
var _to_next := 0.0
var _hp := 0.0             # your legs and arms when you lifted the handset

func _init() -> void:
	name = "Phones"
	cfg = GameData.load_data("depot6/phones")
	rng.randomize()

# Seconds until the bell this raid, -1 = this raid has none.
static func roll(dice: RandomNumberGenerator, c: Dictionary) -> float:
	if dice.randf() >= float(c["chance"]):
		return -1.0
	return dice.randf_range(float(c["firstSeconds"][0]), float(c["firstSeconds"][1]))

# Which telephones may ring for a player standing at `feet`.
static func candidates(all: Array, feet: Vector3, c: Dictionary, last: Vector3) -> Array[int]:
	var out: Array[int] = []
	for i in all.size():
		var at: Vector3 = all[i]["pos"]
		var d := feet.distance_to(at)
		if d >= float(c["minDist"]) and d <= float(c["maxDist"]) and not at.is_equal_approx(last):
			out.append(i)
	return out

func _ready() -> void:
	marks = Depot6OfficeParts.phones.duplicate()
	var wall := _bar_mark()
	if not wall.is_empty():
		marks.append(wall)
	bell = AudioStreamPlayer3D.new()
	bell.unit_size = float(cfg["unit"])
	bell.max_distance = float(cfg["max"])
	add_child(bell)
	line = AudioStreamPlayer.new()  # in your ear, not in the world: no echo, no walls
	line.volume_db = Sfx.db(float(cfg["lineVolume"]))
	line.finished.connect(_dead_line)
	add_child(line)
	spot_it = InteractableScript.new()
	spot_it.add_box(Vector3(0.34, 0.24, 0.34))  # no bigger than the telephone: what lies next to it keeps its own E
	spot_it.used.connect(_use)
	add_child(spot_it)
	_show_spot(false)
	wait = roll(rng, cfg)
	if wait >= 0.0 and not marks.is_empty():
		state = "waiting"
		if _bell_made == null:
			_bell_made = Sound.bell()  # while the place is loading, so the first ring does not stutter

# The wall telephone of «ПРОМИЛЬЧИК», where its own mesh is.
func _bar_mark() -> Dictionary:
	var bar := get_parent().get("bar") as Node3D
	var mesh := (bar.get_node_or_null("Look/Phone") if bar != null else null) as MeshInstance3D
	if mesh == null:
		return {}
	var box := mesh.transform * mesh.get_aabb()  # reaches up the wall with its cable
	var y := float((GameData.load_data("bar/sample")["phone"] as Dictionary)["y"])
	var at := bar.transform * ((mesh.get_parent() as Node3D).transform * Vector3(box.get_center().x, y, box.get_center().z))
	return {"pos": at, "floor": bar.position.y, "zone": "bar"}

func _process(delta: float) -> void:
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player != null:
		step(delta, player)

func step(delta: float, player: Node3D) -> void:
	if state == "done":
		return
	var raid := get_parent().get_node_or_null("RaidRun")
	if player.process_mode == Node.PROCESS_MODE_DISABLED or (raid != null and not raid.running):  # knocked out, time up, gone
		stop()
		return
	match state:
		"waiting":
			wait -= delta
			if wait <= 0.0:
				var which := candidates(marks, player.global_position, cfg, last_spot)
				if which.is_empty():
					wait = float(cfg["retry"])
				else:
					start_ring(which[rng.randi() % which.size()])
		"ringing":
			_ring_on(delta)
		"listening":
			var off: Vector3 = player.global_position - marks[spot]["pos"]
			if Vector2(off.x, off.z).length() > float(cfg["hangUp"]) or absf(off.y) > float(cfg["hangUp"]) or _taken(player):
				stop()

# A guard has you, or something bit or burnt you: the handset drops.
func _taken(player: Node3D) -> bool:
	var cuffs: Variant = player.get("cuffs")
	return (cuffs != null and (cuffs.grabbed or cuffs.cuffed)) or _health(player) < _hp

func _health(player: Node3D) -> float:
	var health: Variant = player.get("health")
	return 0.0 if health == null else float(health.hp("legs")) + float(health.hp("arms"))

func start_ring(i: int) -> void:
	spot = i
	last_spot = marks[i]["pos"]
	state = "ringing"
	wait = 0.0
	rings = 0
	_to_next = 0.0
	if _bell_made == null:
		_bell_made = Sound.bell()
	bell.stream = _bell_made
	bell.global_position = marks[i]["pos"]
	spot_it.global_position = marks[i]["pos"]
	spot_it.prompt_text = "Odbierz"
	spot_it.max_distance = float(cfg["reach"])
	_show_spot(true)

func _ring_on(delta: float) -> void:
	wait += delta
	if wait >= float(cfg["ringSeconds"]):
		stop()  # nobody came; nothing is said about it
		return
	_to_next -= delta
	if _to_next > 0.0:
		return
	_to_next = float(cfg["ringEvery"])
	var soft: Array = cfg["softStart"]
	bell.volume_db = Sfx.db(float(cfg["volume"]) * (float(soft[rings]) if rings < soft.size() else 1.0))
	rings += 1
	bell.bus = Acoustics.world_bus()
	Acoustics.muffle(bell)
	if Sfx.available():
		bell.play()

func _use() -> void:
	if state == "ringing":
		answer()
	else:
		stop()

# The bell stops, the line is in your ear; you can still look round, and be seen.
func answer() -> void:
	var player := get_parent().get_node_or_null("Player") as Node3D
	state = "listening"
	bell.stop()
	_hp = _health(player) if player != null else 0.0
	variant = Sound.VARIANTS[rng.randi() % Sound.VARIANTS.size()]
	line.stream = Sound.handset(variant)
	spot_it.prompt_text = "Odłóż słuchawkę"
	spot_it.max_distance = float(cfg["hangUp"])
	if Sfx.available():
		line.play()

func _dead_line() -> void:
	if state != "listening":
		return
	line.stream = Sound.dead_line()
	if Sfx.available():
		line.play()

# Hung up, rung out or the raid is over: quiet, and nothing more this raid.
func stop() -> void:
	state = "done"
	bell.stop()
	line.stop()
	line.stream = null
	_show_spot(false)

# A telephone that is not ringing must not stop the look ray either: off the interact layer altogether.
func _show_spot(on: bool) -> void:
	spot_it.enabled = on
	spot_it.collision_layer = InteractableScript.INTERACT_LAYER if on else 0

func _exit_tree() -> void:
	stop()
	bell.stream = null
