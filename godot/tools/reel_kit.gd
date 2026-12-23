# Helpers of the video shots (tools/mechanics_reel.gd): load a place, press keys, turn the view, wait game time, caption,
# and mark which frames of the recording belong to the video ("REEL from/to <frame>").
extends RefCounted

const PixelFont := preload("res://scripts/pixel_font.gd")
const Palette := preload("res://scripts/palette.gd")

var tree: SceneTree
var profile: String
var place: Node
var player: CharacterBody3D
var head: Node3D
var _label: Label
var _text := ""
var _cutting := false

func _init(t: SceneTree, p: String) -> void:
	tree = t
	profile = p
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	t.root.add_child(layer)
	_label = Label.new()
	_label.add_theme_font_override("font", PixelFont.body())
	_label.add_theme_font_size_override("font_size", PixelFont.size_of(PixelFont.body(), 3))
	_label.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	_label.add_theme_constant_override("outline_size", 1)
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_bottom = -18
	_label.offset_left = 20
	_label.offset_right = -20
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a long caption takes a second line
	layer.add_child(_label)

func caption(text: String) -> void:
	_label.text = text

func cut_start() -> void:
	if not _cutting:
		_cutting = true
		print("REEL from %d" % Engine.get_process_frames())

func cut_end() -> void:
	if _cutting:
		_cutting = false
		print("REEL to %d" % Engine.get_process_frames())

# Game time: physics ticks (60 a second), also while a screen has paused the game.
func wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await tree.physics_frame

func frames(n: int) -> void:
	for i in n:
		await tree.process_frame

# Load a place, the player's mouse cut off (only the script moves).
func load_place(id: String, at: Variant = null, yaw := 0.0, pitch := 0.0) -> void:
	var places := tree.root.get_node("Places")
	places.set("current", id)
	place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate()
	tree.root.add_child(place)
	tree.current_scene = place
	await frames(8)
	for n in tree.root.find_children("*", "Label", true, false):
		if "F6" in (n as Label).text:   # a developer's note on the screen
			(n as Label).visible = false
	player = place.get_node_or_null("Player")
	if player != null:
		head = player.get_node("Head")
		player.set_process_input(false)
		if at != null:
			stand(at, yaw, pitch)
	await wait(0.5)

func stand(at: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = deg_to_rad(yaw)
	head.rotation.x = deg_to_rad(pitch)

# Stand `dist` metres from `target` (on the side `from_deg` round it) looking at it.
func stand_facing(target: Vector3, dist: float, from_deg: float, floor_y := 0.0) -> void:
	var off := Vector3(sin(deg_to_rad(from_deg)), 0.0, cos(deg_to_rad(from_deg))) * dist
	var at := Vector3(target.x + off.x, floor_y, target.z + off.z)
	stand(at, from_deg)
	look_at(target)

func look_angles(target: Vector3) -> Vector2:
	var eye := player.global_position + Vector3.UP * 1.7
	var d := target - eye
	return Vector2(rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())))

func look_at(target: Vector3) -> void:
	var a := look_angles(target)
	player.rotation.y = deg_to_rad(a.x)
	head.rotation.x = deg_to_rad(a.y)

# Turn the view smoothly to yaw / pitch (degrees) over `seconds`.
func turn(yaw: float, pitch: float, seconds: float) -> void:
	var y0 := player.rotation.y
	var p0 := head.rotation.x
	var y1 := y0 + angle_difference(y0, deg_to_rad(yaw))
	var n := maxi(1, int(round(seconds * 60.0)))
	for i in n:
		var k := smoothstep(0.0, 1.0, float(i + 1) / n)
		player.rotation.y = lerpf(y0, y1, k)
		head.rotation.x = lerpf(p0, deg_to_rad(pitch), k)
		await tree.physics_frame

func turn_to(target: Vector3, seconds: float) -> void:
	var a := look_angles(target)
	await turn(a.x, a.y, seconds)

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	if player != null and is_instance_valid(player):   # player.gd's own _input is off (the real mouse): hand it the key
		player._input(e)

func press(code: Key) -> void:
	key(code, true)
	await wait(0.1)
	key(code, false)

func hold(codes: Array, seconds: float) -> void:
	for c: Key in codes:
		key(c, true)
	await wait(seconds)
	for c: Key in codes:
		key(c, false)

func release_all() -> void:
	for c in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_ALT, KEY_CTRL, KEY_SPACE, KEY_C]:
		key(c, false)

# Walk (the keys held) until the player's z passes `z` (going towards -z if `down`), at most `limit` seconds.
func walk_z(codes: Array, z: float, limit := 8.0, down := true) -> void:
	for c: Key in codes:
		key(c, true)
	for i in int(limit * 60.0):
		await tree.physics_frame
		if (player.global_position.z <= z) if down else (player.global_position.z >= z):
			break
	for c: Key in codes:
		key(c, false)

# Walk towards a point on the ground, steering the view there. Ends within `near` metres.
func walk_to(target: Vector3, near := 0.3, limit := 8.0, codes: Array = [KEY_W]) -> void:
	for c: Key in codes:
		key(c, true)
	for i in int(limit * 60.0):
		var d := target - player.global_position
		if Vector2(d.x, d.z).length() <= near:
			break
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-d.x, -d.z), 0.12)
		await tree.physics_frame
	for c: Key in codes:
		key(c, false)
