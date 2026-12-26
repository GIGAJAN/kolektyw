# The old phone in the cellar (port of src/cellar/phone.js, #433): look at it, press E, the view walks up to it (#950) and the
# card on the wall offers the calls: Skup (the scrapyard screen), Lombard (the pawnshop screen), Garaż (a hook for the vehicle screen), Felczerka (she
# mends your legs and arms for money, #788; see phone_calls.gd), Kiosk (shop_panel.gd).
# Replaces the "Skup złomu" pin of the wall map. Baked by tools/bake_place.gd (place_setup.json "stations" -> "phone").
# The thing itself: phone_set.gd; picking and dialling a number: phone_view.gd; numbers and words: data/phone.json.
# Some nights it rings by itself: night_call.gd (#1133).
extends Node3D

const InteractableScript := preload("res://scripts/interactable.gd")
const GameData := preload("res://scripts/game_data.gd")
const PhoneSet := preload("res://scripts/phone_set.gd")
const PhoneView := preload("res://scripts/phone_view.gd")
const NightCall := preload("res://scripts/night_call.gd")
const ScrapyardScript := preload("res://scripts/scrapyard_panel.gd")
const LombardScript := preload("res://scripts/lombard_panel.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")  # vehicles (#434)
const ShopScript := preload("res://scripts/shop_panel.gd")  # the kiosk (#760)
const UpgradeShop := preload("res://scripts/upgrade_shop.gd")  # station upgrades (#1036)

@export var phone_centre := Vector3(3.84, 1.35, 0.55)  # right wall, a few steps from the door (JS X, Y, Z)
@export var max_distance := 2.6

var view: PhoneView
var night: NightCall
var scrapyard: Node
var lombard: Node
var shop: Node
var _ring: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var old := get_parent().get_node_or_null("Look/phone") as Node3D  # the phone painted into the rebuilt cellar (#659): one solid piece, its handset cannot be lifted
	if old != null:
		old.visible = false
	var cfg: Dictionary = GameData.load_data("phone")["PHONE"]
	var model := PhoneSet.new()
	model.name = "PhoneModel"
	model.position = phone_centre
	model.rotation.y = -PI / 2.0  # faces into the room
	add_child(model)
	model.build(cfg)
	var it := InteractableScript.new()
	it.prompt_text = "Zadzwoń"
	it.max_distance = max_distance
	it.position = phone_centre
	it.add_box(Vector3(0.5, 0.45, 0.7))
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)
	view = PhoneView.new()
	view.name = "PhoneView"
	model.add_child(view)
	view.start(model, cfg)
	view.dialled.connect(_play_ring)
	view.called.connect(call_number)
	view.agreed.connect(agree_feldsher)
	view.left.connect(_release)
	night = NightCall.new()
	night.name = "NightCall"
	add_child(night)
	night.setup(model)
	night.ring_changed.connect(func(on: bool) -> void: it.prompt_text = "Odbierz" if on else "Zadzwoń")
	view.put_down.connect(night.hang_up)
	scrapyard = ScrapyardScript.new()
	scrapyard.name = "Scrapyard"
	add_child(scrapyard)
	lombard = LombardScript.new()
	lombard.name = "Lombard"
	add_child(lombard)
	shop = ShopScript.new()
	shop.name = "Shop"
	add_child(shop)

# The game stands still while you are at the phone, as it did behind the old sheet.
func open(instant := false) -> void:
	if view.is_open():
		return
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player := get_parent().get_node_or_null("Player") as Node3D
	if night.ringing:
		night.answer()
		view.listen(player, instant)
	else:
		view.open(player, instant)

func _release() -> void:
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if view.is_open():
		_release()

# Somebody picks up: put the phone away and open the screen of that number. Returns the screen node (null for a garage
# without a screen). The feldsher has no screen: you stay at the phone, she answers on the note.
func call_number(key: String) -> Node:
	if key != "feldsher" and key != "upgrades" and view.is_open():
		view.hang_up(true)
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
			open()
			view.answer(call["line"], call["offer"])
			return view
		"upgrades":  # no screen either: he reads out what he has while you hold the handset
			open()
			view.start_talk(UpgradeShop.new(_gs()))
			return view
	return null

# Your own legs and arms: in a room a guest pays for and heals only himself.
func _health() -> Node:
	return get_parent().get_node("Player/Health")

func _gs() -> Node:
	return get_node("/root/GameState")

func agree_feldsher() -> void:
	var paid := int(_gs().state["money"])
	view.answer("...", 0)   # the offer is gone at once; her words come when the money is taken (a guest waits for the host)
	PhoneCalls.feldsher_visit(_gs(), _health(), func(line: String) -> void:
		view.answer(line, 0)
		if int(_gs().state["money"]) < paid:
			_dim())

# A short blackout while she does her work (the clock does not move).
func _dim() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45  # over the words of the phone, under the menu (50)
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
