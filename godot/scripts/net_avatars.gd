# The visible side of the room (#546): friends' figures (net_avatar.gd), my own pose sent 10 times a second,
# and the "Pokój: 2/3" badge at the top while online. A child of the Net autoload, so it outlives place changes
# and keeps working while a menu pauses the game.
class_name NetAvatars
extends Node

const GameData := preload("res://scripts/game_data.gd")
const BADGE_LAYER := 45   # under the menu (50), over the raid HUD

var avatars := {}   # friend id -> NetAvatar
var _net: Node
var _cfg: Dictionary
var _send_in := 0.0
var _badge: CanvasLayer
var _badge_label: Label
var send_local := true   # tests of several Nets in one process switch this off

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg = GameData.load_data("net")["NET"] as Dictionary
	_build_badge()
	net.player_joined.connect(_on_joined)
	net.player_left.connect(_on_left)
	net.left_room.connect(func(_r): _clear())
	net.pose_received.connect(_on_pose)
	net.room_changed.connect(_refresh_badge)
	_refresh_badge()

func _on_joined(id: int, info: Dictionary) -> void:
	if id == _net.my_id() or avatars.has(id):
		return
	var a := NetAvatar.new()
	a.setup(id, String(info["name"]), int(info["colour_idx"]))
	add_child(a)
	avatars[id] = a

func _on_left(id: int) -> void:
	if avatars.has(id):
		(avatars[id] as Node).queue_free()
		avatars.erase(id)

func _clear() -> void:
	for id in avatars.keys():
		_on_left(id)

func _on_pose(id: int, place: String, pos: Vector3, yaw: float, crouch: bool) -> void:
	if avatars.has(id):
		(avatars[id] as NetAvatar).apply_pose(place, pos, yaw, crouch)

func _process(delta: float) -> void:
	if not _net.online:
		return
	var here := _place_id()
	for id in avatars:
		(avatars[id] as NetAvatar).in_my_place = (avatars[id] as NetAvatar).place == here
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if not avatars.is_empty():
		var body := player as CollisionObject3D
		if body != null:
			body.collision_mask |= 1 << (NetAvatar.FRIEND_LAYER - 1)   # a friend is solid (each place makes a fresh player)
	if not send_local:
		return
	_send_in -= delta
	if _send_in > 0.0:
		return
	_send_in = 1.0 / maxf(1.0, float(_cfg["sendPerSecond"]))
	var crouch := false
	if player.has_method("stealth_state"):
		crouch = bool((player.call("stealth_state") as Dictionary).get("crouched", false))
	_net.send_pose(here, player.global_position, player.rotation.y, crouch)

# Which place I am in: the scene I stand in (a map trip changes the scene without telling Places), or "waiting"
# on the waiting screen after a joint raid (net_raid.gd), where nobody can see me.
func _place_id() -> String:
	if _net.raid != null and _net.raid.waiting:
		return "waiting"
	var scene := get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() if scene != null else ""

# ---- badge ----

func _build_badge() -> void:
	_badge = CanvasLayer.new()
	_badge.layer = BADGE_LAYER
	_badge.visible = false
	add_child(_badge)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.PANEL_DARK
	sb.border_color = Palette.WOOD
	sb.set_border_width_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.position.y = 10
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(panel)
	_badge_label = Label.new()
	_badge_label.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	_badge_label.add_theme_font_size_override("font_size", 18)
	panel.add_child(_badge_label)

func _refresh_badge() -> void:
	_badge.visible = _net.online
	_badge_label.text = _net.text("badge") % [_net.players.size(), _net.max_players()]
