# Throwing a stone to lure a guard (#323). A child of the Player (player.gd _setup_interaction), plus static helpers for the rest.
#   Hold the key "throw" (data/controls.json, Q): a stone appears in your hand and is drawn back; the longer you hold, the farther
#   it will fly (THROW.minRange .. maxRange, ~15 m). Let go: the stone leaves your hand in an arc along where you look
#   (thrown_stone.gd). A stone is taken from the bag (item "stone", items.json); no stone, nothing to hold.
#   The key "sausage" (G) does the same with a sausage from the bag (#324, thrown_sausage.gd): same aim, the dog runs to it.
#   Where it lands it makes a noise: Throwing.make_noise() asks every guard (group "guard") to hear_point() it; only the host's
#   guard brains act on it (GuardBrain.is_authority). Numbers: data/throwing.json. Test: test/throwing_test.gd.
# MULTIPLAYER (not built yet in the project): a client's stone would need to tell the host where it landed; for now the thrower's
# own game runs the flight and the noise, and a client's brains do nothing (hear_point is a no-op off the host).
class_name Throwing
extends Node

const GameData := preload("res://scripts/game_data.gd")
const HANDS_LAYER := 1 << 19   # render layer 20: only the hands camera sees it (same value as player.gd)
const ThrownStoneScript := preload("res://scripts/thrown_stone.gd")
const ThrownSausageScript := preload("res://scripts/thrown_sausage.gd")
const KEYS := {"stone": "throw", "sausage": "sausage"}   # what is held -> its input action

signal thrown(stone: Node3D)

var player: CharacterBody3D
var camera: Camera3D
var holding := false
var kind := "stone"    # what is (or was last) in the hand: a KEYS entry
var charge := 0.0      # seconds held
var cfg: Dictionary
var _hand: MeshInstance3D
var _sausage_hand: MeshInstance3D
var _wait_release := false   # the key was already down when a stone became available: ignore it until it is let go

func setup(p: CharacterBody3D, cam: Camera3D) -> void:
	player = p
	camera = cam
	if camera != null:   # set up after _ready (the tests do)
		for h in [_hand, _sausage_hand]:
			if h != null and h.get_parent() == null:
				camera.add_child(h)

func _ready() -> void:
	cfg = GameData.load_data("throwing")["THROW"] as Dictionary
	_hand = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radial_segments = 6
	sph.rings = 4
	sph.radius = 1.0
	sph.height = 2.0
	_hand.mesh = sph
	var sz := cfg["stoneSize"] as Array
	_hand.scale = Vector3(float(sz[0]), float(sz[1]), float(sz[2])) * float(cfg["handScale"])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.CONCRETE_DARK
	mat.roughness = 1.0
	_hand.material_override = mat
	_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand.visible = false
	_hand.layers = HANDS_LAYER
	if camera != null:
		camera.add_child(_hand)   # the hands camera copies the main camera's transform, so it sits in view at the same spot
	var sc: Dictionary = GameData.load_data("throwing")["SAUSAGE"]
	_sausage_hand = MeshInstance3D.new()
	_sausage_hand.mesh = ThrownSausageScript.build_mesh()
	_sausage_hand.material_override = ThrownSausageScript.material()
	_sausage_hand.scale = Vector3.ONE * float(sc["handScale"])
	_sausage_hand.rotation = Vector3(0.0, 0.4, 0.9)   # held by one end, leaning across the view
	_sausage_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sausage_hand.visible = false
	_sausage_hand.layers = HANDS_LAYER
	if camera != null:
		camera.add_child(_sausage_hand)

func _process(delta: float) -> void:
	var down := {}
	for k in KEYS:
		down[k] = InputMap.has_action(KEYS[k]) and Input.is_action_pressed(KEYS[k])
	if not down.values().has(true):
		_wait_release = false
	if holding:
		charge += delta
		_place_hand()
		if not down[kind]:
			release()
		elif not _can_throw():
			cancel()
	elif not _wait_release and _can_throw():
		for k in KEYS:
			if down[k] and begin(k):
				break

# Not while a menu or the bag has the mouse, not on a ladder.
func _can_throw() -> bool:
	if player == null or camera == null:
		return false
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return player.get("ladder_active") != true and player.get("hands_free") != false

func stone_count() -> int:
	return count_of("stone")

func count_of(what: String) -> int:
	var n := 0
	var item := _item_of(what)
	for id in get_node("/root/GameState").state["bag"]:
		if String(id) == item:
			n += 1
	return n

func _item_of(what: String) -> String:
	return String(GameData.load_data("throwing")["SAUSAGE"]["item"] if what == "sausage" else cfg["item"])

# The thing in view for what is held.
func _held() -> MeshInstance3D:
	return _sausage_hand if kind == "sausage" else _hand

# Starts the wind-up. False if there is none of `what` in the bag or you are already winding up.
func begin(what := "stone") -> bool:
	if holding or count_of(what) == 0 or (player != null and player.get("hands_free") == false):
		return false
	kind = what
	holding = true
	charge = 0.0
	_held().visible = true
	_place_hand()
	return true

# 0..1: how far the stone will fly for the time held so far.
func power() -> float:
	return clampf(charge / float(cfg["chargeSeconds"]), 0.0, 1.0)

func cancel() -> void:
	holding = false
	charge = 0.0
	_held().visible = false
	_wait_release = true

# Lets go: takes the held thing out of the bag and sends it flying. Returns it (null if nothing was thrown).
func release() -> Node3D:
	if not holding:
		return null
	var f := power()
	holding = false
	charge = 0.0
	_held().visible = false
	var gs := get_node("/root/GameState")
	var bag: Array = gs.state["bag"]
	var idx := -1
	for i in bag.size():
		if String(bag[i]) == _item_of(kind):
			idx = i
			break
	if idx < 0:
		return null
	gs.bag_remove_at(idx)
	var proj: ThrownStone = ThrownSausageScript.new() if kind == "sausage" else null
	var stone := launch(camera, [player.get_rid()], f, player.global_position.y, proj)
	player.get_parent().add_child(stone)
	stone.global_position = stone.get_meta("start")
	stone.reset_physics_interpolation()  # no streak from the origin on its first tick (#701)
	thrown.emit(stone)
	return stone

# Makes the flying stone (not in the tree yet; its start is in meta "start"): from the camera, along where it looks, `f` 0..1 of the power.
static func launch(cam: Camera3D, exclude: Array[RID], f: float, feet_y: float, proj: ThrownStone = null) -> ThrownStone:
	var c: Dictionary = GameData.load_data("throwing")["THROW"]
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length() < 0.05:   # looking straight up or down: throw along the body's heading
		var b := cam.global_transform.basis
		flat = Vector3(-b.y.x, 0.0, -b.y.z) if fwd.y > 0.0 else Vector3(b.y.x, 0.0, b.y.z)
	flat = flat.normalized()
	var right := Vector3(-flat.z, 0.0, flat.x)
	var elev := clampf(asin(clampf(fwd.y, -1.0, 1.0)) + deg_to_rad(float(c["liftDeg"])), deg_to_rad(float(c["minElevDeg"])), deg_to_rad(float(c["maxElevDeg"])))
	var start := cam.global_position + flat * float(c["spawnForward"]) + right * float(c["spawnRight"]) - Vector3.UP * float(c["spawnDown"])
	var rng := lerpf(float(c["minRange"]), float(c["maxRange"]), f)
	var v := speed_for(rng, elev, start.y - feet_y, float(c["gravity"]))
	var s: ThrownStone = proj if proj != null else ThrownStoneScript.new()
	s.velocity = (flat * cos(elev) + Vector3.UP * sin(elev)) * v
	s.exclude = exclude
	s.set_meta("start", start)
	return s

# The launch speed (m/s) at which a stone thrown at angle `elev` (radians up) from `height` metres above the ground lands `range_m`
# metres away (flat ground, no air). Solved by bisection: the landing distance only grows with speed.
static func speed_for(range_m: float, elev: float, height: float, g: float) -> float:
	var lo := 0.5
	var hi := 60.0
	for i in 40:
		var v := (lo + hi) * 0.5
		var vy := v * sin(elev)
		var x := v * cos(elev) / g * (vy + sqrt(vy * vy + 2.0 * g * maxf(height, 0.0)))
		if x < range_m:
			lo = v
		else:
			hi = v
	return (lo + hi) * 0.5

func _place_hand() -> void:
	var rest := cfg["handRest"] as Array
	var wound := cfg["handWound"] as Array
	var k := power()
	_held().position = Vector3(lerpf(float(rest[0]), float(wound[0]), k), lerpf(float(rest[1]), float(wound[1]), k), lerpf(float(rest[2]), float(wound[2]), k))

# ---- where it lands: floor and noise ----------------------------------------------------------------------------

# The floor name (a stealth.json SURFACES key) at a ray hit: tag on the collider or a parent (4 levels), else a "surface_map" node of
# the place, else concrete. `from` is any node in the tree (to find the group).
static func surface_of_hit(hit: Dictionary, from: Node) -> String:
	var all: Dictionary = GameData.load_data("stealth")["SURFACES"]
	var n: Node = hit.get("collider") as Node
	for _k in 4:
		if n == null:
			break
		if n.has_meta("surface") and all.has(String(n.get_meta("surface"))):
			return String(n.get_meta("surface"))
		n = n.get_parent()
	var pos := hit["position"] as Vector3
	for m in from.get_tree().get_nodes_in_group("surface_map"):
		if m.has_method("surface_at"):
			var s := String(m.call("surface_at", pos))
			if all.has(s):
				return s
	return "concrete"

# The impact row of a floor ({level, sound}); an unknown floor counts as concrete.
static func impact_row(surface: String) -> Dictionary:
	var rows := (GameData.load_data("throwing")["THROW"] as Dictionary)["impact"] as Dictionary
	return (rows[surface] if rows.has(surface) and rows[surface] is Dictionary else rows["concrete"]) as Dictionary

# A noise of `level` (0..1, like the player's own) at `pos`: every guard may hear it. The guard decides (distance, walls).
# Returns how many guards turned to it.
static func make_noise(tree: SceneTree, pos: Vector3, level: float) -> int:
	var n := 0
	for g in tree.get_nodes_in_group("guard"):
		var brain := (g as Node).get_node_or_null("Brain")
		if brain != null and brain.has_method("hear_point") and bool(brain.call("hear_point", pos, level)):
			n += 1
	return n
