# A manhole of the car park or the PGR whose lid you can prise off (#1128): look at it and hold E (4 s with a crowbar, 12 s with bare
# hands), the cast iron scraping loudly all the while. The lid is then left beside the black hole as an ordinary dropped piece and the
# neighbourhood's karma falls (karma_logic.gd). Looks: manhole_art.gd (no colliders, so the guards' walkable mesh is as it was).
# Open = "picked" in the save ("lid_<id>"), so the lid is back when you come on the next game day, like all raid loot (#909). In a room it is a claim
# the host decides (net_loot.gd, "lid_<id>_open"), as the converter's cut (#1035): one winner drops the lid and pays, everybody sees
# the hole. Numbers, words, spots: data/manhole_spots.json. Tests: test/manhole_test.gd, test/net_manhole_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Art := preload("res://scripts/manhole_art.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Karma := preload("res://scripts/karma_logic.gd")
const Snd := preload("res://scripts/catalytic_sound.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")

const ITEM := "manhole_lid"

# The "open" yes / no that the host of a room keeps and tells everybody (net_loot.gd register_lever / set_lever).
class Flag extends Node:
	var place_id := ""
	var box_id := ""
	var raised := false
	var manhole: Node3D

	func set_live(on: bool) -> void:   # their "live" is our "not raised"
		raised = not on
		manhole.refresh()

	func answer(ok: bool) -> void:   # the host's yes / no to my claim
		manhole.answered(ok)

var place_id := ""
var spot_id := ""
var open := false
var net_loot: Node = null  # tests only
var lid: MeshInstance3D
var hole: MeshInstance3D   # only while open

var _cfg: Dictionary
var _it: InteractableScript
var _shape: CollisionShape3D
var _flag: Flag
var _asked := false        # in a room: prised, waiting to hear whose lid it is
var _bar := false          # you have a crowbar
var _scrape: AudioStreamPlayer3D

# Every manhole of this place (data/manhole_spots.json).
static func add_all(place: Node3D, id: String) -> void:
	for s: Dictionary in (GameData.load_data("manhole_spots")["places"] as Dictionary).get(id, []):
		var m: Node3D = load("res://scripts/manhole.gd").new()
		m.setup(id, s)
		place.add_child(m)

func setup(id: String, spot: Dictionary) -> void:
	_cfg = GameData.load_data("manhole_spots")
	place_id = id
	spot_id = "lid_" + String(spot["id"])
	name = "Manhole_" + String(spot["id"])
	position = Vector3(spot["at"][0], spot["y"], spot["at"][1])
	rotation_degrees.y = float(spot["ry"])

func _ready() -> void:
	add_child(Art.ring())
	lid = Art.lid()
	lid.position.y = Art.lid_closed_y()
	add_child(lid)
	var size := Vector3(_cfg["area"][0], _cfg["area"][1], _cfg["area"][2])
	_it = InteractableScript.new()
	_it.max_distance = float(_cfg["reach"])
	_shape = _it.add_box(size, Vector3(0, size.y * 0.5, 0))
	add_child(_it)
	_it.used.connect(_on_used)
	_flag = Flag.new()
	_flag.place_id = place_id
	_flag.box_id = spot_id + "_open"
	_flag.manhole = self
	add_child(_flag)
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.register_lever(_flag)
	refresh()

# The look and the prompt follow what the save (and the room) says, and whether you carry a crowbar.
func refresh() -> void:
	if _it == null:
		return
	var gs := get_node("/root/GameState")
	if not open and _flag.raised and not gs.is_picked(place_id, spot_id):
		gs.mark_picked(place_id, spot_id)
	# a raid goes on past midnight: the lid must not come back before your eyes, only the next time you ride here
	var done: bool = open or gs.is_picked(place_id, spot_id)
	if done != open:
		_show_open(done)
	_bar = _has_bar()
	var how := "crowbar" if _bar else "hands"
	_it.prompt_text = String(_cfg["words"][how])
	_it.hold_seconds = float(_cfg["seconds"][how])
	# off, not only disabled: a disabled area would still stop the E ray on its way to a piece behind it
	_shape.disabled = open or _asked

func _show_open(on: bool) -> void:
	open = on
	lid.visible = not on
	if on:
		hole = Art.hole()
		add_child(hole)
	elif hole != null:
		hole.queue_free()
		hole = null

func _has_bar() -> bool:
	return (get_node("/root/GameState").state["tools"] as Array).has("crowbar")

func _process(_delta: float) -> void:
	if _bar != _has_bar() or (not open and get_node("/root/GameState").is_picked(place_id, spot_id)):
		refresh()  # a crowbar came or went, or the save says it is gone

# ---- prising ----

func _player() -> Node3D:
	return get_parent().get_node_or_null("Player") as Node3D

# Heard only while the hold is really running: looked at, E down and the ring filling.
func _physics_process(_delta: float) -> void:
	var player := _player()
	var interactor: Node = null if player == null else player.get_node_or_null("Interactor")
	if interactor == null or not (_it.is_aimed and Input.is_action_pressed("interact") and float(interactor.get("progress")) > 0.0):
		_stop_scrape()
		return
	var n: Dictionary = _cfg["noise"]
	player.stealth.bump_noise(float(n["crowbar" if _bar else "hands"]), float(n["holdS"]))
	if _scrape == null:
		_scrape = _sound("scrape")

func _sound(which: String) -> AudioStreamPlayer3D:
	var s: Dictionary = _cfg["sound"]
	var p := Snd.player(self, String(s[which]), float(s[which + "Volume"]))
	p.pitch_scale = float(s[which + "Pitch"])
	if Sfx.available():
		p.play()
	return p

func _stop_scrape() -> void:
	if _scrape != null:
		_scrape.queue_free()
		_scrape = null

func _on_used() -> void:
	if open or _asked:
		return
	_stop_scrape()
	var loot := NetLoot.shared(self)
	if loot == null:
		_prised()
		return
	_asked = true   # one hole, one lid: the host says whose
	refresh()
	loot.set_lever(_flag, false)

func answered(ok: bool) -> void:
	if not _asked:
		return
	_asked = false
	if ok:
		_prised()
	else:
		get_node("/root/GameState").mark_picked(place_id, spot_id)
		refresh()

# The lid is free, and it is mine: it lies beside the hole and the neighbourhood pays.
func _prised() -> void:
	var gs := get_node("/root/GameState")
	gs.mark_picked(place_id, spot_id)
	_leave_beside()
	Karma.lid_stolen(gs)
	gs.save_game()
	var player := _player()
	if player != null and player.get("stealth") != null:
		# report_cart, not bump_noise: it is iron, and may be louder than a sprint (bump_noise is cut off at 1.0)
		player.stealth.report_cart(float(_cfg["noise"]["clang"]), float(_cfg["noise"]["clangS"]))
	var clang := _sound("clang")
	clang.finished.connect(clang.queue_free)
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.show_note(String(_cfg["words"]["done"]), float(_cfg["noteS"]))
	refresh()

# ---- where the lid goes ----

func _leave_beside() -> void:
	var spawner := _spawner()
	if spawner == null:
		return
	var gs := get_node("/root/GameState")
	var at := drop_point()
	var dropped: Dictionary = gs.state["dropped"]
	if not dropped.has(place_id):
		dropped[place_id] = []
	var n := 0
	for e: Dictionary in dropped[place_id]:  # the next free "d<number>", as GameState.bag_drop counts
		n = maxi(n, int(String(e["uid"]).substr(1)))
	var entry := {"uid": "d%d" % (n + 1), "item": ITEM, "pos": [at.x, at.y, at.z]}
	(dropped[place_id] as Array).append(entry)
	spawner.spawn_dropped(entry)

# The place's floor items: "Pickups" at the car park, "Loot" at the PGR.
func _spawner() -> Node:
	for n in get_parent().get_children():
		if n.get_script() == PickupSpawner and n.get("place_id") == place_id:
			return n
	return null

# Towards the player if the ground is free there, else the first free side going round from him.
func drop_point() -> Vector3:
	var player := _player()
	var to := Vector3.BACK if player == null else player.global_position - global_position
	to.y = 0.0
	to = Vector3.BACK if to.length() < 0.05 else to.normalized()
	var far := float(_cfg["dropM"])
	for turn: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var at := global_position + to.rotated(Vector3.UP, deg_to_rad(turn)) * far
		if _free(at, player):
			return at
	return global_position + to * far

# Nothing solid where the lid would lie, nor between it and the hole.
func _free(at: Vector3, player: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if player is CollisionObject3D:
		skip.append((player as CollisionObject3D).get_rid())
	var disc := CylinderShape3D.new()
	disc.radius = float(Art._cfg()["lid"]["r"]) + 0.03
	disc.height = 0.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = disc
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.3)   # clear of the floor's collider
	q.exclude = skip
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, at + Vector3.UP * 0.3, 1, skip)
	return space.intersect_ray(ray).is_empty()
