# Your handcuffs (#241): a child of the Player named "Cuffs" (player.gd). Local to the player who was caught.
#   grabbed  a guard is cuffing you right now (CuffScene): you can use nothing at all, not even a way out.
#   cuffed   afterwards: walk, run and crouch, use the ways out, pick up a bit of wire. Nothing else (Interactable.usable_cuffed
#            is the one gate; throwing and the torch ask hands_free). The joined hands sit low in the view.
#   picking  with a wire, key "pick_cuffs": wire_pick.gd. Walking or pressing the key again stops (you keep the wire).
#   rubbing  on a sharp edge (cuff_props.gd), no wire needed: cuffs_rub.gd. You stand still; every stroke is loud.
# Numbers: data/cuffing.json CUFFED, PICK, RUB. Test: test/cuffed_state_test.gd, cuffs_rub_test.gd.
class_name Cuffs
extends Node

const GameData := preload("res://scripts/game_data.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const WirePickScript := preload("res://scripts/wire_pick.gd")
const RubScript := preload("res://scripts/cuffs_rub.gd")
const ThrowingScript := preload("res://scripts/throwing.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")

const HINT_ABOVE := 20.0  # screen px from the bottom of the window to the foot of the hint
const HANDS_LAYER := 1 << 19   # render layer 20: only the hands camera sees it (same value as player.gd), so no clipping into walls
const HANDS_AT := Vector3(0.0, -0.235, -0.56)   # camera-local: low in the middle of the view
const HANDS_TILT := -0.32   # radians: the fists raised, so you look along your own forearms

var cuffed := false
var grabbed := false
var has_wire := false
var picking: WirePickScript = null
var rubbing: RubScript = null
var net_guards: Node = null   # tests put their own NetGuards here
var _edge: Node3D   # the sharp edge in use: the noise comes from there
var hands_free: bool:
	get: return not cuffed and not grabbed

var player: Node3D
var camera: Camera3D
var _hands: Node3D
var _layer: HudPixel
var _hint: Label

func setup(p: Node3D, cam: Camera3D) -> void:
	player = p
	camera = cam

func _ready() -> void:
	_layer = HudPixel.new()
	_layer.layer = 2
	add_child(_layer)
	_hint = _layer.words(Palette.PAPER)  # plain pixel letters, like every line in a raid (#951)
	_hint.visible = false

func may_use(it: Interactable) -> bool:
	if grabbed or rubbing != null:   # rubbing: E only stops (cuffs_rub.gd)
		return false
	return not cuffed or it.usable_cuffed

# A guard has you: the scene shows the cuffs going on.
func grab() -> void:
	stop_pick()
	stop_rub()
	grabbed = true
	_show_hands(false)
	if player != null and player.has_method("on_hands_bound"):
		player.call("on_hands_bound")
	var throwing := player.get_node_or_null("Throwing") if player != null else null
	if throwing != null:
		throwing.call("cancel")

func put_on() -> void:
	grabbed = false
	cuffed = true
	_show_hands(true)
	get_tree().call_group("cuff_props", "refill_wires")

func take_off() -> void:
	stop_pick()
	stop_rub()
	grabbed = false
	cuffed = false
	has_wire = false
	_show_hands(false)
	if player != null and player.has_method("show_arms"):
		player.call("show_arms", true)

func take_wire() -> void:
	has_wire = true

func start_pick() -> bool:
	if not cuffed or grabbed or not has_wire or picking != null or rubbing != null:
		return false
	picking = WirePickScript.new()
	picking.camera = camera
	add_child(picking)
	picking.opened.connect(_on_opened)
	picking.broke.connect(_on_broke)
	picking.stopped.connect(stop_pick)
	return true

func stop_pick() -> void:
	if picking == null:
		return
	picking.close()
	picking = null

func start_rub(edge: Node3D) -> bool:
	if not cuffed or grabbed or picking != null or rubbing != null:
		return false
	_edge = edge
	rubbing = RubScript.new()
	add_child(rubbing)
	rubbing.stroke.connect(_on_stroke)
	rubbing.opened.connect(_on_rubbed_through)
	rubbing.stopped.connect(stop_rub)
	return true

func stop_rub() -> void:
	if rubbing == null:
		return
	rubbing.close()
	rubbing = null

func _on_rubbed_through() -> void:
	rubbing.play_open(self)
	take_off()

# Every stroke, good or not, is loud: the noise bar jumps and the guards may come.
func _on_stroke(_good: bool) -> void:
	var c: Dictionary = GameData.load_data("cuffing")["RUB"]
	var level := float(c["noiseLevel"])
	var stealth: Node = player.get("stealth") if player != null else null
	if stealth != null:
		stealth.call("bump_noise", level, float(c["noiseHold"]))
	# During the peace after a catch they pay this player no attention, so they are not told (hear_point does not know who it is).
	for g in get_tree().get_nodes_in_group("guard"):
		var brain := (g as Node).get_node_or_null("Brain")
		if brain != null and player != null and (brain.get("peace") as Dictionary).has(player.get_instance_id()):
			return
	# A little above the stump, so its own steel does not muffle it. Like a thrown stone: this player's game makes the noise,
	# and only the host's brains act on it.
	ThrowingScript.make_noise(get_tree(), _edge.global_position + Vector3.UP * 0.7, level)
	# A guest has no brains here: the host's guards are told over the net (#911).
	var sync := net_guards as NetGuards
	if sync == null and get_node_or_null("/root/Net") != null:
		sync = get_node("/root/Net").guards_sync as NetGuards
	if sync != null:
		sync.report_noise(_edge.global_position + Vector3.UP * 0.7, level)

func _on_opened() -> void:
	picking.play_open(self)   # the sound outlives the lock screen
	take_off()

func _on_broke() -> void:
	picking.play_snap(self)
	has_wire = false
	stop_pick()
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.show_note("Drut pękł.", 3.0)
	# Never stuck: when the last bit of wire is gone, new ones turn up.
	for props in get_tree().get_nodes_in_group("cuff_props"):
		if int(props.call("wires_left")) == 0:
			props.call("refill_wires")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and event.is_action_pressed("pick_cuffs"):
		start_pick()

func _process(_delta: float) -> void:
	var show := cuffed and not grabbed and picking == null and rubbing == null
	_hint.visible = show
	if not show:
		return
	var text := "Znajdź drut albo ostrą krawędź, żeby zdjąć kajdanki"
	if has_wire:
		text = "[%s] Grzeb drutem w kajdankach" % ControlsScript.label("pick_cuffs")
	_write(text)

# Stands on the bottom edge; placed again every frame, so a changed window or "Styl retro" needs nothing more.
func _write(text: String) -> void:
	_layer.put(_hint, text, _layer.pic.x * 0.5, 0.0, 0, true)
	_hint.position.y = floorf(_layer.pic.y - _layer.units(Vector2(0, HINT_ABOVE)).y - _hint.size.y)

# The joined hands replace the arms (and the torch in them; its light stays as it was).
func _show_hands(on: bool) -> void:
	if player != null and player.has_method("show_arms"):
		player.call("show_arms", not on)
	if on and _hands == null and camera != null:
		var built := CuffScene.build_hands(true)
		_hands = built[0]
		_hands.rotation = Vector3(HANDS_TILT, PI, 0.0)   # the sleeves come from below you, fists and rings ahead
		_hands.position = HANDS_AT
		for mi in _hands.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = HANDS_LAYER
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# a weak warm light only they see: metal and fists stay readable in the dark yard
		var fill := OmniLight3D.new()
		fill.omni_range = 0.8
		fill.light_energy = 0.18
		fill.light_color = Palette.TORCH_BULB
		fill.light_specular = 0.0
		fill.light_cull_mask = HANDS_LAYER
		fill.layers = HANDS_LAYER
		fill.position = Vector3(0.12, 0.25, 0.1)
		_hands.add_child(fill)
		camera.add_child(_hands)
	if _hands != null:
		_hands.visible = on
