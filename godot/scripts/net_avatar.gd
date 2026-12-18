# One friend as seen in my game (#546): a temporary kloszard figure in his jacket colour, his name over the head,
# a solid body. The position and crouch arrive ~10 times a second (NET.sendPerSecond); between them the figure
# glides to the newest one (NET.smoothing), and a friend who has gone silent for NET.forgetAfter seconds
# is hidden and walks through nothing. Only shown while we are in the same place (his place id comes with each pose).
class_name NetAvatar
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const FRIEND_LAYER := 4   # physics layer 4: only the local player's mask has it, so guards' rays and the navmesh ignore friends
const STAND_H := 1.7
const CROUCH_H := 1.2
const RADIUS := 0.33
## Name colour by colour index: brass, good green, fire orange (the same three as in the JS game).
const NAME_COLOURS := [Palette.BRASS, Palette.GOOD_GREEN, Palette.FIRE]

var net_id := 0
var display_name := ""
var place := ""          # the place he reported last
var in_my_place := false # set by NetAvatars each frame
var figure: BumFigure

var _cfg: Dictionary
var _target := Vector3.ZERO
var _yaw := 0.0
var _have_pose := false
var _age := 0.0
var _speed := 0.0
var _label: Label3D
var _body: StaticBody3D
var _shape: CollisionShape3D

func setup(id: int, player_name: String, colour_idx: int) -> void:
	net_id = id
	display_name = player_name
	_cfg = GameData.load_data("net")["NET"] as Dictionary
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
	_label.position = Vector3(0.0, 2.05, 0.0)
	add_child(_label)
	_body = StaticBody3D.new()
	_body.collision_layer = 1 << (FRIEND_LAYER - 1)
	_body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = STAND_H
	_shape.shape = cap
	_shape.position.y = STAND_H * 0.5
	_body.add_child(_shape)
	add_child(_body)
	visible = false

## A new pose from the network: the figure glides there.
func apply_pose(new_place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	place = new_place
	_target = pos
	_yaw = yaw
	_age = 0.0
	figure.set_crouched(crouch)
	if not _have_pose:
		_have_pose = true
		position = pos
		rotation.y = yaw
		figure.snap()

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
	position = position.lerp(_target, k)
	rotation.y = lerp_angle(rotation.y, _yaw, k)
	# His walking speed is what we see him cover: the legs follow it.
	var flat := Vector2(position.x - before.x, position.z - before.z).length() / maxf(delta, 0.0001)
	_speed = lerpf(_speed, flat, 1.0 - exp(-8.0 * delta))
	figure.set_speed(_speed if _speed > 0.15 else 0.0)
	var crouched := figure.is_crouch_goal()
	var h := CROUCH_H if crouched else STAND_H
	(_shape.shape as CapsuleShape3D).height = h
	_shape.position.y = h * 0.5
	_label.position.y = lerpf(_label.position.y, 1.55 if crouched else 2.05, 1.0 - exp(-10.0 * delta))
