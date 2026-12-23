# The bag (Tab; Tab or Esc closes it): you look down into your own open sack with the real things in it (#678).
# This file holds what the bag DOES: opening, choosing, throwing a piece onto the floor in front of you. What you see is
# bag_sack_view.gd (camera, torch, captions), bag_sack_set.gd (the sack), bag_sack_pile.gd (how things lie), bag_sack_items.gd
# (the things). The WEIGHT (GameState.bag_capacity) is the one limit. While open the game is paused (with a room open it goes on and
# only our player stands still, #910) and the interact prompt is hidden. Added by player.gd next to the BagHud; the player is our parent.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")
const SackView := preload("res://scripts/bag_sack_view.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")
const ControlsScript := preload("res://scripts/controls.gd")

const DROP_DISTANCE := 1.0  # metres in front of the player
const POLISH := {"copper": "miedź", "steel": "stal", "aluminium": "aluminium", "lead": "ołów", "plastic": "plastik", "rust": "rdza"}

var is_open := false
var selected := -1  # index in the bag (pickup order), -1 = nothing
var _gs: Node
var _view: SackView
var _was_hud_visible := true
var _world_on := false   # this opening did not pause: friends are in the room (#910)
var _deaf: Array = []    # [node, input, unhandled, unhandled key] switched off while open, for close() to put back

func _ready() -> void:
	layer = 40  # above the HUDs, under the menu (50)
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if is_open:
		var esc := event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE
		# The key itself as well: with the game keys muted (the world goes on) the action no longer matches.
		var bag_key := event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == ControlsScript.key_of("inventory")
		if esc or bag_key or event.is_action_pressed("inventory"):
			close()
			get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
		elif _is_throw_out(event):
			drop_selected()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode in [KEY_W, KEY_Z]:
			if (event as InputEventKey).physical_keycode == KEY_W:
				put_on_cart()
			else:
				take_from_cart()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory") and not get_tree().paused:
		var places := get_node_or_null("/root/Places")
		if places == null or not places.fading:
			open()
			get_viewport().set_input_as_handled()

func open() -> void:
	if is_open:
		return
	is_open = true
	selected = -1
	var net := get_node_or_null("/root/Net")
	_world_on = net != null and net.online   # the same check as the Esc menu (menu.gd _room_open)
	if _world_on:
		_hold_player()
	else:
		get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false  # no "[E] pick up" over the window
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # the torch is the cursor
	_view = SackView.new()
	_view.chosen.connect(select)
	_view.thrown.connect(activate_selected)
	add_child(_view)
	_fill()

func close() -> void:
	if not is_open:
		return
	is_open = false
	if _view != null:
		_view.queue_free()
		_view = null
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	if _world_on:
		_let_player_go()
	else:
		get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---- the world goes on (#910) ----

# As the Esc menu does (menu.gd _hold_player): no game key does anything, and whatever else listens in this place is deaf.
func _hold_player() -> void:
	ControlsScript.mute(true)
	var place: Node = self
	while place.get_parent() != null and place.get_parent() != get_tree().root:
		place = place.get_parent()
	for n: Node in [place] + place.find_children("*", "", true, false):
		if n == self or is_ancestor_of(n):
			continue
		if n.is_processing_input() or n.is_processing_unhandled_input() or n.is_processing_unhandled_key_input():
			_deaf.append([n, n.is_processing_input(), n.is_processing_unhandled_input(), n.is_processing_unhandled_key_input()])
			n.set_process_input(false)
			n.set_process_unhandled_input(false)
			n.set_process_unhandled_key_input(false)

func _let_player_go() -> void:
	ControlsScript.mute(false)
	for d: Array in _deaf:
		if is_instance_valid(d[0]):
			d[0].set_process_input(d[1])
			d[0].set_process_unhandled_input(d[2])
			d[0].set_process_unhandled_key_input(d[3])
	_deaf = []

# Unpaused, things happen to you with the bag open: a guard takes hold, the raid ends, you pass out. The bag shuts, and
# the locks the cuffing and the waiting screen put on your input stay on.
func _process(_delta: float) -> void:
	var player := get_parent()
	if not is_open or not _world_on or player == null:
		return
	var cuffs: Variant = player.get("cuffs")
	var net := get_node_or_null("/root/Net")
	var locked: bool = (cuffs != null and bool(cuffs.grabbed)) or (net != null and net.raid != null and bool(net.raid.waiting))
	if locked or not player.can_process():
		close()
		if locked:
			player.set_process_input(false)

func _exit_tree() -> void:
	if is_open and _world_on:
		ControlsScript.mute(false)   # the place changed under an open bag: the keys must work again

# Right click or Delete throws any thing out; click / Enter does too, except for medicine, which they use (#771).
func _is_throw_out(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	var key := event as InputEventKey
	return (click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT) \
			or (key != null and key.pressed and key.physical_keycode == KEY_DELETE)

func _health() -> Node:
	return get_parent().get_node_or_null("Health") if get_parent() != null else null

func _is_medicine(id: String) -> bool:
	var health := _health()
	return health != null and bool(health.is_medicine(id))

# Click or Enter on the chosen thing. Medicine: the bag closes and you start using it.
func activate_selected() -> void:
	var bag: Array = _gs.state["bag"]
	if selected < 0 or selected >= bag.size():
		return
	var id := String(bag[selected])
	if not _is_medicine(id):
		drop_selected()
		return
	close()
	_health().start_use(id)

func _hud() -> CanvasLayer:
	return get_parent().get_node_or_null("InteractHud") as CanvasLayer if get_parent() != null else null

# ---- content ----

func _fill() -> void:
	_view.show_bag(_gs.state["bag"], fullness(), _gs.bag_weight())
	_caption()

# 0 = empty, 1 = at the weight limit: how full the sack looks.
func fullness() -> float:
	return clampf(_gs.bag_weight() / _gs.bag_capacity(), 0.0, 1.0)

func _caption() -> void:
	var bag: Array = _gs.state["bag"]
	var title := ""
	var about := "Torba jest pusta." if bag.is_empty() else "Poświeć na rzecz, żeby zobaczyć, co to."
	if selected >= 0 and selected < bag.size():
		var id := String(bag[selected])
		var it: Dictionary = GameData.load_data("items")["ITEMS"][id]
		var inside := contents_text(id)
		title = String(it["name"])
		var keys := "Klik albo Enter: użyj\nPrawy klik albo Delete: wyrzuć" if _is_medicine(id) else "Klik albo Enter: wyrzuć"
		about = "%s kg%s\n%s" % [_fmt(float(it["weightKg"])), "" if inside == "" else " · w środku: " + inside, keys]
	var load_text := "Torba: %s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(_gs.bag_capacity())]
	var cart := ScrapCart.reachable(self)
	if cart != null:  # the cart at hand (#850)
		load_text += " · wózek: %s / %s kg" % [_fmt(cart.load_kg()), _fmt(cart.capacity())]
		if title != "":
			about += "\nW: połóż na wózek"
		if not cart.load_ids.is_empty():
			about += "\nZ: zdejmij z wózka (%s)" % String(GameData.load_data("items")["ITEMS"][cart.load_ids.back()]["name"]).to_lower()
	_view.show_choice(selected, title, about, load_text, fullness() > 0.95)

func select(index: int) -> void:
	selected = index
	if is_open:
		_caption()

# Throw the selected piece out of the bag onto the floor ~1 m in front of the player; it can be picked up again.
func drop_selected() -> bool:
	var player := get_parent() as Node3D
	if player == null or selected < 0 or selected >= (_gs.state["bag"] as Array).size():
		return false
	var scene := get_tree().current_scene
	var place_id: String = get_node("/root/Places").current
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var pos := player.global_position + fwd * DROP_DISTANCE
	# Found (or made) before the drop is saved: a new spawner puts out everything saved, which would double this piece.
	var spawner := _spawner_for(scene, place_id)
	var entry: Dictionary = _gs.bag_drop(selected, place_id, pos)
	if entry.is_empty():
		return false
	spawner.spawn_dropped(entry)
	if is_open:
		_view.take_out(selected)
	selected = -1
	if is_open:
		_fill()
	return true

# W: the chosen thing goes onto the cart. Z: the cart's top thing comes back into the bag (#850).
func put_on_cart() -> bool:
	var cart := ScrapCart.reachable(self)
	var bag: Array = _gs.state["bag"]
	if cart == null or selected < 0 or selected >= bag.size() or not cart.add_item(String(bag[selected])):
		return false
	_gs.bag_remove_at(selected)
	if is_open:
		_view.take_out(selected)
	selected = -1
	if is_open:
		_fill()
	return true

func take_from_cart() -> bool:
	var cart := ScrapCart.reachable(self)
	if cart == null or not cart.take_top():
		return false
	selected = -1
	if is_open:
		_fill()
	return true

# The place's floor-items node. Depot 6 names its own differently and keeps them deeper, so look by script.
func _spawner_for(scene: Node, place_id: String) -> Node:
	for n in scene.find_children("*", "Node3D", true, false):
		if n.get_script() == PickupSpawner and n.place_id == place_id:
			return n
	var spawner := PickupSpawner.new()  # a place without floor items yet
	spawner.name = "Pickups"
	spawner.place_id = place_id
	scene.add_child(spawner)
	return spawner

# ---- helpers (static: the tests use them too) ----

static func _fmt(kg: float) -> String:
	var r := snappedf(kg, 0.1)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else str(r)  # "20", not "20.0" (as in JS)

# "miedź 0.4 kg, plastik 1.1 kg" (empty text for pieces with no "contains", like valuables).
static func contents_text(item_id: String) -> String:
	var contains: Dictionary = GameData.load_data("items")["ITEMS"][item_id].get("contains", {})
	var metals: Dictionary = GameData.load_data("metals")["METALS"]
	var parts: Array = []
	for k in contains.keys():
		var nm: String = POLISH.get(k, String((metals.get(k, {}) as Dictionary).get("name", k)))
		var kg := float(contains[k])
		parts.append("%s %s" % [nm, Proc.amount_text(k, kg) if Proc.per_gram(k) else "%s kg" % _fmt(kg)])  # a converter's core is grams
	return ", ".join(parts)

static func size_of(item_id: String) -> Vector2i:
	var sizes: Dictionary = GameData.load_data("inventory")["ITEM_SIZE"]
	if sizes.has(item_id):
		return Vector2i(int(sizes[item_id][0]), int(sizes[item_id][1]))
	var kg := float(GameData.load_data("items")["ITEMS"][item_id]["weightKg"])
	if kg <= 1.0:
		return Vector2i(1, 1)
	if kg <= 3.0:
		return Vector2i(1, 2)
	if kg <= 8.0:
		return Vector2i(2, 2)
	return Vector2i(2, 3)

# The old grid packing, not shown any more: kept for bag_test.gd until the stash screen is rebuilt (#655).
# 1:1 of pack() in src/raid/inventory.js: biggest piece first, each in the first free spot; the grid grows downward.
# Returns { placed: [{index, id, x, y, w, h}], rows }.
static func pack(pieces: Array) -> Dictionary:
	var inv: Dictionary = GameData.load_data("inventory")["INVENTORY"]
	var cols := int(inv["cols"])
	var order: Array = []
	for i in pieces.size():
		order.append({"id": String(pieces[i]), "index": i, "size": size_of(String(pieces[i]))})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var aa: int = a["size"].x * a["size"].y
		var bb: int = b["size"].x * b["size"].y
		return aa > bb or (aa == bb and a["index"] < b["index"]))
	var taken := {}  # Vector2i -> true
	var placed: Array = []
	var rows := int(inv["minRows"])
	for p in order:
		var sz: Vector2i = p["size"]
		var done := false
		var y := 0
		while not done:
			for x in range(0, cols - sz.x + 1):
				if _free(taken, x, y, sz.x, sz.y):
					for j in range(y, y + sz.y):
						for i in range(x, x + sz.x):
							taken[Vector2i(i, j)] = true
					placed.append({"index": p["index"], "id": p["id"], "x": x, "y": y, "w": sz.x, "h": sz.y})
					rows = maxi(rows, y + sz.y)
					done = true
					break
			y += 1
	return {"placed": placed, "rows": rows}

static func _free(taken: Dictionary, x: int, y: int, w: int, h: int) -> bool:
	for j in range(y, y + h):
		for i in range(x, x + w):
			if taken.has(Vector2i(i, j)):
				return false
	return true
