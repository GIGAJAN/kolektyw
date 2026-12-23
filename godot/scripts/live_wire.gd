# The live contact wire of depot 6 (#768): the low wire over the wagons on the siding. Near it you hear it crackle (and
# read so, once a raid); at the edge it arcs to your hands; touching it ends your raid through the normal knock-out
# (player_health.gd burn(), raid_run.gd knocked_out). Only the player of this machine is measured (each in a room their
# own). Where it hangs: data/depot6/catenary.json ("live"); numbers: data/health.json WIRE. Test: test/live_wire_test.gd.
extends Node3D

const Acoustics := preload("res://scripts/acoustics.gd")
const GameData := preload("res://scripts/game_data.gd")
const Caption := preload("res://scripts/world_caption.gd")
const BoxSet := preload("res://scripts/fuse_box_set.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Zap := preload("res://scripts/fuse_box_sound.gd")
const Crackle := preload("res://scripts/live_wire_sound.gd")
const LimpSound := preload("res://scripts/limp_sound.gd")
const Throwing := preload("res://scripts/throwing.gd")
const NightGate := preload("res://scripts/night_gate.gd")

var closeness := 0.0     # 0 = silent, 1 = at the wire (the crackle follows it; tests read it)
var warned := 0          # how often the warning was shown (once a raid)
var burns := 0
var touched := false
var sparks := 0          # night sparks so far

var _cfg: Dictionary
var _segments: Array
var _points: Array[Vector3] = []   # where the live wire hangs on its insulators
var _player: CharacterBody3D
var _cool := 0.0
var _caption: Caption
var _caption_left := 0.0
var _crackle: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _spark: Node3D
var _spark_left := 0
var _spark_wait := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "LiveWire"

func _ready() -> void:
	_cfg = GameData.load_data("health")["WIRE"]
	_segments = Depot6Catenary.live_segments()
	for l: Dictionary in Depot6Catenary.layout()["lines"]:
		if l["live"]:
			for p: Dictionary in l["points"]:
				if not p["dead"]:
					_points.append(p["contact"])
	_rng.randomize()
	_spark_wait = _rng.randf_range(_cfg["sparkEvery"][0], _cfg["sparkEvery"][1])
	if Sfx.available():
		_crackle = _loop(Crackle.crackle(), 3.0, float(_cfg["warnM"]) * 2.0)
		_hum = _loop(Zap.stream("hum"), 1.0, float(_cfg["humRangeM"]))

func _loop(stream: AudioStream, unit: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.unit_size = unit
	p.max_distance = reach
	p.volume_db = -80.0
	p.autoplay = true
	p.bus = Acoustics.world_bus()
	add_child(p)
	Acoustics.muffle(p, true)  # it moves along the wire: checked again where it is now
	return p

# The nearest piece of wire to `at`, sideways: {at: point on the wire, flat: horizontal distance}. {} with no live wire.
func nearest(at: Vector3) -> Dictionary:
	var best := {}
	var flat := Vector2(at.x, at.z)
	for s: Array in _segments:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var a2 := Vector2(a.x, a.z)
		var b2 := Vector2(b.x, b.z)
		var on := Geometry2D.get_closest_point_to_segment(flat, a2, b2)
		var d := flat.distance_to(on)
		if best.is_empty() or d < float(best["flat"]):
			var k := on.distance_to(a2) / maxf(a2.distance_to(b2), 1e-6)
			best = {"at": Vector3(on.x, lerpf(a.y, b.y, k), on.y), "flat": d}
	return best

func _physics_process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		return
	if _player.process_mode == Node.PROCESS_MODE_DISABLED:  # knocked out: nothing more happens to you
		return
	var feet := _player.global_position
	var near := nearest(feet)
	if near.is_empty():
		return
	var wire: Vector3 = near["at"]
	var height := ((_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).height
	var from_head := wire.distance_to(feet + Vector3.UP * height)
	_listen(wire, from_head)
	var up := wire.y - feet.y
	if up < float(_cfg["handsFromM"]) or up > height + float(_cfg["overHeadM"]):
		return  # over your head (crouching) or under your hands
	var flat: float = near["flat"]
	if flat <= float(_cfg["touchM"]):
		_touch(wire)
	elif flat <= float(_cfg["edgeM"]) and _cool <= 0.0:
		_burn(wire)

func _listen(wire: Vector3, from_head: float) -> void:
	var warn := float(_cfg["warnM"])
	closeness = clampf(1.0 - from_head / warn, 0.0, 1.0)
	if _crackle != null:
		_crackle.global_position = wire
		_crackle.volume_db = Sfx.db(float(_cfg["crackleVolume"]) * closeness) if closeness > 0.0 else -80.0
		_hum.global_position = wire
		_hum.volume_db = Sfx.db(float(_cfg["humVolume"]))
	if closeness > 0.0 and warned == 0:
		warned += 1
		var c: Dictionary = _cfg["caption"]
		_caption = Caption.new()
		add_child(_caption)
		_caption.setup(c)
		_caption.write("", "", String(c["text"]))
		_caption_left = float(c["seconds"])

# The arc jumps to your hands: flash, crack, the guards hear it, your arms take it.
func _burn(wire: Vector3) -> void:
	burns += 1
	_cool = float(_cfg["burnCooldownS"])
	_arc(wire)
	_shove(wire)
	LimpSound.play(self, "grunt", 1.0)
	var health: Node = _player.get("health")
	health.burn("arms", float(_cfg["burnArms"]), String(_cfg["burnLine"]))

# You took hold of it: everything your legs and arms had, so the normal knock-out ends the raid (#765).
func _touch(wire: Vector3) -> void:
	if touched:
		return
	touched = true
	_arc(wire)
	_shove(wire)
	var health: Node = _player.get("health")
	health.burn("arms", float(health.max_hp("arms")) + float(health.max_hp("legs")), String(_cfg["burnLine"]))

func _arc(wire: Vector3) -> void:
	_flash(wire, float(_cfg["flashEnergy"]), float(_cfg["flashRangeM"]), float(_cfg["flashScale"]))
	if Sfx.available():
		var p := AudioStreamPlayer3D.new()
		p.stream = Zap.stream("crack")
		p.volume_db = Sfx.db(float(_cfg["crackVolume"]))
		p.unit_size = 4.0
		p.finished.connect(p.queue_free)
		add_child(p)
		p.global_position = wire
		p.bus = Acoustics.world_bus()
		Acoustics.muffle(p)
		p.play()
	Throwing.make_noise(get_tree(), wire, float(_cfg["noise"]))

# Thrown back from the wire, but never off the roof you stand on: only where there is still floor at your height.
func _shove(wire: Vector3) -> void:
	var away := _player.global_position - wire
	away.y = 0.0
	if away.length() < 0.05:
		return
	var step := away.normalized() * float(_cfg["shoveM"])
	var to := _player.global_position + step
	var ray := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.3, to + Vector3.DOWN * 0.3, 1, [_player.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_player.move_and_collide(step)

func _flash(at: Vector3, energy: float, reach: float, size: float) -> void:
	if _spark != null:
		_spark.queue_free()
	_spark = BoxSet.spark(Vector3.ZERO, energy, reach)
	_spark.position = at
	_spark.scale = Vector3.ONE * size
	add_child(_spark)
	_spark_left = int(_cfg["sparkFrames"])

func _process(delta: float) -> void:
	if _spark != null:
		_spark_left -= 1
		if _spark_left <= 0:
			_spark.queue_free()
			_spark = null
	if _caption_left > 0.0:
		_caption_left -= delta
		if _caption_left <= 0.0:
			_caption.visible = false
	_spark_wait -= delta
	if _spark_wait > 0.0 or _points.is_empty():
		return
	_spark_wait = _rng.randf_range(_cfg["sparkEvery"][0], _cfg["sparkEvery"][1])
	var gs := get_node("/root/GameState")
	if NightGate.daylight(int(gs.state["day"]), float(gs.state["minutes"])) < 0.5:  # at night an insulator spits now and then
		sparks += 1
		_flash(_points[_rng.randi() % _points.size()], float(_cfg["sparkEnergy"]), float(_cfg["sparkRangeM"]), float(_cfg["sparkScale"]))
