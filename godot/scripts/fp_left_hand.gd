# The second (left) hand (#324, #837): it holds what you use from the bag (bandage, dressing, splint, vodka) and what you throw, while the
# right one keeps the torch. Throwing: it comes up from below with the thing, is drawn back as the throw charges, swings forward on
# letting go, opens and drops away empty. Using: it goes through the motion of that thing (fp_use_motion.gd). The view never moves.
# Only a picture: how long things take and how far they fly is decided elsewhere. It watches throwing.gd (holding, kind, power(), the
# signal "thrown") and shows throwing.gd's own hand mesh; fp_arms.gd gives it the medicine. A child of fp_arms.gd with its own copy
# of the pack's rig, so it is gone with the torch hand when cuffs or a station's own hands take over.
# Numbers: data/player.json HANDS.leftHand. How the fingers close: worked out by tools/left_hand_grips.gd. Test: test/fp_second_hand_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sleeve := preload("res://scripts/fp_sleeve.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
const Motion := preload("res://scripts/fp_use_motion.gd")
const HandNew := preload("res://scripts/fp_hand_new.gd")   # the look sample of new hands (#837), HANDS.model
const FINGERS := ["index", "middle", "ring", "pinky"]
# The hand's own frame: the middle knuckle is 0, x towards the thumb, y out of the palm, z along the fingers. The fist, there:
const FIST := Vector3(0.0, 0.03, 0.01)
# ... and in view with nothing turned: pointing ahead, thumb up, the palm to the right.
const AHEAD := Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)

enum State { AWAY, HELD, SWING, DROP }

var state := State.AWAY
var cfg: Dictionary
var item := ""                  # what the fingers are closed round
var _t := 0.0                   # 0..1 of the present move
var _age := 0.0                 # seconds the present thing has been in the hand
var _from := []                 # the pose it began in
var _now := []                  # [place of the fist in view, degrees up, right, rolled (palm down)]
var _rig: Node3D
var _skel: Skeleton3D
var _fist := Vector3.ZERO       # in the rig's space
var _to_rig := Transform3D.IDENTITY
var _layer := 1
var _throwing: Throwing
var _using := ""                # the medicine, "" = none
var _medicine: MeshInstance3D
var _new: HandNew = null         # only with HANDS.model "new"
var _spill: OmniLight3D         # what the torch throws back, as on the torch hand (fp_arms.gd), weaker: it is in the other hand

func build(model: String, skin: Material, layer: int) -> void:
	name = "LeftHand"
	process_priority = 10       # after throwing.gd has put its mesh where it would float
	process_mode = Node.PROCESS_MODE_ALWAYS   # to get out of the way of the pause's own left arm
	cfg = GameData.load_data("player")["HANDS"]["leftHand"]
	_layer = layer
	_rig = (load(model) as PackedScene).instantiate() as Node3D
	add_child(_rig)
	for m: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		m.material_override = skin
		m.layers = layer
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_rig.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).active = false
	_skel = _rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	Sleeve.new().build(_skel, "L", skin, layer, float(cfg["sleeveSlid"]))
	if HandNew.on():
		_new = HandNew.new()
		_new.build_left(_skel)
	var n: Node3D = _skel
	while n != _rig:
		_to_rig = n.transform * _to_rig
		n = n.get_parent() as Node3D
	_spill = OmniLight3D.new()
	_spill.light_color = Palette.TORCH_BULB
	_spill.omni_range = float(cfg["spill"]["range"])
	_spill.light_specular = 0.0
	_spill.light_cull_mask = layer
	_spill.layers = layer
	add_child(_spill)
	_now = Motion.pose(cfg["below"])
	grip("")
	visible = false

func busy() -> bool:
	return state != State.AWAY

func skeleton() -> Skeleton3D:
	return _skel

## The model of a thing as it is held.
static func mesh_of(id: String) -> Mesh:
	match id:
		"sausage":
			return ThrownSausage.build_mesh()
		"bandage", "vodka", "bottle", "stone":   # unrolled a little, opened; about their own middle
			return SackItems.mesh_of(id + "_held")
	return SackItems.mesh_of(id)

## In the skeleton's space; does not move with the fingers.
func hand_frame() -> Transform3D:
	var at := func(bone: String) -> Vector3: return _skel.get_bone_global_pose(_skel.find_bone(bone)).origin
	var knuckle: Vector3 = at.call("f_middle.01.L")
	var ahead := (knuckle - (at.call("hand.L") as Vector3)).normalized()
	var thumb: Vector3 = ((at.call("f_index.01.L") - at.call("f_pinky.01.L")) as Vector3).slide(ahead).normalized()
	return Transform3D(Basis(thumb, ahead.cross(thumb), ahead), knuckle)

## Where the thing lies in the hand's own frame.
func held_in_hand(id: String) -> Transform3D:
	if _new != null and HandNew.pose(id).has("turn"):
		return HandNew.HandMesh.held(HandNew.pose(id))
	var g: Dictionary = cfg["grips"][id]
	var a: Array = g["at"]
	var r: Array = g["turn"]
	var b := Basis.from_euler(Vector3(r[0], r[1], r[2]) * PI / 180.0)
	return Transform3D(b.scaled_local(Vector3.ONE * float(g["size"])), Vector3(a[0], float(a[1]) + float(g["seat"]), a[2]))

## Closes the fingers round a thing; "" = the open hand. `open` 0..1: that far towards the open hand.
func grip(id: String, open := 0.0) -> void:
	item = id
	var idle: Dictionary = cfg["open"]
	var g: Dictionary = idle if id == "" else cfg["grips"][id]
	_skel.reset_bone_poses()
	_skel.set_bone_pose_scale(_skel.find_bone("shoulder.R"), Vector3.ONE * 0.0001)   # only the left arm
	# the wrist, about the hand's own axes: x bends it to the palm, y to the thumb
	var f := hand_frame().basis
	var hand := _skel.find_bone("hand.L")
	var w := Vector2(g["wrist"][0], g["wrist"][1]).lerp(Vector2(idle["wrist"][0], idle["wrist"][1]), open)
	var own := _skel.get_bone_global_pose(hand).basis.orthonormalized()
	var bend := Basis(f.y, -deg_to_rad(w.y)) * Basis(f.x, -deg_to_rad(w.x))
	_skel.set_bone_pose_rotation(hand, _skel.get_bone_pose_rotation(hand) * (own.inverse() * bend * own).get_rotation_quaternion())
	for i in 4:
		for j in 3:
			var b := _skel.find_bone("f_%s.0%d.L" % [FINGERS[i], j + 1])
			var a := lerpf(float(g["fingers"][i][j]), float(idle["fingers"][i][j]), open)
			_skel.set_bone_pose_rotation(b, _skel.get_bone_pose_rotation(b) * Quaternion(Vector3.RIGHT, deg_to_rad(a)))
	for j in 3:
		var b := _skel.find_bone("thumb.0%d.L" % (j + 1))
		var e := _v(g["thumb"][j]).lerp(_v(idle["thumb"][j]), open) * PI / 180.0
		_skel.set_bone_pose_rotation(b, _skel.get_bone_pose_rotation(b) * Quaternion.from_euler(e))
	_fist = _to_rig * hand_frame() * FIST
	if _new != null:
		_new.show_left(id, open, hand_frame())

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## The medicine `id` is being used ("" = done or given up: the hand goes down with what is left of it). Returns its model.
func use(id: String) -> MeshInstance3D:
	if id == "":
		_using = ""
		return null
	if _medicine != null:
		_medicine.queue_free()
	_medicine = MeshInstance3D.new()
	_medicine.name = "Medicine"
	_medicine.mesh = mesh_of(id)
	_medicine.material_override = SackItems.material()
	_medicine.layers = _layer
	_medicine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_medicine)
	_using = id
	_take(id)
	return _medicine

func _process(delta: float) -> void:
	if _throwing == null:
		_find()
	step(delta)

func _find() -> void:
	var n := get_parent()
	while n != null:
		for c in n.get_children():
			if c is Throwing:
				_throwing = c
				_throwing.thrown.connect(_on_thrown)
				return
		n = n.get_parent()

func _on_thrown(thing: Node3D) -> void:
	if state == State.HELD and (thing as ThrownStone).what == item:
		_go(State.SWING)

func _go(to: State) -> void:
	state = to
	_t = 0.0
	_from = _now

# Another thing into the hand: from below, or with a dip if one is already up.
func _take(id: String) -> void:
	var low := Motion.pose(cfg["below"])
	_now = low if state == State.AWAY else Motion.mix(_now, low, float(cfg["dip"]))
	_age = 0.0
	grip(id)
	_go(State.HELD)

func step(delta: float) -> void:
	# A throw first: you can wind one up in the middle of a bandage, and that is not for a picture to forbid.
	var throws := _throwing != null and _throwing.holding
	var kind := _throwing.kind if throws else ""
	var known: bool = (cfg["grips"] as Dictionary).has(kind)   # a new throwable without a grip floats as before
	var want := kind if known else ("" if throws else _using)
	if want != "" and (state != State.HELD or item != want):
		_take(want)
	elif want == "" and state == State.HELD:   # put away
		_go(State.DROP)
	match state:
		State.HELD:
			_t = minf(1.0, _t + delta / float(cfg["raiseSeconds"]))
			_age += delta
			_now = Motion.mix(_from, _held_pose(want), smoothstep(0.0, 1.0, _t))
		State.SWING:
			_t += delta / float(cfg["swingSeconds"])
			_now = Motion.mix(_from, Motion.pose(cfg["throw"]["thrown"]), minf(1.0, _t))
			grip(item, smoothstep(0.1, 0.8, _t))
			if _t >= 1.0:
				_go(State.DROP)
		State.DROP:
			_t += delta / float(cfg["dropSeconds"])
			_now = Motion.mix(_from, Motion.pose(cfg["below"]), smoothstep(0.0, 1.0, minf(1.0, _t)))
			if _t >= 1.0:
				state = State.AWAY
	if _medicine != null and _using == "" and (state == State.AWAY or item != String(_medicine.get_meta("id", item))):
		_medicine.queue_free()
		_medicine = null
	# The pause and a thing you walked up to show hands of their own.
	var mine := (get_parent() as Node3D).is_visible_in_tree() and not get_tree().paused
	visible = busy() and mine
	if known:
		_throwing._hand_of(kind).visible = mine
	if _medicine != null:
		_medicine.visible = item == _using or (_using == "" and state == State.DROP)
	if not visible:
		return
	_place()
	if want == kind and known:
		_throwing._hand_of(kind).global_transform = global_transform * held(kind)
	elif _medicine != null and _medicine.visible:
		_medicine.transform = held(item)

func _held_pose(id: String) -> Array:
	if cfg["use"].has(id):
		return Motion.at(cfg["use"][id], _age)
	var poses: Dictionary = cfg["throw"].get(id, cfg["throw"])
	return Motion.mix(Motion.pose(poses["rest"]), Motion.pose(poses["drawn"]), smoothstep(0.0, 1.0, _throwing.power()))

## Where the thing is, in this node's space.
func held(id: String) -> Transform3D:
	return _rig.transform * _to_rig * hand_frame() * held_in_hand(id)

# The hand is turned about its own fist; the arm follows, and has to run off the bottom left of the view.
func _place() -> void:
	var arms := get_parent()
	_spill.position = (_now[0] as Vector3) + _v(cfg["spill"]["at"])
	_spill.light_energy = float(cfg["spill"]["energy"]) * (1.0 - float(arms.get("_slide")))   # goes out with the torch
	var shake: Vector2 = arms.get("shake") if arms.get("shake") != null else Vector2.ZERO   # hurt arms (#766)
	var turn := Basis(Vector3.UP, -deg_to_rad(_now[2])) * Basis(Vector3.RIGHT, deg_to_rad(_now[1])) * Basis(Vector3.FORWARD, deg_to_rad(_now[3]))
	var b := turn * AHEAD * (_to_rig * hand_frame()).basis.orthonormalized().inverse()
	var wobble := Basis(Vector3.UP, deg_to_rad(shake.x)) * Basis(Vector3.RIGHT, deg_to_rad(shake.y))
	_rig.transform = Transform3D(wobble, Vector3.ZERO) * Transform3D(b, (_now[0] as Vector3) - b * _fist)
