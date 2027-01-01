# The scrap cart at home (#852): a wreck by the bench shed with its price on a stake. E pays money and steel once from the
# shared store (the same counting as the shed you put up, plots_build.gd); GameState.state["cart_repaired"] is saved and
# shared in a room by net_state.gd, and from then on the whole cart stands here and goes on raids (depot6_builder.gd).
# The whole cart at home is the real one (scrap_cart.gd, #1179): you can push it about the garden and hook it to the bike.
# It is this place's own cart (save: cart.plots), not the one a raid finds by the vehicle.
# Numbers and words: data/cart.json WRECK. Test: test/net_cart_test.gd and test/cart_test.gd. Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Interact := preload("res://scripts/interactable.gd")
const WorkHud := preload("res://scripts/work_hud.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Build := preload("res://scripts/plots/plots_build.gd")
const Art := preload("res://scripts/scrap_cart_art.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const CartSound := preload("res://scripts/cart_sound.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const NoteArt := preload("res://scripts/plots/plots_cart_note_art.gd")

var _cfg: Dictionary
var _repaired := false
var _thing: Node3D
var _cart: Node3D   # the whole cart, once repaired
var _meshes: Array = []
var _hud: CanvasLayer
const PLACE_ID := "plots"   # as plots_site.gd: the cart's place in the save

static func build(site: Node3D) -> void:
	var c: Node3D = new()
	c.name = "CartWreck"
	c._cfg = GameData.load_data("cart")["WRECK"]
	site.add_child(c)

# Pays the whole price once and saves. False, and nothing is taken, when it is repaired already or something is missing.
static func pay(gs: Node, wreck: Dictionary) -> bool:
	if gs.state["cart_repaired"] or not Build.missing(gs, wreck).is_empty():
		return false
	for id: String in wreck["price"]:
		if id == "money":
			gs.state["money"] = int(gs.state["money"]) - int(wreck["price"][id])
		else:
			gs.remove_metal(id, float(wreck["price"][id]))
	gs.state["cart_repaired"] = true
	gs.save_game()
	return true

func _ready() -> void:
	_hud = WorkHud.new()
	add_child(_hud)
	_put(_state())

func _state() -> bool:
	var gs := get_node_or_null("/root/GameState")
	return gs != null and bool(gs.state["cart_repaired"])

func _put(repaired: bool) -> void:
	_repaired = repaired
	if _cart != null:   # another game was loaded: out of the hands, off the hook, and no longer "the place's cart"
		_cart.call("release")
		if _cart.get("hitch") != null:
			(_cart.get("hitch") as Node).get("tow").call("drop")
		_cart.remove_from_group(Cart.GROUP)
		_cart = null
	if _thing != null:
		# Gone from sight and from the way at once, freed a moment later: the player may still point at it.
		_thing.visible = false
		_thing.name = "Gone"
		for shape: CollisionShape3D in _thing.find_children("*", "CollisionShape3D", true, false):
			shape.set_deferred("disabled", true)
		get_tree().create_timer(0.5).timeout.connect(_thing.queue_free)
	_thing = Node3D.new()
	_thing.name = "Cart" if repaired else "Wreck"
	add_child(_thing)
	var at := Vector3(_cfg["at"][0], 0.0, _cfg["at"][1])
	if repaired:
		_cart = Cart.placed(PLACE_ID)
		_cart.set("spot_override", {"pos": [at.x, 0.0, at.z], "yawDeg": float(_cfg["yawDeg"])})   # until it has been moved
		_thing.add_child(_cart)
		# Only what lives as long as the cart: the things on its bed come and go with the load (scrap_cart.gd
		# _show_load frees them), so they are looked up each time in _process.
		var bed := _cart.get("_load_view") as Node
		_meshes = _thing.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return bed == null or not bed.is_ancestor_of(m))
		return
	var look := Art.build_wreck()
	look.position = at
	look.rotation_degrees.y = float(_cfg["yawDeg"])
	_thing.add_child(look)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.transform = look.transform
	body.set_meta("surface", "metal")
	body.set_meta("no_climb", true)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Cart.BOX_SIZE
	shape.shape = box
	shape.position = Cart.BOX_AT
	body.add_child(shape)
	_thing.add_child(body)
	_note()
	_meshes = _thing.find_children("*", "MeshInstance3D", true, false)

func _note() -> void:
	var c: Dictionary = _cfg["note"]
	var note := Node3D.new()
	note.name = "Note"
	note.position = Vector3(c["at"][0], 0.0, c["at"][1])
	note.rotation_degrees.y = float(c["yawDeg"])
	_thing.add_child(note)
	var words := NoteArt.build()  # stake, planks and the painted price, one mesh
	words.name = "Words"
	words.visibility_range_end = float(_cfg["words_m"])
	note.add_child(words)
	# One box over the stake and the wreck: E at either repairs it.
	var it := Interact.new()
	it.name = "Offer"
	it.prompt_text = String(_cfg["prompt"])
	it.max_distance = float(_cfg["reach"])
	it.position = Vector3(_cfg["at"][0], 0.0, _cfg["at"][1])
	it.rotation_degrees.y = float(_cfg["yawDeg"])
	it.add_box(Vector3(1.0, 0.8, 1.4), Vector3(0.0, 0.45, 0.0))
	it.used.connect(_on_used)
	_thing.add_child(it)
	var board := Interact.new()
	board.name = "NoteOffer"
	board.prompt_text = String(_cfg["prompt"])
	board.max_distance = float(_cfg["reach"])
	board.position = note.position
	board.rotation_degrees.y = note.rotation_degrees.y
	board.add_box(Vector3(1.0, 0.7, 0.16), Vector3(0.0, 0.86, 0.0))
	board.used.connect(_on_used)
	_thing.add_child(board)

func _on_used() -> void:
	var gs := get_node("/root/GameState")
	if pay(gs, _cfg):
		_put(true)
		_knocks()
		_hud.message(String(_cfg["done"]))
	elif not gs.state["cart_repaired"]:
		_hud.message(Build.missing_text(GameData.load_data("plots/build"), Build.missing(gs, _cfg)))

# A few knocks of the cart's own iron and planks while it goes back together.
func _knocks() -> void:
	for k: Array in _cfg["knocks"]:
		get_tree().create_timer(float(k[1]) + 0.01).timeout.connect(_knock.bind(String(k[0])))

func _knock(kind: String) -> void:
	if not Sfx.available():
		return
	var sound: Dictionary = GameData.load_data("cart")["SOUND"]
	var p := AudioStreamPlayer3D.new()
	p.bus = Acoustics.world_bus()
	p.stream = CartSound.stream(kind)
	p.volume_db = Sfx.db(float(sound["clankVolume" if kind == "clank" else "knockVolume"]))
	p.unit_size = float(sound["unitSize"])
	p.pitch_scale = randf_range(0.9, 1.1)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = Vector3(_cfg["at"][0], 0.4, _cfg["at"][1])
	p.play()

func _process(_delta: float) -> void:
	if _state() != _repaired:  # a friend paid for it, the host said no to me, or another game was loaded
		_put(_state())
		if _repaired:
			_knocks()
	# From across the garden nobody can tell its shadow in the grass, and that costs draw calls.
	var cam := get_viewport().get_camera_3d()
	var stands := _cart.global_position if _cart != null else Vector3(_cfg["at"][0], 0.0, _cfg["at"][1])
	var far := 0.0 if cam == null else cam.global_position.distance_to(stands)
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far < float(_cfg["near_m"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bed: Node = _cart.get("_load_view") if _cart != null else null
	for mi: Variant in _meshes + (bed.get_children() if bed != null else []):
		if is_instance_valid(mi) and mi is GeometryInstance3D and not (mi as Node).is_queued_for_deletion():
			(mi as GeometryInstance3D).cast_shadow = cast
