# The cuffing scene (#241 part 1, port of src/raid/cuffScene.js; numbers: data/cuffing.json).
# A guard has caught you: your input is locked, the view turns to him, he walks up, leans in, your hands rise into view and
# the cuffs snap shut with a dry click, the edges darken and the screen fades to black. Only then `finished` fires: the bag
# is taken and you stay cuffed (GuardBrain -> RaidRun.cuffed()), and release() fades back in and hands control back.
# Runs on the caught player's own machine. Without a player or a camera (headless) only the clock runs.
# Driven by hand: GuardBrain.tick() calls advance(dt) while he is in the "caught" state; a guest of a joint raid runs it
# against his copy of the guard, driven by net_guards.gd (#912). `quiet` = the host's side of a guest's catch: the guard
# moves and poses, nothing on this screen.
class_name CuffScene
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

signal finished

var k: Dictionary
var t := 0.0
var active := false
var done := false
var clicked := false
var guard: GuardPatrol
var player: Node3D
var quiet := false
var camera: Camera3D
var overlay: CanvasLayer
var _vignette: TextureRect
var _fade: ColorRect
var _hands: Node3D
var _rings: Node3D
var _yaw0 := 0.0
var _pitch0 := 0.0
var _eye_pos := Vector3.ZERO
var _arrived := false
var _sound: AudioStreamPlayer
var _cam_local := Transform3D.IDENTITY   # how the camera sat on the head, to put it back
var _releasing := false
var _release_t := 0.0

static func start(g: GuardPatrol, p: Node3D, parent: Node, p_quiet := false) -> CuffScene:
	var s := CuffScene.new()
	s.name = "CuffScene"
	s.guard = g
	s.player = p
	s.quiet = p_quiet
	parent.add_child(s)
	s._begin()
	return s

func _begin() -> void:
	k = (GameData.load_data("cuffing")["CUFFING"] as Dictionary).duplicate(true)
	active = true
	if player != null and is_instance_valid(player):
		var cuffs := player.get_node_or_null("Cuffs")
		if cuffs != null:
			cuffs.call("grab")   # nothing in your hands from now on, not even the way out
		# Locked: no walking, no jumping, no mouse look (player.gd stays untouched; these are Godot's own switches).
		player.set_physics_process(false)
		player.set_process_input(false)
		if "velocity" in player:
			player.set("velocity", Vector3.ZERO)
		camera = player.get_node_or_null("Head/Camera3D") as Camera3D
		_eye_pos = camera.global_position if camera != null else player.global_position
		if camera != null:
			_cam_local = camera.transform
			var e := camera.global_basis.get_euler(EULER_ORDER_YXZ)
			_yaw0 = e.y
			_pitch0 = e.x
	# Too far away to walk up in time: he is moved closer while the edges darken.
	var d := _flat(_target_pos() - guard.global_position)
	var snap := float((k["walk"] as Dictionary)["snapIfFartherThan"])
	if d.length() > snap:
		var tp := _target_pos()
		guard.global_position = Vector3(tp.x, guard.global_position.y, tp.z) - d.normalized() * snap
		guard.reset_physics_interpolation()
	guard.stop()
	if DisplayServer.get_name() != "headless" and not quiet:
		_build_overlay()
		if camera != null:
			_build_hands()
		_sound = AudioStreamPlayer.new()
		_sound.bus = Acoustics.world_bus()
		_sound.stream = make_click()
		_sound.volume_db = linear_to_db(float(k["clickVolume"]))
		add_child(_sound)

func _exit_tree() -> void:
	if not _releasing:
		_unlock()

# The fade back in (after `finished`): control returns at once, the black lifts over `fadeIn` seconds, the node frees itself.
func release() -> void:
	if _releasing:
		return
	_releasing = true
	active = false
	_restore_view()
	_unlock()
	if _hands != null:
		_hands.queue_free()
		_hands = null
		_rings = null
	if overlay == null:
		queue_free()

# The scene turned the camera alone; the look now goes back into the body (yaw) and the head (pitch).
func _restore_view() -> void:
	if camera == null or player == null or not is_instance_valid(player):
		return
	var e := camera.global_basis.get_euler(EULER_ORDER_YXZ)
	var head := camera.get_parent() as Node3D
	camera.transform = _cam_local
	player.global_rotation.y = e.y
	if head != null:
		head.rotation.x = clampf(e.x, -1.4, 1.4)

func _process(dt: float) -> void:
	if not _releasing or overlay == null:
		return
	_release_t += dt
	var fade_in := float((GameData.load_data("cuffing")["CUFFED"] as Dictionary)["fadeIn"])
	var left := 1.0 - _span(_release_t, 0.0, fade_in)
	_fade.color.a = left
	_vignette.modulate.a = left * float(k["vignette"])
	if _release_t >= fade_in:
		queue_free()

func _unlock() -> void:
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		player.set_physics_process(true)
		player.set_process_input(true)

func _target_pos() -> Vector3:
	return _eye_pos if player != null else guard.global_position

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func _span(x: float, a: float, b: float) -> float:
	var u := clampf((x - a) / (b - a), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

func advance(dt: float) -> void:
	if not active:
		return
	dt = minf(dt, 0.05)
	t += dt
	var total := float(k["total"])
	if player != null:
		_pose_guard(dt)
		_pose_camera()
	_pose_screen()
	if t >= float(((k["hands"]) as Dictionary)["snapAt"]) and not clicked:
		clicked = true
		if _sound != null:
			_sound.play()
		if _rings != null:
			_rings.visible = true
	if _hands != null and t >= float(k["hands"]["from"]):
		_pose_hands()
	if t >= total and not done:
		t = total
		done = true
		active = false   # the last frame holds (black screen) while the place changes
		finished.emit()

# He walks up to stopAt in front of you, then leans in (the cuff pose).
func _pose_guard(dt: float) -> void:
	var w: Dictionary = k["walk"]
	var d := _flat(_target_pos() - guard.global_position)
	var dist := d.length()
	if dist > 0.001:
		guard.rotation.y = atan2(-d.x, -d.z)   # forward is -Z
	if t >= float(w["from"]) and dist > float(w["stopAt"]) + 0.02:
		var speed := maxf(guard.walk_speed, (dist - float(w["stopAt"])) / maxf(0.2, float(w["arriveBy"]) - t))
		guard.global_position += d.normalized() * minf(speed * dt, dist - float(w["stopAt"]))
		guard.model.play("walk")
	elif t >= float(k["bend"]["from"]):
		guard.model.play("cuff")
	else:
		guard.model.play("idle")

func _pose_camera() -> void:
	if camera == null:
		return
	var tk := _span(t, float(k["look"]["from"]), float(k["look"]["to"]))
	var to := guard.eye_position() - _eye_pos
	var ty := atan2(-to.x, -to.z)
	var tp := atan2(to.y, Vector2(to.x, to.z).length())
	var yaw := _yaw0 + angle_difference(_yaw0, ty) * tk
	var pitch := _pitch0 + (tp - _pitch0) * tk
	camera.global_basis = Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)

func _pose_screen() -> void:
	if _vignette == null:
		return
	_vignette.modulate.a = _span(t, 0.0, float(k["dim"])) * float(k["vignette"])
	var fk := _span(t, float(k["fade"]["from"]), float(k["total"]))
	_fade.visible = fk > 0.0
	_fade.color.a = fk

func _pose_hands() -> void:
	var up := _span(t, float(k["hands"]["from"]), float(k["hands"]["to"]))
	_hands.visible = true
	_hands.position = Vector3(0.0, lerpf(-0.55, -0.24, up), -0.42)   # camera-local: rises from below into the bottom centre
	if clicked:
		_rings.scale = Vector3.ONE * (1.0 + maxf(0.0, 0.25 - (t - float(k["hands"]["snapAt"])) * 2.0))   # a quick tighten

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 90
	add_child(overlay)
	var g := Gradient.new()
	g.set_color(0, Color(Palette.NEAR_BLACK, 0.0))
	g.set_color(1, Color(Palette.NEAR_BLACK, 1.0))
	g.offsets = PackedFloat32Array([0.3, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	_vignette = TextureRect.new()
	_vignette.texture = gt
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	overlay.add_child(_vignette)
	_fade = ColorRect.new()
	_fade.color = Color(Palette.NEAR_BLACK, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	overlay.add_child(_fade)

# Your two forearms pressed together at the bottom of the view, with the cuff rings (hidden until the snap).
func _build_hands() -> void:
	var built := build_hands(false)
	_hands = built[0]
	_rings = built[1]
	_hands.visible = false
	_rings.visible = false
	camera.add_child(_hands)

const RING_TURN := 0.2   # radians

# The same model for this scene and for the hands you keep seeing while cuffed (cuffs.gd): [hands, rings], rings a child of
# hands. Grey matte steel, no shine. `lit`: shaded by the night's lights (the lasting view); else flat (the short scene).
static func build_hands(lit: bool) -> Array:
	var hands := Node3D.new()
	hands.name = "CuffedHands"
	var rings := Node3D.new()
	rings.name = "Rings"
	rings.position = Vector3(0.0, 0.01, -0.1)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.05, 0.0, 0.0)
		# forearms slope toward the wrists, which meet in the middle; seen for long (lit) the elbows stand well apart, as your own do
		arm.rotation = Vector3(-0.25, side * (-0.42 if lit else 0.12), 0.0)
		hands.add_child(arm)
		_box(arm, Vector3(0.1, 0.1, 0.34), Palette.GUARD_COAT, Vector3(0.0, 0.0, -0.17), lit)   # sleeve
		_box(arm, Vector3(0.09, 0.09, 0.12), Palette.GUARD_SKIN_DRIED_SHADE if lit else Palette.GUARD_COAT_DARK, Vector3(0.0, 0.0, 0.04), lit)   # fist
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.05
		tm.outer_radius = 0.074
		tm.rings = 14
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = _flat_mat(Palette.GUARD_CUFF_STEEL, lit)
		ring.position = Vector3(side * 0.05, 0.0, 0.0)
		ring.rotation = Vector3(PI / 2.0, side * -RING_TURN, 0.0)   # each turned with its wrist: two rings lying in one plane flicker where they cross
		rings.add_child(ring)
	_box(rings, Vector3(0.06, 0.012, 0.012), Palette.GUARD_CUFF_STEEL, Vector3.ZERO, lit)   # the chain
	hands.add_child(rings)
	return [hands, rings]

static func _box(parent: Node3D, size: Vector3, c: Color, pos: Vector3, lit: bool) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = _flat_mat(c, lit)
	m.position = pos
	parent.add_child(m)

static func _flat_mat(c: Color, lit: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

# The cuff click, made in code: two short metallic ticks (a ratchet), a little ring on top.
static func make_click() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.28 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 241
	var lp := 0.0
	for i in n:
		var tt := float(i) / float(rate)
		var noise := rng.randf() * 2.0 - 1.0
		lp += 0.5 * (noise - lp)
		var v := 0.0
		for hit in [0.0, 0.07]:
			var u: float = tt - hit
			if u >= 0.0:
				v += ((noise - lp) * 0.6 + sin(TAU * 3100.0 * u) * 0.4) * minf(1.0, u / 0.0008) * exp(-u / 0.012)
		v += sin(TAU * 1750.0 * tt) * 0.15 * exp(-tt / 0.09)
		data.encode_s16(i * 2, int(clampf(v * 0.7, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
