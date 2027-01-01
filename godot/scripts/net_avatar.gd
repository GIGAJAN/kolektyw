# One friend as seen in my game (#546): a temporary kloszard figure in his jacket colour, his name over the head,
# a solid body. The position and crouch arrive ~10 times a second (NET.sendPerSecond); between them the figure
# glides (NET.smoothing) to where he should be by now, judged from his last two poses (NET.predict*, #1186: gliding
# to the pose itself trailed a rider by 1-2 m). A friend who has gone silent for NET.forgetAfter seconds
# is hidden and walks through nothing. Only shown while we are in the same place (his place id comes with each pose).
class_name NetAvatar
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RIDING_NAME_UP := 0.45  # in the saddle the name hangs this far above the middle of his head, wherever the bike leans it
const STILL_SPEED := 0.15   # m/s: slower than this he stands, and the figure aims at the pose itself (a friend as a step must not jitter)
const FRIEND_LAYER := 4   # physics layer 4: only the local player's mask has it, so guards' rays and the navmesh ignore friends
## Name colour by colour index: brass, good green, fire orange (the same three as in the JS game).
const NAME_COLOURS := [Palette.BRASS, Palette.GOOD_GREEN, Palette.FIRE]

var net_id := 0
var display_name := ""
var place := ""          # the place he reported last
var in_my_place := false # set by NetAvatars each frame
var figure: BumFigure
var riding := false      # on the folding bike (bike_remote.gd sets it): seated, no walking legs, the name higher up

var _cfg: Dictionary
var _boost: Dictionary   # net.json BOOST: box half width and top heights (standing / crouching)
var _top := 0.0          # the box top now, metres above his feet; eases to the wanted one
var _target := Vector3.ZERO
var _yaw := 0.0
var _have_pose := false
var _age := 0.0
var _vel := Vector3.ZERO  # m/s between his last poses, eased
var _turn := 0.0          # radians a second, the same way
var _step := false        # the next pose is a step into or out of the saddle, not a speed
var _speed := 0.0
var _label: Label3D
var _name_y := 2.1225       # the name's height on foot, eased
var _name_ride := 0.0     # 0 = over his feet, 1 = over his head in the saddle
var _body: StaticBody3D
var _shape: CollisionShape3D

# Glides per drawn frame in _process, so the engine must not smooth it a second time (#701).
func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func setup(id: int, player_name: String, colour_idx: int) -> void:
	net_id = id
	display_name = player_name
	_cfg = GameData.load_data("net")["NET"] as Dictionary
	_boost = GameData.load_data("net")["BOOST"] as Dictionary
	_top = float(_boost["standTop"])
	var cols: Array = GameData.load_data("net")["PLAYER_COLOURS"]
	var c: Dictionary = cols[colour_idx % cols.size()]
	figure = BumFigure.create(Palette.from_rgb_int(int(c["jacket"])), id * 7919 + colour_idx)   # the seed is his id: the same man every time
	add_child(figure)
	_label = Label3D.new()
	_label.text = player_name
	_label.pixel_size = 0.0045
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = NAME_COLOURS[colour_idx % NAME_COLOURS.size()]
	_label.outline_modulate = Palette.PANEL_DARK
	_label.outline_size = 10
	_label.font_size = 40
	_label.position = Vector3(0.0, 2.1225, 0.0)
	add_child(_label)
	_body = StaticBody3D.new()
	_body.collision_layer = 1 << (FRIEND_LAYER - 1)
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	# A flat-topped box, not a capsule: a crouching friend is a step you can stand on (boost, #568).
	var box := BoxShape3D.new()
	var half := float(_boost["half"])
	box.size = Vector3(half * 2.0, _top, half * 2.0)
	_shape.shape = box
	_shape.position.y = _top * 0.5
	_body.add_child(_shape)
	add_child(_body)
	visible = false

## A new pose from the network: the figure glides there, and a little past it while he is moving.
func apply_pose(new_place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	_measure(new_place, pos, yaw)
	place = new_place
	_target = pos
	_yaw = yaw
	_age = 0.0
	figure.set_crouched(crouch and not riding)
	if not _have_pose:
		_have_pose = true
		position = pos
		rotation.y = yaw
		figure.snap()

# His speed and turn rate from the last pose to this one. Called before the old pose is overwritten.
func _measure(new_place: String, pos: Vector3, yaw: float) -> void:
	var moved := pos - _target
	var turned := angle_difference(_yaw, yaw)
	# The first pose, a silence, another place, a teleport or the step onto the bike say nothing about how fast he goes.
	var step := _step
	_step = false
	if step or not _have_pose or new_place != place or _age > float(_cfg["predictStaleS"]) or moved.length() > float(_cfg["predictSnapM"]):
		_vel = Vector3.ZERO
		_turn = 0.0
		return
	if _age <= 0.0:
		return   # two poses in one frame
	# Late and early packets come in pairs: the floor on the time and the easing keep the early one from kicking it.
	var span := maxf(_age, 0.5 / float(_cfg["sendPerSecond"]))
	var k := 1.0 - exp(-float(_cfg["predictEase"]) * _age)
	var most := float(_cfg["predictMaxTurn"])
	# The very same pose again means he has stopped: no easing, or he would creep on past the spot.
	_vel = Vector3.ZERO if moved.length() < 0.001 else _vel.lerp(moved / span, k)
	_turn = 0.0 if absf(turned) < 0.001 else clampf(lerpf(_turn, turned / span, k), -most, most)

## On or off the folding bike. The box stays where his feet are.
func set_riding(on: bool) -> void:
	riding = on
	_vel = Vector3.ZERO
	_turn = 0.0
	_step = true
	figure.set_riding(on)
	if not on:
		figure.transform = Transform3D.IDENTITY   # no lean left over

func is_lost() -> bool:
	return _age > float(_cfg["forgetAfter"])

## True when he should be seen and bumped into right now.
func is_shown() -> bool:
	return _have_pose and in_my_place and not is_lost()

func _process(delta: float) -> void:
	_age += delta
	var show_now := is_shown()
	visible = show_now
	_shape.disabled = not show_now
	if not _have_pose:
		return
	var k := 1.0 - exp(-float(_cfg["smoothing"]) * delta)
	var before := position
	# Aim where he is by now: the pose's age, plus the glide's own trail (1 / smoothing), less predictHoldS kept back
	# so a dead stop does not carry him far past. Capped: a friend whose line dropped stops a step further on.
	var lead := minf(_age + 1.0 / float(_cfg["smoothing"]) - float(_cfg["predictHoldS"]), float(_cfg["predictMaxS"]))
	if _vel.length() < STILL_SPEED:
		lead = 0.0
	# Sideways only: guessing a fall ahead put a landing friend under the floor, and his box is a step others stand on.
	position = position.lerp(_target + Vector3(_vel.x, 0.0, _vel.z) * lead, k)
	rotation.y = lerp_angle(rotation.y, _yaw + _turn * lead, k)
	# His walking speed is what we see him cover: the legs follow it.
	var flat := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.0001)
	_speed = lerpf(_speed, flat, 1.0 - exp(-8.0 * delta))
	figure.set_speed(_speed if _speed > 0.15 and not riding else 0.0)
	var crouched := figure.is_crouch_goal()
	_top = lerpf(_top, float(_boost["crouchTop"] if crouched else _boost["standTop"]), 1.0 - exp(-12.0 * delta))
	(_shape.shape as BoxShape3D).size.y = _top
	_shape.position.y = _top * 0.5
	# Standing, he is shoulder height: too high to jump onto, and the ledge climb must not grab him (player_ledge.gd
	# skips bodies with this meta). Only a crouching friend is a way up.
	if crouched:
		_body.remove_meta("no_climb")
	else:
		_body.set_meta("no_climb", true)
	# Never trap me: if he walked into me and my feet are low (I am not climbing onto him), he is empty this frame.
	if not _shape.disabled and _overlaps_my_feet():
		_shape.disabled = true
	_name_y = lerpf(_name_y, 1.6225 if crouched else 2.1225, 1.0 - exp(-10.0 * delta))
	_name_ride = move_toward(_name_ride, 1.0 if riding else 0.0, 5.0 * delta)
	place_name()

## The name over him as he is drawn now; bike_remote.gd calls it again once the bike has leaned him this frame.
func place_name() -> void:
	_label.position = Vector3(0.0, _name_y, 0.0)
	if _name_ride > 0.0:
		var head := figure.global_transform.affine_inverse() * (figure.parts["head"] as Node3D).global_position
		_label.position = _label.position.lerp(figure.transform * head + Vector3.UP * RIDING_NAME_UP, _name_ride)

# True when my body already overlaps his box sideways and my feet are well below his top (he walked into me).
func _overlaps_my_feet() -> bool:
	var me := get_tree().get_first_node_in_group("player") as Node3D
	if me == null:
		return false
	var d := me.global_position - global_position
	var reach := float(_boost["half"]) + 0.35 - 0.03   # his half width + my radius (player.json), a little skin
	return absf(d.x) < reach and absf(d.z) < reach and d.y < _top - 0.35 and d.y > -1.0
