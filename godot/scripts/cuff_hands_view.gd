# Your own cuffed hands seen from close while you work on the cuffs (#955): what the pick and the rubbing share. There is no board: the
# hands are the same arms as always (cuff_hand_mesh.gd), drawn by the player's hands camera on its own layer, and one plain line of
# pixel letters says the keys. A view only shows the numbers of its game (wire_pick.gd, cuffs_rub.gd) and never changes them.
# It hangs on the camera, so it outlives its game by half a second: you see the bracelet spring or the chain part, then the hands go.
# While it is up the joined hands of cuffs.gd (and right after, the arms with the torch) are hidden. Numbers: data/cuff_hands.json.
# The two views: cuff_pick_view.gd, cuff_rub_view.gd. Test: test/cuff_hands_test.gd. Pictures: tools/cuff_hands_shot.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const HandMesh := preload("res://scripts/cuff_hand_mesh.gd")
const Steel := preload("res://scripts/cuff_steel.gd")
const Art := preload("res://scripts/cuff_hands_art.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const LAYER := 1 << 19       # the hands camera's layer (same value as player.gd)
const GROUP := "cuff_hands_view"
const HINT_ABOVE := 20.0     # screen px from the bottom of the window, as cuffs.gd

var cfg: Dictionary          # this game's part of the numbers
var all: Dictionary
var game: Node               # wire_pick.gd or cuffs_rub.gd
var cuffs: Node              # cuffs.gd, null in tools and tests
var camera: Node3D
var ended := ""              # "" while the game runs, then "opened", "broke" or "stopped"
var age := 0.0
var since := 0.0             # seconds since it ended
var left: Node3D
var right: Node3D
var jaws := []               # of the left and the right bracelet
var skin: ShaderMaterial     # of the right hand: its finger tips redden
var links: MultiMesh
var steel: StandardMaterial3D
var _lamp: OmniLight3D
var _rng := RandomNumberGenerator.new()

## The view of a running game, or null where nothing can be seen (tests, a headless host).
static func open(view: GDScript, for_game: Node, hint: String) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return null
	var c: Node = for_game.get_parent()
	var cam: Camera3D = c.get("camera") if c != null else null
	if cam == null:
		return null
	for old in cam.get_tree().get_nodes_in_group(GROUP):   # still putting the last one away
		old.free()
	var v: Node3D = view.new()
	v.set("game", for_game)
	v.set("cuffs", c)
	v.set("camera", cam)
	cam.add_child(v)
	var words := HudPixel.new()
	words.layer = 2
	for_game.add_child(words)
	var line := words.words(Palette.PAPER)
	words.put(line, hint, words.pic.x * 0.5, 0.0, 0, true)
	line.position.y = floorf(words.pic.y - words.units(Vector2(0, HINT_ABOVE)).y - line.size.y)
	return v

func _init(part: String) -> void:
	all = GameData.load_data("cuff_hands")
	cfg = all[part]
	add_to_group(GROUP)
	_rng.seed = 955
	steel = matte("steel")
	skin = HandMesh.skin()

func _ready() -> void:
	build()
	_lamp = OmniLight3D.new()
	_lamp.omni_range = float(all["light"]["range"])
	_lamp.light_specular = 0.0
	_lamp.light_cull_mask = LAYER
	_lamp.layers = LAYER
	_lamp.position = v3(all["light"]["at"])
	if get_parent() != null:
		get_parent().add_child.call_deferred(_lamp)   # it stays where it is while the hands come up
	tree_exiting.connect(_put_out)
	_hide_others()
	step(0.0)

func _put_out() -> void:
	if is_instance_valid(_lamp):
		_lamp.queue_free()

## The two views put their things here; place() moves them, every frame and after every step.
func build() -> void:
	pass

func place(_dt: float) -> void:
	pass

func show_end() -> float:
	return 0.0

## The game is over: "opened", "broke" or "stopped" (the first word counts).
func end(how: String) -> void:
	if ended == "":
		ended = how

func _process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	age += dt
	if ended == "" and not is_instance_valid(game):
		end("stopped")
	if ended != "":
		since += dt
	place(dt)
	var up := smoothstep(0.0, float(all["raise"]), age)
	var gone := smoothstep(0.0, float(all["drop"]), since - (show_end() if ended != "stopped" else 0.0))
	position = Vector3(0.0, -float(all["below"]) * (1.0 - up + gone), 0.0)
	if _lamp != null and camera != null:
		var torch := camera.get_node_or_null("Flashlight") as Light3D
		var lit := torch != null and torch.visible
		_lamp.light_color = Palette.FLASHLIGHT if lit else Palette.DAYLIGHT_COLD
		_lamp.light_energy = float(all["light"]["torch" if lit else "dark"])
	_hide_others()
	if ended != "" and gone >= 1.0:
		_leave()

# The joined hands of the cuffed state and the arms with the torch wait until these hands are gone.
func _hide_others() -> void:
	if cuffs == null or not is_instance_valid(cuffs):
		return
	if bool(cuffs.get("grabbed")):   # a guard has you again: his scene shows your hands
		if ended != "":
			queue_free()
		return
	var joined := cuffs.get("_hands") as Node3D
	if joined != null:
		joined.visible = false
	if ended != "" and bool(cuffs.get("hands_free")):
		_arms(false)

func _arms(on: bool) -> void:
	var player: Node = cuffs.get("player")
	if player != null and player.has_method("show_arms"):
		player.call("show_arms", on)

func _leave() -> void:
	if cuffs != null and is_instance_valid(cuffs) and not bool(cuffs.get("grabbed")):
		if bool(cuffs.get("cuffed")):
			var joined := cuffs.get("_hands") as Node3D
			if joined != null:
				joined.visible = true
		else:
			_arms(true)
	queue_free()

# ---- building blocks ----

static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func matte(sheet: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(Art.DIR + sheet + ".png") as Texture2D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.85
	m.metallic_specular = 0.12
	return m

func thing(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.layers = LAYER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func many(parent: Node3D, mesh: Mesh, mat: Material, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.layers = LAYER
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -0.6, Vector3.ONE * 1.2)
	parent.add_child(n)
	return mm

# A hand with its sleeve and its bracelet; moved as one piece.
func cuffed_hand(parent: Node3D, side: String, mat: Material) -> Node3D:
	var pose: Dictionary = (cfg["leftHand" if side == "L" else "rightHand"] as Dictionary).duplicate()
	pose["thumb"] = (pose.get("thumbDeg", []) as Array).map(func(a: Array) -> Vector3: return v3(a))
	var n := Node3D.new()
	parent.add_child(n)
	thing(n, HandMesh.mesh(side, pose), mat)
	var ring := Node3D.new()
	ring.name = "Ring"
	n.add_child(ring)
	var m := side_sign(side)
	thing(ring, Steel.body(m), steel)
	jaws.append(thing(ring, Steel.jaw(m), steel))
	return n

static func side_sign(side: String) -> float:
	return 1.0 if side == "L" else -1.0

# How a hand is turned: where its fingers point and where its back looks.
static func turned(fingers: Vector3, back: Vector3) -> Basis:
	var y := fingers.normalized()
	var z := back.slide(y).normalized()
	return Basis(y.cross(z), y, z)

# The toothed arm swung out of its lock by so many degrees.
func swing_jaw(i: int, deg: float) -> void:
	var m := 1.0 if i == 0 else -1.0
	var h := Steel.hinge(m)
	(jaws[i] as Node3D).transform = Transform3D(Basis.IDENTITY, h) * Transform3D(Basis(Vector3.UP, deg_to_rad(-deg * m)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -h)

func eye_of(hand: Node3D, m: float) -> Vector3:
	return hand.transform * (hand.get_node("Ring") as Node3D).transform * Steel.eye(m)

# A link at `at` lying along `along`; every second one is turned over.
static func link_at(i: int, at: Vector3, along: Vector3) -> Transform3D:
	var x := along.normalized()
	var z := (Vector3.BACK if absf(x.z) < 0.9 else Vector3.UP).slide(x).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.RIGHT, (PI * 0.5 if i % 2 == (Steel.LINKS / 2) % 2 else 0.0) + sin(i * 2.7) * 0.16), at)
