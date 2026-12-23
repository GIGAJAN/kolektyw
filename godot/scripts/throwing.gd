# Throwing things to lure a guard or a dog (#323, #324, #753). A child of the Player (player.gd _setup_interaction), plus static helpers.
# What can be thrown is data: data/throwing.json ITEMS (stone, sausage, ...), keyed by bag item id; spec() gives one entry.
#   One key (#754, "throw" in data/controls.json, G): hold it and the selected kind appears in your hand and is drawn back; the
#   longer you hold, the farther it will fly (minRange .. maxRange, ~15 m). Let go: it leaves your hand in an arc along where you
#   look (thrown_stone.gd, the flying body). One is taken from the bag; nothing to throw in the bag, the key does nothing.
#   While held: mouse wheel (one notch = one step) or "throw_next" (Q) = next kind you carry, in "order", the wind-up stays;
#   right mouse button = put it away. The choice is saved (GameState "throwKind"); when it runs out the next carried one is taken.
#   Where it lands it makes a noise: Throwing.make_noise() asks every guard (group "guard") to hear_point() it; only the host's
#   guard brains act on it (GuardBrain.is_authority). Numbers: data/throwing.json. Test: test/throwing_test.gd.
# MULTIPLAYER (#759): in a joint raid the start of the flight goes to the others (net_loot.gd), each flies his own copy; only the
# host's brains act on it (hear_point, lure and stagger are no-ops off the host). Test: test/net_throw_test.gd.
class_name Throwing
extends Node

const GameData := preload("res://scripts/game_data.gd")
const HANDS_LAYER := 1 << 19   # render layer 20: only the hands camera sees it (same value as player.gd)
const ThrownStoneScript := preload("res://scripts/thrown_stone.gd")
const ThrownSausageScript := preload("res://scripts/thrown_sausage.gd")
const ThrownBottleScript := preload("res://scripts/thrown_bottle.gd")
const ThrownCanScript := preload("res://scripts/thrown_can.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")

signal thrown(stone: Node3D)

var player: CharacterBody3D
var camera: Camera3D
var holding := false
var kind := "stone"    # what is (or was last) in the hand: an ITEMS id
var charge := 0.0      # seconds held
var aim_rng := RandomNumberGenerator.new()   # hurt arms' scatter (#766); a test sets its seed
var _since_step := 1.0   # seconds since the last wheel step (THROW.wheelDebounce)
var _hands := {}   # ITEMS id -> the thing as seen in the hand
var _wait_release := false   # the key was already down when a stone became available: ignore it until it is let go
var net_loot: Node = null   # tests only: a NetLoot instead of the Net autoload's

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
	if String(s.get("mesh", "")) == "bottle":
		m.mesh = ThrownBottleScript.build_mesh()
		m.material_override = SackItems.material()
		return
	if String(s.get("mesh", "")) == "can":   # the bag's model, so it is one tin everywhere (#756)
		m.mesh = SackItems.mesh_of("tin_can")
		m.material_override = SackItems.material()
		return
	if String(s.get("mesh", "")) == "stone":   # the bag's lump of rubble (#837), about its own middle
		m.mesh = SackItems.mesh_of("stone_held")
		m.material_override = SackItems.material()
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
	_since_step += delta
	var down := InputMap.has_action("throw") and Input.is_action_pressed("throw")
	if not down:
		_wait_release = false
	if holding:
		charge += delta
		_place_hand()
		if not down:
			release()
		elif not _can_throw():
			cancel()
	elif down and not _wait_release and _can_throw():
		begin()

# Wheel, right button and Q only mean something with a thing in the hand. _input, so no HUD control can eat the mouse first.
func _input(event: InputEvent) -> void:
	if not holding:
		return
	var b := event as InputEventMouseButton
	if b != null and b.pressed:
		if b.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
		elif b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			# a touchpad sends a burst for one swipe: one step per short while
			if _since_step >= float((GameData.load_data("throwing")["THROW"] as Dictionary)["wheelDebounce"]):
				_since_step = 0.0
				switch_kind(1 if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventKey and InputMap.has_action("throw_next") and event.is_action_pressed("throw_next"):
		switch_kind(1)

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

# The remembered kind, or if none of it is left, the next carried one after it in "order". "" with nothing to throw.
func selected() -> String:
	var want := String(get_node("/root/GameState").state["throwKind"])
	return want if count_of(want) > 0 else _carried_after(want, 1)

# The first kind you carry going `step` (+1 / -1) along "order" from `from`; "" if you carry none.
func _carried_after(from: String, step: int) -> String:
	var all := ids()
	var at := all.find(from)
	if at < 0:
		at = -1 if step > 0 else 0
	for i in all.size():
		var id := String(all[posmod(at + step * (i + 1), all.size())])
		if count_of(id) > 0:
			return id
	return ""

# Another thing into the hand, the wind-up as it was.
func switch_kind(step: int) -> void:
	var next := _carried_after(kind, step)
	if not holding or next == "" or next == kind:
		return
	_hand_of(kind).visible = false
	_take(next)

func _take(what: String) -> void:
	kind = what
	get_node("/root/GameState").state["throwKind"] = what
	_hand_of(kind).visible = true
	_place_hand()

# Starts the wind-up with `what` ("" = the selected kind). False if there is none in the bag or you are already winding up.
func begin(what := "") -> bool:
	if what == "":
		what = selected()
	if holding or not GameData.load_data("throwing")["ITEMS"].has(what) or count_of(what) == 0 or (player != null and player.get("hands_free") == false):
		return false
	holding = true
	charge = 0.0
	_take(what)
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
	var left := selected()
	if left != "":   # the last one gone: the next carried kind is already chosen
		gs.state["throwKind"] = left
	var health: Node = player.get_node_or_null("Health")
	var reach := 1.0 if health == null else float(health.throw_range_factor())  # hurt arms (#766)
	var stone := launch(camera, [player.get_rid()], f, player.global_position.y, kind, reach)
	if health != null:
		stone.velocity = spread(stone.velocity, float(health.spread_deg()))  # an unsteady hand (vodka, #786)
		stone.velocity = spread(stone.velocity, float(health.throw_spread_deg()), aim_rng)
	player.get_parent().add_child(stone)
	stone.global_position = stone.get_meta("start")
	stone.reset_physics_interpolation()  # no streak from the origin on its first tick (#701)
	var loot := NetLoot.shared(self)
	if loot != null:   # a friend sees it fly too (after add_child: the velocity is final now)
		loot.send_throw(stone, player.global_position)
	thrown.emit(stone)
	return stone

# `v` turned off its line by a random angle of up to `deg` degrees, any way round, evenly over the cone.
static func spread(v: Vector3, deg: float, rng: RandomNumberGenerator = null) -> Vector3:
	if deg <= 0.0:
		return v
	var side := v.cross(Vector3.UP if absf(v.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	side = side.rotated(v.normalized(), (randf() if rng == null else rng.randf()) * TAU)
	return v.rotated(side, deg_to_rad(deg) * sqrt(randf() if rng == null else rng.randf()))

# Makes the flying stone (not in the tree yet; its start is in meta "start"): from the camera, along where it looks, `f` 0..1 of the power.
static func launch(cam: Camera3D, exclude: Array[RID], f: float, feet_y: float, what := "stone", reach := 1.0) -> ThrownStone:
	var c := spec(what)
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length() < 0.05:   # looking straight up or down: throw along the body's heading
		var b := cam.global_transform.basis
		flat = Vector3(-b.y.x, 0.0, -b.y.z) if fwd.y > 0.0 else Vector3(b.y.x, 0.0, b.y.z)
	flat = flat.normalized()
	var right := Vector3(-flat.z, 0.0, flat.x)
	var rng := lerpf(float(c["minRange"]), float(c["maxRange"]), f) * reach
	var elev := clampf(asin(clampf(fwd.y, -1.0, 1.0)) + deg_to_rad(float(c["liftDeg"])), deg_to_rad(float(c["minElevDeg"])), deg_to_rad(float(c["maxElevDeg"])))
	var start := cam.global_position + flat * float(c["spawnForward"]) + right * float(c["spawnRight"]) - Vector3.UP * float(c["spawnDown"])
	# It leaves the hand beside your eyes (#837): turned in by that much, so that where it lands is on the line you look along.
	flat = flat.rotated(Vector3.UP, asin(clampf(float(c["spawnRight"]) / rng, -0.5, 0.5)))
	var v := speed_for(rng, elev, start.y - feet_y, float(c["gravity"]))
	var s := body_of(what)
	s.flight_seed = randi()
	s.velocity = (flat * cos(elev) + Vector3.UP * sin(elev)) * v
	s.exclude = exclude
	s.set_meta("start", start)
	return s

# The flying body for `what`, not yet aimed (launch() here, a friend's copy in net_loot.gd).
static func body_of(what: String) -> ThrownStone:
	var scripts := {"sausage": ThrownSausageScript, "bottle": ThrownBottleScript, "can": ThrownCanScript}
	var s: ThrownStone = scripts.get(String(spec(what).get("mesh", "")), ThrownStoneScript).new()
	s.what = what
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
