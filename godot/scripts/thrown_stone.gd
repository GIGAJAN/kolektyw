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
var velocity := Vector3.ZERO
var exclude: Array[RID] = []   # the thrower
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
	_mesh = MeshInstance3D.new()
	Throwing.shape_mesh(_mesh, _cfg)
	add_child(_mesh)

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
	velocity.y -= float(_cfg["gravity"]) * dt
	var next := global_position + velocity * dt
	var q := PhysicsRayQueryParameters3D.create(global_position, next, 1, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = next
		_mesh.rotate_x(dt * 9.0)   # tumbling
		_mesh.rotate_z(dt * 5.0)
		return
	_land(hit)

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
		_mesh.rotation = Vector3(0.0, randf() * TAU, 0.0)   # flat on the ground, any which way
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
