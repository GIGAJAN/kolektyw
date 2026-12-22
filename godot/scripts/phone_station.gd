# The old wall phone in the cellar (port of src/cellar/phone.js, #433): look at it, press E, a small sheet offers the
# calls: Skup (the scrapyard screen), Lombard (the pawnshop screen), Garaż (a hook for the vehicle screen), Felczerka (she
# mends your legs and arms for money, #788; see phone_calls.gd), Kiosk (shop_panel.gd).
# Replaces the "Skup złomu" pin of the wall map. Baked by tools/bake_place.gd (place_setup.json "stations" -> "phone").
# Model: shelf, bakelite body, cream dial, handset on the cradle (boxes and cylinders, moodboard colours).
extends Node3D

const InteractableScript := preload("res://scripts/interactable.gd")
const PhoneScreen := preload("res://scripts/phone_screen.gd")
const ScrapyardScript := preload("res://scripts/scrapyard_panel.gd")
const LombardScript := preload("res://scripts/lombard_panel.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")  # vehicles (#434)
const ShopScript := preload("res://scripts/shop_panel.gd")  # the kiosk (#760)

@export var phone_centre := Vector3(3.84, 1.35, 0.55)  # right wall, a few steps from the door (JS X, Y, Z)
@export var max_distance := 2.6

var screen: Node
var scrapyard: Node
var lombard: Node
var shop: Node
var _ring: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_model()
	var it := InteractableScript.new()
	it.prompt_text = "Zadzwoń"
	it.max_distance = max_distance
	it.position = phone_centre
	it.add_box(Vector3(0.5, 0.45, 0.7))
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)
	screen = PhoneScreen.new()
	screen.name = "PhoneScreen"
	screen.picked.connect(call_number)
	screen.agreed.connect(agree_feldsher)
	add_child(screen)
	scrapyard = ScrapyardScript.new()
	scrapyard.name = "Scrapyard"
	add_child(scrapyard)
	lombard = LombardScript.new()
	lombard.name = "Lombard"
	add_child(lombard)
	shop = ShopScript.new()
	shop.name = "Shop"
	add_child(shop)

func open() -> void:
	screen.open()

# A call: hang up the menu, ring, open the screen of that number. Returns the screen node (null for a garage without a screen).
func call_number(key: String) -> Node:
	screen.close()
	_play_ring()
	match key:
		"scrapyard":
			scrapyard.open()
			return scrapyard
		"pawnshop":
			lombard.open()
			return lombard
		"shop":
			shop.open()
			return shop
		"garage":
			if PhoneCalls.open_garage():  # a handler set elsewhere wins (tests, later multiplayer)
				return null
			return GaragePanel.open_in(get_parent())
		"feldsher":
			var call := PhoneCalls.feldsher_call(_gs(), _health())
			screen.open(call["line"], call["offer"])
			return screen
	return null

# Your own legs and arms: in a room a guest pays for and heals only himself.
func _health() -> Node:
	return get_parent().get_node("Player/Health")

func _gs() -> Node:
	return get_node("/root/GameState")

func agree_feldsher() -> void:
	var paid := int(_gs().state["money"])
	screen.line = PhoneCalls.feldsher_visit(_gs(), _health())
	screen.offer = 0
	screen.refill.call_deferred()  # not while the pressed button is still emitting
	if int(_gs().state["money"]) < paid:
		_dim()

# A short blackout while she does her work (the clock does not move).
func _dim() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45  # over the phone sheet, under the menu (50)
	var dark := ColorRect.new()
	dark.color = Palette.FOG_CELLAR
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dark)
	add_child(layer)
	var tween := create_tween()
	tween.tween_interval(0.5)
	tween.tween_property(dark, "color:a", 0.0, 0.7)
	tween.tween_callback(layer.queue_free)

func _play_ring() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _ring == null:
		_ring = AudioStreamPlayer.new()
		_ring.stream = PhoneCalls.make_ring()
		_ring.volume_db = linear_to_db(0.6)
		_ring.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_ring)
	_ring.play()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot_z := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation.z = rot_z
	parent.add_child(mi)

func _build_model() -> void:
	var g := Node3D.new()
	g.name = "PhoneModel"
	g.position = phone_centre
	g.rotation.y = -PI / 2.0  # faces into the room
	add_child(g)
	if get_parent().has_node("Look/phone"):  # the place brings its own painted phone (the cellar, #659)
		return
	var wood := _mat(Palette.WOOD)
	var body := _mat(Palette.SOOT)
	var cream := _mat(Palette.TEXT_PAPER)
	var brass := _mat(Palette.BRASS_DARK)
	_box(g, Vector3(0.6, 0.03, 0.3), Vector3.ZERO, wood)  # shelf board
	for x in [-0.22, 0.22]:
		_box(g, Vector3(0.03, 0.14, 0.2), Vector3(x, -0.085, -0.04), wood)  # brackets
	_box(g, Vector3(0.24, 0.07, 0.22), Vector3(-0.08, 0.05, 0), body)
	_box(g, Vector3(0.2, 0.05, 0.17), Vector3(-0.08, 0.1, 0), body)
	_cyl(g, 0.065, 0.015, Vector3(-0.08, 0.128, 0), cream)  # dial
	_cyl(g, 0.02, 0.018, Vector3(-0.08, 0.133, 0), body)
	var hs := Node3D.new()  # handset lying on the cradle
	hs.position = Vector3(-0.08, 0.17, -0.06)
	g.add_child(hs)
	_cyl(hs, 0.017, 0.2, Vector3.ZERO, body, PI / 2.0)
	for x in [-0.1, 0.1]:
		_cyl(hs, 0.03, 0.04, Vector3(x, -0.012, 0), body)
	_box(hs, Vector3(0.06, 0.012, 0.012), Vector3(0, 0.02, 0), brass)
	for i in 7:  # the cord: little rings in a row
		_cyl(g, 0.012, 0.01, Vector3(0.06 + i * 0.022, 0.07, 0.07 - i * 0.012), body)
