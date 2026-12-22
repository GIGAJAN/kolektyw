# The kiosk as a place (#760, #655): a barred kiosk window with the goods behind glass, a price card under each. The small
# picture, the torch and the caption are bench_view.gd. It only shows and says what was picked; the rules are shop_panel.gd.
# Things: an item ("bandage") while there is some left, and its card ("tag:bandage"). Numbers: data/shop_kiosk.json.
extends "res://scripts/bench_view.gd"

const KioskSet := preload("res://scripts/shop_kiosk_set.gd")
const Art := preload("res://scripts/shop_kiosk_art.gd")

var shelf := {}    # item id -> {stock, price}
var things := {}   # item id -> Node3D with one model per piece shown
var cards := {}    # item id -> MeshInstance3D
var written := {}  # item id -> [price, turned over] as it stands on the card
var bought: Node3D  # the last bought piece, on its way to the tray

var _tw: Tween

func _ready() -> void:
	start(KioskSet.new(), GameData.load_data("shop_kiosk")["SHOP_KIOSK"])
	focus_changed.connect(_light)

func show_state(goods: Dictionary) -> void:
	shelf = goods
	var t: Dictionary = _cfg["things"]
	for id: String in goods:
		if not things.has(id):
			var slot: Array = t["at"][id]
			things[id] = Node3D.new()
			things[id].position = Vector3(slot[0], slot[1], slot[2])
			_set.add_child(things[id])
			cards[id] = _set.price_card()
			cards[id].position = Vector3(slot[0], float(slot[1]) - float(_cfg["card"]["drop"]), float(_cfg["card"]["z"]))
			cards[id].rotation.z = float(_cfg["card"]["tilt"]) * (1.0 if things.size() % 2 else -1.0)
		var holder: Node3D = things[id]
		var n := mini(int(goods[id]["stock"]), int(t["maxPieces"]))
		while holder.get_child_count() > n:
			var gone := holder.get_child(holder.get_child_count() - 1)
			holder.remove_child(gone)
			gone.queue_free()
		while holder.get_child_count() < n:
			var i := holder.get_child_count()
			var p: Node3D = _set.piece(id, _cfg["things"]["pose"][id])
			p.position += Vector3(0.018 * i, 0.0, -0.045 * i)
			holder.add_child(p)
		_write(id)
	if focused != "" and not ids().has(focused):
		focus("tag:" + item_of(focused))

func _write(id: String) -> void:
	var now := [int(shelf[id]["price"]), int(shelf[id]["stock"]) <= 0]
	if written.get(id, []) == now:
		return
	written[id] = now
	var paper := picture(Art.DIR + ("card_back.png" if now[1] else "card.png"))
	var tex := ImageTexture.create_from_image(Art.card(paper, now[0], now[1], absi(id.hash()) % 1000))
	var m := cards[id].material_override as StandardMaterial3D
	m.albedo_texture = tex
	m.emission_texture = tex
	_light(focused)

# The card of what you point at lights up; the others are still readable in the gloom.
func _light(_id: String) -> void:
	for id: String in cards:
		var c: Dictionary = _cfg["card"]
		(cards[id].material_override as StandardMaterial3D).emission_energy_multiplier = float(c["lit"] if item_of(focused) == id else c["glow"])

# One piece drops into the tray. Call it before show_state().
func sale(id: String) -> void:
	finish()
	if bought != null:
		bought.queue_free()
	bought = _set.piece(id, _cfg["things"]["pose"][id])
	_set.add_child(bought)
	var c: Dictionary = _cfg["tray"]
	var rest := bought.position
	var from: Vector3 = things[id].position + rest
	var to := Vector3(c["at"][0], c["at"][1], c["at"][2]) + rest
	bought.position = from
	_tw = create_tween()
	_tw.tween_method(func(k: float) -> void: bought.position = from.lerp(to, k) + Vector3(0, 0, sin(k * PI) * float(c["arc"])), 0.0, 1.0, float(c["seconds"]))

func finish() -> void:
	if _tw != null and _tw.is_running():
		_tw.custom_step(60.0)
	_tw = null

static func item_of(id: String) -> String:
	return id.trim_prefix("tag:")

func ids() -> Array:
	var out: Array = []
	for id: String in things:
		if int(shelf[id]["stock"]) > 0:
			out.append(id)
		out.append("tag:" + id)
	return out

func centre(id: String) -> Vector3:
	if id.begins_with("tag:"):
		return cards[item_of(id)].position
	return things[id].position + Vector3(0, float(_cfg["things"]["middle"]), 0)
