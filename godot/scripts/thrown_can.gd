# The empty food tin (#756): a cheap lure you get back. Flies like any throwable (thrown_stone.gd; numbers: data/throwing.json
# ITEMS.tin_can), but where it first hits it does not stop: it hops a few times (each hop a weaker clatter a guard may hear),
# rolls a little and comes to rest as a floor pickup (E). No physics body: the same ray flight as the stone.
class_name ThrownCan
extends ThrownStone

const CanSound := preload("res://scripts/can_sound.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")

signal clattered(pos: Vector3, level: float)   # every knock on the way, the first one too
signal rested(pickup: Node3D)

var _vel := Vector3.ZERO   # after the first hit
var _dir := Vector3.FORWARD   # which way it runs along the ground
var _hop := 0   # how many of the hops are used
var _rolling := -1.0   # seconds of rolling so far; < 0 = still hopping
var _level := 0.0   # loudness of the last clatter

func _init() -> void:
	what = "tin_can"

# The mesh hangs under its own middle, so it tumbles and rolls about its axis and not about the side it lies on in the bag.
func _ready() -> void:
	super._ready()
	var body := MeshInstance3D.new()
	body.mesh = _mesh.mesh
	body.material_override = _mesh.material_override
	body.position.y = -_radius()
	_mesh.mesh = null
	_mesh.add_child(body)

func _land(hit: Dictionary) -> void:
	var normal := hit["normal"] as Vector3
	var run := Vector3(velocity.x, 0.0, velocity.z)
	if normal.y < 0.7:
		run = run.bounce(Vector3(normal.x, 0.0, normal.z).normalized()) if Vector2(normal.x, normal.z).length() > 0.01 else run
	super._land(hit)   # the first knock: noise, sound, land_pos
	_dir = run.normalized() if run.length() > 0.01 else Vector3.FORWARD
	_level = land_level
	clattered.emit(land_pos, land_level)
	_lie_across()
	if normal.y < 0.7:
		_vel = _dir * 0.6   # off a wall: it drops, the next knock is the floor
	else:
		_start_hop()

# On its side, the axis across the way it goes.
func _lie_across() -> void:
	_mesh.rotation = Vector3(0.0, atan2(_dir.x, _dir.z) + PI * 0.5, 0.0)

func _start_hop() -> void:
	var hops := _cfg["hops"] as Array
	if _hop >= hops.size():
		_rolling = 0.0
		return
	var h := hops[_hop] as Array
	_hop += 1
	_vel = _dir * float(h[1]) + Vector3.UP * float(h[0])

func _physics_process(dt: float) -> void:
	if not has_landed:
		super._physics_process(dt)
		return
	_rest += dt
	if global_position.y < -30.0 or _rest > float(_cfg["maxFlightSeconds"]):
		queue_free()   # off the map
	elif _rolling >= 0.0:
		_roll(dt)
	else:
		_bounce(dt)

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WorldLayers.BODY, exclude))

func _bounce(dt: float) -> void:
	_vel.y -= float(_cfg["gravity"]) * dt
	var next := global_position + _vel * dt
	var hit := _ray(global_position, next + Vector3.DOWN * _radius())
	if hit.is_empty():
		global_position = next
		_mesh.rotate_object_local(Vector3.BACK, dt * 12.0)
		return
	var normal := hit["normal"] as Vector3
	global_position = (hit["position"] as Vector3) + normal * _radius()
	if normal.y < 0.7:   # a wall: back off it, weaker
		_vel = _vel.bounce(normal) * 0.35
		_dir = Vector3(_vel.x, 0.0, _vel.z).normalized() if Vector2(_vel.x, _vel.z).length() > 0.01 else _dir
		return
	_lie_across()
	if _hop > 0 or _vel.y < -1.0:
		_clatter(hit)
	_start_hop()

# A later knock: weaker than the one before, whatever floor it is on.
func _clatter(hit: Dictionary) -> void:
	var fade := float(_cfg["fade"])
	var row := Throwing.impact_row(Throwing.surface_of_hit(hit, self))
	var next := minf(_level, _level_of(row)) * fade
	var share := next / maxf(land_level, 0.001)
	_level = next
	if (_cfg["reacts"] as Array).has("guard"):
		Throwing.make_noise(get_tree(), global_position, _level)
	CanSound.play_at(get_tree(), global_position, float(_cfg["volume"]) * share, 1.0 + _rng.randf_range(0.02, 0.2))
	clattered.emit(global_position, _level)

func _roll(dt: float) -> void:
	var secs := float(_cfg["rollSeconds"])
	_rolling += dt
	var speed := float(_cfg["rollSpeed"]) * maxf(0.0, 1.0 - _rolling / secs)
	var next := global_position + _dir * speed * dt
	var floor_hit := _ray(next + Vector3.UP * 0.1, next + Vector3.DOWN * (_radius() + 0.1))
	var blocked := not _ray(global_position, next + _dir * _radius()).is_empty()
	if not blocked and floor_hit.is_empty():   # over an edge: it falls on
		_rolling = -1.0
		_vel = _dir * speed
		return
	if not blocked:
		global_position = (floor_hit["position"] as Vector3) + Vector3.UP * _radius()
		_mesh.rotate_object_local(Vector3.BACK, -speed * dt / _radius())
	if blocked or _rolling >= secs:
		_settle()

# Stopped: it turns into a thing on the floor, the same kind of drop as one thrown out of the bag (saved, and seen by friends).
func _settle() -> void:
	set_physics_process(false)
	# A friend's copy leaves nothing: the thrower's can becomes the pickup, told to the room as a drop.
	if has_meta("from") or not bool(_cfg["pickupAgain"]):
		queue_free()
		return
	var scene := get_parent()
	var place_id: String = get_node("/root/Places").current
	var spawner: Node = null
	for n in scene.find_children("*", "Node3D", true, false):
		if n.get_script() == PickupSpawner and n.place_id == place_id:
			spawner = n
			break
	if spawner == null:   # made before the drop is saved: a new spawner puts out everything saved
		spawner = PickupSpawner.new()
		spawner.name = "Pickups"
		spawner.place_id = place_id
		scene.add_child(spawner)
	var gs := get_node("/root/GameState")
	var bag: Array = gs.state["bag"]
	bag.append(what)   # through bag_drop, which numbers the drop; the bag ends as it was
	var entry: Dictionary = gs.bag_drop(bag.size() - 1, place_id, global_position - Vector3.UP * _radius())
	var pickup: Node3D = spawner.spawn_dropped(entry)
	rested.emit(pickup)
	queue_free()

func _ring(row: Dictionary) -> void:
	CanSound.play_at(get_tree(), land_pos, float(_cfg["volume"]) * clampf(0.35 + 0.65 * float(row["level"]) / 0.6, 0.0, 1.0), 1.0)
