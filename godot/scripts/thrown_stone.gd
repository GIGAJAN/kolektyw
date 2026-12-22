# A stone in the air (#323): flies in an arc (straight maths, no physics body), lands where a ray between two steps hits something,
# rings out (stone_sound.gd) and makes a NOISE that guards may hear (Throwing.make_noise -> GuardBrain.hear_point).
# How loud depends on the floor it hit (data/throwing.json THROW.impact): metal carries far, grass almost nowhere.
# Which floor: a "surface" tag on the collider or one of its parents (same tags as player_stealth.gd), else a node of the group
# "surface_map" that knows the place (depot 6: depot6_surface.gd), else concrete.
class_name ThrownStone
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const StoneSound := preload("res://scripts/stone_sound.gd")

signal landed(pos: Vector3, surface: String, level: float)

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
	_cfg = GameData.load_data("throwing")["THROW"] as Dictionary
	_mesh = MeshInstance3D.new()
	_shape(_mesh)
	add_child(_mesh)

# What it looks like (the sausage, thrown_sausage.gd, has its own).
func _shape(m: MeshInstance3D) -> void:
	var sph := SphereMesh.new()
	sph.radial_segments = 6
	sph.rings = 4
	sph.radius = 1.0
	sph.height = 2.0
	m.mesh = sph
	var sz := _cfg["stoneSize"] as Array
	m.scale = Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.CONCRETE_DARK
	mat.roughness = 1.0
	m.material_override = mat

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
	Throwing.make_noise(get_tree(), land_pos, land_level)
	landed.emit(land_pos, land_surface, land_level)

# How far above the hit it comes to rest.
func _radius() -> float:
	return float((_cfg["stoneSize"] as Array)[1])

# The noise a guard may hear, 0..1.
func _level_of(row: Dictionary) -> float:
	return float(row["level"])

func _ring(row: Dictionary) -> void:
	StoneSound.play_at(get_tree(), String(row["sound"]), land_pos, float(_cfg["volume"]) * clampf(0.35 + 0.65 * land_level, 0.0, 1.0))
