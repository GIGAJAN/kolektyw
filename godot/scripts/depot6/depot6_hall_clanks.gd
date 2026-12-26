# Something metal falls deep in an empty hall (#1137): an old building, a rat, or somebody. Sometimes a machine runs there
# (depot6_hall_clanks_machine.gd). Never explained. Only sound: no
# noise for the guards, no noise bar, no Heat, nothing left behind. It stays quiet while any guard hunts or is alert, so it
# never muddies what the player hears of them. Each machine decides alone (its own rng, no network messages).
# Numbers: data/depot6/hall_clanks.json.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Clank := preload("res://scripts/depot6/depot6_hall_clanks_sound.gd")

const Machine := preload("res://scripts/depot6/depot6_hall_clanks_machine.gd")
const CHECK := 0.25  # s between two looks at the player and the guards
const CALM_STATES := ["patrol", "return"]

var cfg: Dictionary
var rng := RandomNumberGenerator.new()
var wait := 0.0     # s of time near a hall until the next one
var calm := 0.0     # s of quiet still needed after a guard was last alert
var count := 0      # clanks this raid
var last_kind := ""
var player_node: AudioStreamPlayer3D
var quiet := 1000.0  # s since the last thing fell
var machine: Node3D  # now and then one of the machines runs
var _workers: Array[Node] = []  # railway workers in the place
var _acc := 0.0

func _init() -> void:
	name = "HallClanks"
	cfg = GameData.load_data("depot6/hall_clanks")
	rng.randomize()
	wait = _gap()

func _ready() -> void:
	for kind: String in Clank.KINDS:  # made once, at load: rendering in play would be a hitch
		Clank.stream(kind)
	player_node = AudioStreamPlayer3D.new()
	player_node.unit_size = float(cfg["unit"])
	player_node.max_distance = float(cfg["max"])
	player_node.volume_db = Sfx.db(float(cfg["volume"]))
	add_child(player_node)
	machine = Machine.new()
	add_child(machine)
	var halls: Variant = get_parent().get("halls")
	machine.setup(cfg, rng, halls["skipped"] if halls != null else {})
	_workers.assign(get_parent().find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is RailwayWorker))
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is RailwayWorker:
		_workers.append(n)

func _process(delta: float) -> void:
	_acc += delta
	if _acc < CHECK:
		return
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player != null:
		step(_acc, player.global_position, watchers())
	_acc = 0.0

# Guards (and the railway worker) as [{pos, alert}]. In a guest's game the guards are the host's copies (net_guards.gd),
# which carry the brain's state as a meta.
func watchers() -> Array:
	var out: Array = []
	var guards: Variant = get_parent().get("guards")
	if guards != null:
		for g: Variant in guards.guards:  # tests take guards out of the place
			if not is_instance_valid(g) or not (g as Node3D).is_inside_tree():
				continue
			var brain: Node = g.get_node_or_null("Brain")
			var alert := false
			if brain != null:
				alert = not CALM_STATES.has(String(brain.state)) or float(brain.alert_left) > 0.0
			else:
				alert = not CALM_STATES.has(String(g.get_meta("brain_state", "patrol")))
			out.append({"pos": (g as Node3D).global_position, "alert": alert})
	for w in _workers:
		if is_instance_valid(w) and w.is_inside_tree():
			out.append({"pos": (w as Node3D).global_position, "alert": false})
	return out

# The hall the point is in, else the nearest one within `near`, else "".
func hall_near(at: Vector3) -> String:
	var best := ""
	var best_d := float(cfg["near"])
	for id: String in cfg["halls"]:
		var r: Array = cfg["halls"][id]["rect"]
		var p := Vector2(at.x, at.z)
		var d := p.distance_to(p.clamp(Vector2(r[0], r[2]), Vector2(r[1], r[3])))
		if d <= best_d:
			best = id
			best_d = d
	return best

# One look, `dt` s after the last. Returns what fell ({kind, pos}) or {}.
func step(dt: float, feet: Vector3, watch: Array) -> Dictionary:
	if watch.any(func(w: Dictionary) -> bool: return w["alert"]):
		calm = float(cfg["calmAfter"])
	else:
		calm = maxf(0.0, calm - dt)
	quiet += dt
	machine.step(dt, feet, watch, calm, quiet, rng)
	var hall := hall_near(feet)
	if hall == "" or count >= int(cfg["maxPerRaid"]):
		return {}
	wait = maxf(0.0, wait - dt)
	if wait > 0.0 or calm > 0.0 or machine.busy():
		return {}
	var spots: Array[Vector3] = []
	for s: Array in cfg["halls"][hall]["spots"]:
		var at := Vector3(s[0], float(s[1]) + float(cfg["lift"]), s[2])
		var d := feet.distance_to(at)
		if d >= float(cfg["minDist"]) and d <= float(cfg["maxDist"]) \
				and not watch.any(func(w: Dictionary) -> bool: return (w["pos"] as Vector3).distance_to(at) < float(cfg["guardClear"])):
			spots.append(at)
	if spots.is_empty():
		wait = float(cfg["retry"])
		return {}
	var kinds := Clank.KINDS.filter(func(k: String) -> bool: return k != last_kind)
	var what := {"kind": kinds[rng.randi() % kinds.size()], "pos": spots[rng.randi() % spots.size()]}
	_play(what["kind"], what["pos"])
	count += 1
	quiet = 0.0
	wait = _gap()
	return what

func _play(kind: String, at: Vector3) -> void:
	last_kind = kind
	var jitter := float(cfg["pitchJitter"])
	player_node.stream = Clank.stream(kind)
	player_node.pitch_scale = 1.0 + rng.randf_range(-jitter, jitter)
	player_node.bus = Acoustics.world_bus()  # the hall's echo rings after it
	player_node.global_position = at
	if Sfx.available():
		Acoustics.muffle(player_node)
		player_node.play()

func _gap() -> float:
	return rng.randf_range(float(cfg["gap"][0]), float(cfg["gap"][1]))

func _exit_tree() -> void:
	player_node.stop()
	player_node.stream = null
