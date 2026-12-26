# A thrown thing in the air (#323, #753): the stone, and the base of every other throwable. Flies in an arc (straight maths, no
# physics body), lands where a ray between two steps hits something, rings out (stone_sound.gd), makes a NOISE that guards may hear
# (Throwing.make_noise -> GuardBrain.hear_point) and may lure the nearest dog (DogBrain.lure).
# Everything about the thing (`what`) comes from its entry in data/throwing.json ITEMS.
# How loud depends on the floor it hit (THROW.impact) and the item's loudness: metal carries far, grass almost nowhere.
# Which floor: a "surface" tag on the collider or one of its parents (same tags as player_stealth.gd), else a node of the group
# "surface_map" that knows the place (depot 6: depot6_surface.gd), else concrete.
class_name ThrownStone
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const StoneSound := preload("res://scripts/stone_sound.gd")

signal landed(pos: Vector3, surface: String, level: float)

var what := "stone"   # the ITEMS id; set before it enters the tree
var lured: Node = null   # the dog that went for it
var struck_dog: Node = null   # the loose dog it hit on the way (#770)
var velocity := Vector3.ZERO
var exclude: Array[RID] = []   # the thrower (a friend's copy, meta "from": my own player, net_loot.gd)
var flight_seed := 0   # the same on both sides of a joint raid: what is left to chance (how it comes to lie)
var _rng := RandomNumberGenerator.new()
var has_landed := false
var land_pos := Vector3.ZERO
var land_surface := ""
var land_level := 0.0
var _cfg: Dictionary
var _age := 0.0
var _rest := 0.0
var _mesh: MeshInstance3D

func _ready() -> void:
	_cfg = Throwing.spec(what)
	_rng.seed = flight_seed
	_mesh = MeshInstance3D.new()
	Throwing.shape_mesh(_mesh, _cfg)
	add_child(_mesh)
	_aim_down_at_dog()

func _physics_process(dt: float) -> void:
	if has_landed:
		_rest += dt
		if _rest >= float(_cfg["restSeconds"]):
			queue_free()
		return
	_age += dt
	if _age >= float(_cfg["maxFlightSeconds"]) or global_position.y < -30.0:
		queue_free()   # thrown off the map: nobody hears it
		return
	_hit_dog(dt)
	velocity.y -= float(_cfg["gravity"]) * dt
	var next := global_position + velocity * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, next, WorldLayers.BODY, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = next
		_mesh.rotate_x(dt * 9.0)   # tumbling
		_mesh.rotate_z(dt * 5.0)
		return
	_land(hit)

# Through a loose dog (#770): it yelps and backs off, and the thing drops at its feet. Not for what a dog eats.
func _hit_dog(dt: float) -> void:
	if struck_dog != null or (_cfg.get("reacts", []) as Array).has("dog"):
		return
	var to := global_position + velocity * dt
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, WorldLayers.BODY, exclude))
	if not wall.is_empty():
		to = wall["position"]   # not through a wall
	for d in get_tree().get_nodes_in_group("dog"):
		var dog := d as DogBrain
		if dog == null or dog.state != "loose":
			continue
		var bite: Dictionary = dog.cfg["bite"]
		var centre := dog.global_position + Vector3.UP * float(bite["hitHeight"])
		var r := float(bite["hitRadius"])
		if (global_position.distance_to(centre) <= r or not Geometry3D.segment_intersects_sphere(global_position, to, centre, r).is_empty()) and dog.struck():
			struck_dog = dog
			velocity = Vector3(velocity.x * 0.15, minf(velocity.y, 0.0), velocity.z * 0.15)
			return

# A lob cannot hit a dog at your legs (it leaves your hand going up): looking down at a loose dog that close, you throw AT it.
func _aim_down_at_dog() -> void:
	# A friend's copy (meta "from") arrives with his aim already in the velocity.
	if exclude.is_empty() or has_meta("from") or not has_meta("start") or (_cfg.get("reacts", []) as Array).has("dog"):
		return
	var thrower := instance_from_id(PhysicsServer3D.body_get_object_instance_id(exclude[0])) as Node3D
	var speed := velocity.length()
	var low := float(Throwing.spec(what)["minElevDeg"]) + 0.5
	if thrower == null or speed < 0.1 or rad_to_deg(asin(clampf(velocity.y / speed, -1.0, 1.0))) > low:
		return
	for d in get_tree().get_nodes_in_group("dog"):
		var dog := d as DogBrain
		if dog == null or dog.state != "loose":
			continue
		var bite: Dictionary = dog.cfg["bite"]
		var flat := Vector3(dog.global_position.x - thrower.global_position.x, 0.0, dog.global_position.z - thrower.global_position.z)
		if flat.length() > float(bite["pointBlank"]) or Vector3(velocity.x, 0.0, velocity.z).normalized().dot(flat.normalized()) < 0.8:
			continue
		var line: Vector3 = dog.global_position + Vector3.UP * float(bite["hitHeight"]) - (get_meta("start") as Vector3)
		var t := line.length() / speed
		velocity = line / t + Vector3.UP * float(_cfg["gravity"]) * t * 0.5
		return

func _land(hit: Dictionary) -> void:
	has_landed = true
	var normal := hit["normal"] as Vector3
	global_position = (hit["position"] as Vector3) + normal * _radius()
	land_pos = global_position
	land_surface = Throwing.surface_of_hit(hit, self)
	var row := Throwing.impact_row(land_surface)
	land_level = _level_of(row)
	_ring(row)
	var reacts := _cfg.get("reacts", []) as Array
	if reacts.has("guard"):
		Throwing.make_noise(get_tree(), land_pos, land_level)
	landed.emit(land_pos, land_surface, land_level)
	if bool(_cfg.get("landsFlat", false)):
		_mesh.rotation = Vector3(0.0, _rng.randf() * TAU, 0.0)   # flat on the ground, any which way
	if reacts.has("dog"):
		_lure_dog()

# How far above the hit it comes to rest.
func _radius() -> float:
	return float(_cfg["radius"]) if _cfg.has("radius") else float((_cfg["size"] as Array)[1])

# The noise a guard may hear, 0..1.
func _level_of(row: Dictionary) -> float:
	var loud := _cfg["loudness"] as Dictionary
	return maxf(float(row["level"]) * float(loud["factor"]), float(loud["min"]))

func _ring(row: Dictionary) -> void:
	var sound := String(_cfg["sound"])
	var volume := float(_cfg["volume"])
	if sound == "floor":   # the floor picks the sound, and a loud floor rings louder
		sound = String(row["sound"])
		volume *= clampf(0.35 + 0.65 * land_level, 0.0, 1.0)
	StoneSound.play_at(get_tree(), sound, land_pos, volume)

# The nearest dog within its own reach (data/dog.json) goes for it.
func _lure_dog() -> void:
	var best: Node3D = null
	var near := INF
	for d in get_tree().get_nodes_in_group("dog"):
		var dog := d as DogBrain
		if dog == null:
			continue
		var dist := dog.global_position.distance_to(land_pos)
		if dist < near and dist <= float(dog.cfg["sausageRange"]):
			near = dist
			best = dog
	if best != null and (best as DogBrain).lure(land_pos):
		lured = best
