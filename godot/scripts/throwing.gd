# Throwing things to lure a guard or a dog (#323, #324, #753). A child of the Player (player.gd _setup_interaction), plus static helpers.
# What can be thrown is data: data/throwing.json ITEMS (stone, sausage, ...), keyed by bag item id; spec() gives one entry.
#   Hold the item's key (data/controls.json; stone Q, sausage G): it appears in your hand and is drawn back; the longer you hold,
#   the farther it will fly (minRange .. maxRange, ~15 m). Let go: it leaves your hand in an arc along where you look
#   (thrown_stone.gd, the flying body). One is taken from the bag; none in the bag, nothing to hold.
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

signal thrown(stone: Node3D)

var player: CharacterBody3D
var camera: Camera3D
var holding := false
var kind := "stone"    # what is (or was last) in the hand: an ITEMS id
var charge := 0.0      # seconds held
var _hands := {}   # ITEMS id -> the thing as seen in the hand
var _wait_release := false   # the key was already down when a stone became available: ignore it until it is let go

# The ITEMS ids, in their "order".
static func ids() -> Array:
	var all: Dictionary = GameData.load_data("throwing")["ITEMS"]
	var out := all.keys()
	out.sort_custom(func(a, b): return float(all[a]["order"]) < float(all[b]["order"]))
	return out

# One throwable: the shared THROW numbers with its own ITEMS entry on top.
static func spec(what: String) -> Dictionary:
	var data := GameData.load_data("throwing")
	var out := (data["THROW"] as Dictionary).duplicate()
	out.merge(data["ITEMS"].get(what, {}) as Dictionary, true)
	return out

# Gives `m` the look of a throwable at its real size (the flying body and the hand share it).
static func shape_mesh(m: MeshInstance3D, s: Dictionary) -> void:
	if String(s.get("mesh", "")) == "sausage":
		m.mesh = ThrownSausageScript.build_mesh()
		m.material_override = ThrownSausageScript.material()
		return
	var sph := SphereMesh.new()
	sph.radial_segments = 6
	sph.rings = 4
	sph.radius = 1.0
	sph.height = 2.0
	m.mesh = sph
	var sz := s["size"] as Array
	m.scale = Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.CONCRETE_DARK
	mat.roughness = 1.0
	m.material_override = mat

func setup(p: CharacterBody3D, cam: Camera3D) -> void:
	player = p
	camera = cam
	if camera != null:   # set up after _ready (the tests do)
		for h: MeshInstance3D in _hands.values():
			if h.get_parent() == null:
				camera.add_child(h)

func _ready() -> void:
	for id in ids():
		_hand_of(id)

# The thing in view for `what`, made on first use.
func _hand_of(what: String) -> MeshInstance3D:
	if not _hands.has(what):
		var s := spec(what)
		var h := MeshInstance3D.new()
		shape_mesh(h, s)
		h.scale *= float(s["handScale"])
		var r := s.get("handRot", [0, 0, 0]) as Array
		h.rotation = Vector3(float(r[0]), float(r[1]), float(r[2]))
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.visible = false
		h.layers = HANDS_LAYER
		if camera != null:
			camera.add_child(h)   # the hands camera copies the main camera's transform, so it sits in view at the same spot
		_hands[what] = h
	return _hands[what]

func _process(delta: float) -> void:
	var down := {}
	var items: Dictionary = GameData.load_data("throwing")["ITEMS"]
	for id in ids():
		var key := String(items[id].get("key", ""))
		down[id] = InputMap.has_action(key) and Input.is_action_pressed(key)
	if not down.values().has(true):
		_wait_release = false
	if holding:
		charge += delta
		_place_hand()
		if not down.get(kind, false):
			release()
		elif not _can_throw():
			cancel()
	elif not _wait_release and _can_throw():
		for id in down:
			if down[id] and begin(id):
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
	return (get_node("/root/GameState").state["bag"] as Array).count(what)

# Starts the wind-up. False if there is none of `what` in the bag or you are already winding up.
func begin(what := "stone") -> bool:
	if holding or not GameData.load_data("throwing")["ITEMS"].has(what) or count_of(what) == 0 or (player != null and player.get("hands_free") == false):
		return false
	kind = what
	holding = true
	charge = 0.0
	_hand_of(kind).visible = true
	_place_hand()
	return true

# 0..1: how far the stone will fly for the time held so far.
func power() -> float:
	return clampf(charge / float(spec(kind)["chargeSeconds"]), 0.0, 1.0)

func cancel() -> void:
	holding = false
	charge = 0.0
	_hand_of(kind).visible = false
	_wait_release = true

# Lets go: takes the held thing out of the bag and sends it flying. Returns it (null if nothing was thrown).
func release() -> Node3D:
	if not holding:
		return null
	var f := power()
	holding = false
	charge = 0.0
	_hand_of(kind).visible = false
	var gs := get_node("/root/GameState")
	var bag: Array = gs.state["bag"]
	var idx := bag.find(kind)
	if idx < 0:
		return null
	gs.bag_remove_at(idx)
	var stone := launch(camera, [player.get_rid()], f, player.global_position.y, kind)
	player.get_parent().add_child(stone)
	stone.global_position = stone.get_meta("start")
	stone.reset_physics_interpolation()  # no streak from the origin on its first tick (#701)
	thrown.emit(stone)
	return stone

# Makes the flying stone (not in the tree yet; its start is in meta "start"): from the camera, along where it looks, `f` 0..1 of the power.
static func launch(cam: Camera3D, exclude: Array[RID], f: float, feet_y: float, what := "stone") -> ThrownStone:
	var c := spec(what)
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
	var s: ThrownStone = ThrownSausageScript.new() if String(c.get("mesh", "")) == "sausage" else ThrownStoneScript.new()
	s.what = what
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
	var s := spec(kind)
	var rest := s["handRest"] as Array
	var wound := s["handWound"] as Array
	var k := power()
	_hand_of(kind).position = Vector3(lerpf(float(rest[0]), float(wound[0]), k), lerpf(float(rest[1]), float(wound[1]), k), lerpf(float(rest[2]), float(wound[2]), k))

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
