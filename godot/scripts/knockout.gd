# The end of your legs and arms (#765): your view sinks to the ground and goes black with one line, the night passes,
# and you wake in the cellar with a note. Who calls it decides what is lost and ends the raid (raid_run.gd knocked_out;
# player_health.gd outside a raid). Numbers and words: data/health.json KNOCKOUT. Test: test/knockout_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Caption := preload("res://scripts/world_caption.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const Clock := preload("res://scripts/world_clock.gd")

var _player: Node3D
var _lost: Array
var _finish: Callable   # (wake note) -> bool: true = a joint raid's waiting screen took over, do not go home
var _layer: CanvasLayer
var _words: Caption

static func play(player: Node3D, lost: Array, finish: Callable) -> void:
	var n: Node = new()
	n.name = "Knockout"
	n._player = player
	n._lost = lost
	n._finish = finish
	player.get_parent().add_child(n)  # not under the player, who is frozen from now on

# Game minutes from `now` (minutes since midnight) to the wake-up.
static func minutes_until_wake(now: float, cfg: Dictionary) -> float:
	return maxf(fposmod(float(cfg["wakeHour"]) * 60.0 - now, 1440.0), float(cfg["minMinutes"]))

func _ready() -> void:
	var cfg: Dictionary = GameData.load_data("health")["KNOCKOUT"]
	_player.process_mode = Node.PROCESS_MODE_DISABLED  # no walking, looking, using or opening anything
	_layer = CanvasLayer.new()
	_layer.layer = 50  # over the HUD and the bag, under the Places fade
	add_child(_layer)
	var black := ColorRect.new()
	black.color = PaletteScript.NEAR_BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(black)
	var seconds := float(cfg["sinkSeconds"])
	var tween := create_tween().set_parallel()
	var camera := _player.get_node_or_null("Head/Camera3D") as Camera3D
	if camera != null:
		var down := maxf(0.0, camera.global_position.y - _player.global_position.y - float(cfg["sinkToM"]))
		tween.tween_property(camera, "position:y", camera.position.y - down, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		if bool(Engine.get_meta("tilt_on", true)):  # comfort: no roll
			tween.tween_property(camera, "rotation:z", deg_to_rad(float(cfg["rollDeg"])), seconds)
	tween.tween_property(black, "modulate:a", 1.0, seconds)
	await tween.finished
	_words = Caption.new()
	add_child(_words)
	_words.setup(cfg)
	_words.layer = 51
	_words.write("", "", String(cfg["line"]))
	await get_tree().create_timer(float(cfg["lineSeconds"]), false).timeout
	_wake(cfg)

func _wake(cfg: Dictionary) -> void:
	var gs := get_node("/root/GameState")
	var net := get_node_or_null("/root/Net")
	# In a room the clock is everybody's: moving it would end the night under the friends who are still out.
	var shared: bool = net != null and net.online and (gs.net_guest or net.raid.raid_place != "")
	var note := String(cfg["wokeShared"])
	if not shared:
		var minutes := minutes_until_wake(float(gs.state["minutes"]), cfg)
		var clock := get_node_or_null("/root/WorldClock")
		if clock != null:
			clock.add_minutes(minutes)
		else:
			Clock.advance(gs, minutes)
		note = String(cfg["woke"]) % [Clock.time_text(float(gs.state["minutes"])), Clock.date_text(int(gs.state["day"]))]
	if not _lost.is_empty():
		note += "\n" + String(cfg["lost"]) % load("res://scripts/raid_run.gd").names_text(_lost)
	elif not (gs.state["bag"] as Array).is_empty():
		note += "\n" + String(cfg["kept"])
	gs.save_game()
	if _finish.call(note):
		_layer.queue_free()  # the waiting screen must be seen
		_words.queue_free()
		return
	var places := get_node_or_null("/root/Places")
	if places != null:
		while places.fading:
			await get_tree().process_frame
		places.go("cellar")  # takes this scene, and me, with it
