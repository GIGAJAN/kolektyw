# The guard's dog as a model (#542), boxes and cylinders only, ported 1:1 from createDog() / animateDog() in src/raid/dogModel.js.
# Old and lean, ribs showing, one ear up and one folded. No movement, no senses: the dog's brain (dog_brain.gd) moves the node
# and calls play(). Same pattern as railway_guard.gd (model + poses as code, a few numbers in data/dog.json "MODEL").
#   play(mode)        idle | walk | run | sniff | bark | snarl | bite | lie     (unknown names are ignored)
#   advance(dt)       one animation step (_process calls it; tests call it by hand)
#   collar_position() world position of the collar ring, where the lead is tied
#   mode              the current mode
# FORWARD IS -Z (Godot's forward), like the guard: the JS dog also looked down -Z, so nothing is turned. Feet stand at y = 0.
# Hierarchy: DogModel -> body -> trunk, ribs, haunch, legs[0..3] (pivots at the shoulders / hips), headPivot (neck, head, muzzle,
# nose, eyes, ears, collar), tailPivot. Colours: Palette DOG_COAT, DOG_MUZZLE (+ the guard's boots, belt and brass).
class_name DogModel
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const G := preload("res://scripts/npc/guard_gfx.gd")

const MODES := ["idle", "walk", "run", "sniff", "bark", "snarl", "bite", "lie"]

var mode := "idle"
var speed_scale := 1.0   # how fast the legs go (1 = the base rate for the mode)

var _cfg: Dictionary
var _parts := {}
var _phase := randf() * TAU
var _breath := 0.0
var _bark_t := 0.0
var _bite_t := 0.0    # seconds into the lunge (#770)
var _lunge_s := 0.35
var _draw_end := 0.0   # set_draw_range(); 0 = drawn at any distance
var _draw_margin := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed in _process; the walker above is interpolated (#701)
	_cfg = (GameData.load_data("dog")["MODEL"] as Dictionary)
	_lunge_s = float(GameData.load_data("dog")["DOG"]["bite"]["lungeSeconds"])
	_build()
	G.set_draw_range(self, _draw_end, _draw_margin)
	_apply(0.0)

func _build() -> void:
	var body := Node3D.new()
	body.name = "body"
	add_child(body)
	var coat := Palette.DOG_COAT
	var pale := Palette.DOG_MUZZLE
	body.add_child(G.at(G.box(0.24, 0.24, 0.62, coat), 0.0, 0.48, 0.0))
	# Ribs: thin strips a shade lighter. Cheap, and they tell you he is not fed.
	for side in [-1.0, 1.0]:
		for i in 3:
			body.add_child(G.at(G.box(0.015, 0.17, 0.035, pale), side * 0.123, 0.47, -0.10 + i * 0.09))
	var haunch := G.at(G.ball(0.15, coat), 0.0, 0.47, 0.26)
	haunch.scale = Vector3(0.85, 1.0, 0.9)
	body.add_child(haunch)
	var legs: Array[Node3D] = []
	for l in [[-0.095, -0.22], [0.095, -0.22], [-0.095, 0.24], [0.095, 0.24]]:
		var leg := _leg(l[0], l[1], 0.32)
		body.add_child(leg)
		legs.append(leg)
	# The head on its own pivot: it drops to sniff and comes up to bark, and that is the player's warning that the dog has
	# his scent before the man knows anything.
	var head_pivot := G.at(Node3D.new(), 0.0, 0.54, -0.30)
	head_pivot.add_child(G.at(G.box(0.15, 0.15, 0.16, coat), 0.0, 0.0, 0.04))
	head_pivot.add_child(G.at(G.box(0.19, 0.17, 0.20, coat), 0.0, 0.015, -0.11))
	head_pivot.add_child(G.at(G.box(0.10, 0.09, 0.17, pale), 0.0, -0.035, -0.26))
	head_pivot.add_child(G.at(G.box(0.05, 0.04, 0.03, Palette.GUARD_BOOTS), 0.0, -0.02, -0.35))
	for side in [-1.0, 1.0]:
		head_pivot.add_child(G.at(G.box(0.025, 0.025, 0.02, Palette.GUARD_BOOTS), side * 0.062, 0.045, -0.20))
	# One ear up, one folded over.
	var ear_up := G.at(G.cyl(0.0, 0.045, 0.12, coat, 5), -0.07, 0.13, -0.07)
	ear_up.rotation.z = 0.18
	head_pivot.add_child(ear_up)
	var ear_down := G.at(G.box(0.04, 0.11, 0.06, coat), 0.075, 0.09, -0.07)
	ear_down.rotation.z = -0.75
	head_pivot.add_child(ear_down)
	var collar := G.at(G.cyl(0.085, 0.085, 0.035, Palette.GUARD_BELT, 8), 0.0, 0.0, 0.06)
	collar.rotation.x = PI / 2.0
	head_pivot.add_child(collar)
	var ring := G.at(G.box(0.03, 0.03, 0.012, Palette.GUARD_BRASS), 0.0, -0.08, 0.06)
	head_pivot.add_child(ring)
	body.add_child(head_pivot)
	var tail_pivot := G.at(Node3D.new(), 0.0, 0.52, 0.32)
	tail_pivot.rotation.x = -0.9   # carried low. He is not a happy dog
	tail_pivot.add_child(G.at(G.cyl(0.022, 0.012, 0.30, coat, 6), 0.0, 0.15, 0.0))
	body.add_child(tail_pivot)
	_parts = {"body": body, "legs": legs, "head": head_pivot, "tail": tail_pivot, "ring": ring}
	# One mesh per moving part (#594). The ring stays on its own: collar_position() reads where it is.
	G.merge_parts(self, [body, head_pivot, tail_pivot] + legs, [ring])

func _leg(x: float, z: float, length: float) -> Node3D:
	var pivot := G.at(Node3D.new(), x, 0.36, z)
	pivot.add_child(G.at(G.cyl(0.035, 0.028, length, Palette.DOG_COAT, 6), 0.0, -length / 2.0, 0.0))
	pivot.add_child(G.at(G.box(0.07, 0.05, 0.10, Palette.GUARD_BOOTS), 0.0, -length - 0.01, -0.01))
	return pivot

## Not drawn beyond `end` metres (+ margin of hysteresis).
func set_draw_range(end: float, margin: float) -> void:
	_draw_end = end
	_draw_margin = margin
	G.set_draw_range(self, end, margin)

## Switches the mode. Unknown names are ignored.
func play(m: String) -> void:
	if MODES.has(m):
		if m == "bite" and mode != "bite":
			_bite_t = 0.0
		mode = m

func _process(delta: float) -> void:
	advance(delta)

## One animation step.
func advance(dt: float) -> void:
	if _parts.is_empty():
		return
	_apply(dt)

func collar_position() -> Vector3:
	if _parts.is_empty():
		return global_position + Vector3(0.0, 0.5, 0.0)
	return (_parts.ring as Node3D).global_position

func _apply(dt: float) -> void:
	var rate := 0.0
	var swing := float(_cfg["walkSwing"])
	match mode:
		"run":
			rate = float(_cfg["runRate"])
			swing = float(_cfg["runSwing"])
		"walk":
			rate = float(_cfg["walkRate"])
		"sniff":
			rate = float(_cfg["sniffRate"])
	_phase += dt * rate * speed_scale
	_breath += dt
	_bark_t += dt
	_bite_t += dt
	var s := sin(_phase)
	var body := _parts.body as Node3D
	var legs: Array = _parts.legs
	var head := _parts.head as Node3D
	var tail := _parts.tail as Node3D
	body.position = Vector3.ZERO
	tail.rotation.x = -0.9   # carried low (the snarl raises it)
	# Diagonal pairs, like a real trot.
	(legs[0] as Node3D).rotation.x = s * swing
	(legs[3] as Node3D).rotation.x = s * swing
	(legs[1] as Node3D).rotation.x = -s * swing
	(legs[2] as Node3D).rotation.x = -s * swing
	match mode:
		"sniff":
			head.rotation.x = 0.55   # nose to the ground
			head.rotation.y = sin(_phase * 0.8) * 0.45
			tail.rotation.z = sin(_phase * 1.4) * 0.25
		"bark":
			# The head jerks up with each bark and the body rocks back a little (the JS held it still: its phase did not run).
			var jerk := absf(sin(_bark_t * 7.0))
			head.rotation.x = -0.35 + jerk * 0.2
			head.rotation.y = 0.0
			body.position.z = jerk * 0.05
		"snarl":
			# Braced a lunge away (#769): head low and pushed forward, front legs planted ahead, tail stiff up, a shiver of a growl.
			var shiver := sin(_breath * 38.0)
			head.rotation.x = 0.22 + shiver * 0.03
			head.rotation.y = shiver * 0.02
			body.position = Vector3(0.0, -0.045, -0.02 + absf(sin(_breath * 3.0)) * 0.015)
			(legs[0] as Node3D).rotation.x = 0.35
			(legs[1] as Node3D).rotation.x = 0.35
			(legs[2] as Node3D).rotation.x = -0.15
			(legs[3] as Node3D).rotation.x = -0.15
			tail.rotation.x = -2.1
			tail.rotation.z = 0.0
		"bite":
			# The lunge (#770): springs forward off the hind legs, head up into the shin, then shakes it.
			var k := sin(PI * clampf(_bite_t / _lunge_s, 0.0, 1.0))
			head.rotation.x = 0.22 - k * 0.55
			head.rotation.y = sin(_breath * 30.0) * 0.18
			body.position = Vector3(0.0, k * 0.09, -0.02 - k * 0.24)
			(legs[0] as Node3D).rotation.x = 0.35 + k * 0.7
			(legs[1] as Node3D).rotation.x = 0.35 + k * 0.7
			(legs[2] as Node3D).rotation.x = -0.15 - k * 0.6
			(legs[3] as Node3D).rotation.x = -0.15 - k * 0.6
			tail.rotation.x = -2.1
			tail.rotation.z = 0.0
		"lie":
			# Lying down: front legs stretched forward, back legs tucked, chin low, slow breathing.
			body.position.y = -0.27 + sin(_breath * 1.4) * 0.006
			(legs[0] as Node3D).rotation.x = 1.45
			(legs[1] as Node3D).rotation.x = 1.45
			(legs[2] as Node3D).rotation.x = -1.45
			(legs[3] as Node3D).rotation.x = -1.45
			head.rotation.x = 0.32
			head.rotation.y = 0.15
			tail.rotation.z = 0.0
		"run":
			head.rotation.x = -0.1
			head.rotation.y = 0.0
			body.position.y = absf(s) * 0.05
			tail.rotation.z = 0.0
		_:
			head.rotation.x = 0.05
			head.rotation.y = 0.0
			tail.rotation.z = 0.0
