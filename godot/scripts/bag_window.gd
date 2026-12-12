# The bag window (Tab; Tab or Esc closes it). A port of src/raid/inventory.js: a grid where every piece takes as many
# squares as it is big, details of the picked piece and a "Wyrzuć" button that puts it on the floor in front of you.
# The grid is only for show: the WEIGHT (GameState.bag_capacity) is the one limit. Every piece is a drawn icon (bag_icons.gd), the backpack
# on the left bulges with the load. While open the game is paused (the player neither moves nor looks), the mouse is free and
# the interact prompt is hidden. Look: paper sheet of the menus (menu_sheet.gd), colours from palette.gd.
# Added by player.gd next to the BagHud; the player is our parent.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const BagIcons := preload("res://scripts/bag_icons.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")

const DROP_DISTANCE := 1.0  # metres in front of the player
const KIND_COLOURS := {  # pieces without a "skin" colour in data/inventory.json ICONS
	"valuable": Palette.BRASS, "electronics": Palette.CIRCUIT_GREEN, "scrap": Palette.CONCRETE_DARK, "cable": Palette.CONCRETE,
}
const POLISH := {"copper": "miedź", "steel": "stal", "aluminium": "aluminium", "lead": "ołów", "plastic": "plastik", "rust": "rdza"}

var is_open := false
var selected := -1  # index in the bag (pickup order), -1 = nothing
var _gs: Node
var _root: Control
var _content: HBoxContainer
var _font: Font
var _type_font: Font
var _was_hud_visible := true

func _ready() -> void:
	layer = 40  # above the HUDs, under the menu (50)
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	var tw := SystemFont.new()
	tw.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	tw.font_weight = 700
	_type_font = tw

func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if is_open:
		var esc := event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE
		if esc or event.is_action_pressed("inventory"):
			close()
			get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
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
	get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false  # no "[E] pick up" over the window
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.FOG_CELLAR, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var sheet := MenuSheet.new()
	sheet.rnd_seed = 7
	centre.add_child(sheet)
	_content = HBoxContainer.new()
	_content.add_theme_constant_override("separation", 28)
	sheet.add_child(_content)
	_fill()

func close() -> void:
	if not is_open:
		return
	is_open = false
	if _root != null:
		_root.queue_free()
		_root = null
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _hud() -> CanvasLayer:
	return get_parent().get_node_or_null("InteractHud") as CanvasLayer if get_parent() != null else null

# ---- content ----

func _fill() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	var bag: Array = _gs.state["bag"]
	_content.add_child(_left_column(bag))
	var inv: Dictionary = GameData.load_data("inventory")["INVENTORY"]
	var g := Grid.new()
	g.cols = int(inv["cols"])
	g.cell = int(inv["cellPx"])
	g.placed = pack(bag)["placed"]
	g.rows = maxi(int(inv["minRows"]), int(pack(bag)["rows"]))
	g.selected = selected
	g.font = _type_font
	g.names = _short_names(bag)
	g.colours = _colours(bag)
	g.custom_minimum_size = Vector2(g.cols * g.cell, g.rows * g.cell)
	for p in g.placed:  # a drawn icon per piece (clipped to its square)
		var iv := BagIcons.IconView.new(String(bag[p["index"]]))
		iv.position = Vector2(p["x"] * g.cell + 2, p["y"] * g.cell + 2)
		iv.size = Vector2(p["w"] * g.cell - 4, p["h"] * g.cell - 4)
		g.add_child(iv)
	g.picked.connect(select)
	_content.add_child(g)

func _left_column(bag: Array) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(280, 0)
	col.add_theme_constant_override("separation", 8)
	var pack := BagIcons.PackView.new()  # the backpack, bulging with the load
	pack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(pack)
	col.add_child(_label("Torba: %s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(_gs.bag_capacity())], 22, Palette.RUST, _font))
	col.add_child(_label("Rzeczy: %d" % bag.size(), 19, Palette.PANEL_DARK, _font))
	if selected >= 0 and selected < bag.size():
		var id := String(bag[selected])
		var it: Dictionary = GameData.load_data("items")["ITEMS"][id]
		col.add_child(_label(String(it["name"]), 21, Palette.PANEL_DARK, _font))
		col.add_child(_label("Waga: %s kg" % _fmt(float(it["weightKg"])), 18, Palette.PANEL_DARK, _type_font))
		var inside := contents_text(id)
		if inside != "":
			col.add_child(_label("W środku: " + inside, 18, Palette.PANEL_DARK, _type_font))
		var b := MenuScrap.new()
		var cfg: Dictionary = GameData.load_data("menu")["MENU"]["scrap"]
		b.setup("Wyrzuć: " + String(it["name"]), cfg, "card", 5, _font, Palette.PANEL_DARK)
		b.pressed.connect(drop_selected)
		col.add_child(b)
	elif bag.is_empty():
		col.add_child(_label("Torba jest pusta.", 18, Palette.PANEL_DARK, _type_font))
	else:
		col.add_child(_label("Kliknij rzecz, żeby zobaczyć, co to.", 18, Palette.PANEL_DARK, _type_font))
	return col

func _label(text: String, size: int, ink: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func select(index: int) -> void:
	selected = index
	if is_open:
		_fill()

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
	var entry: Dictionary = _gs.bag_drop(selected, place_id, pos)
	if entry.is_empty():
		return false
	var spawner := scene.get_node_or_null("Pickups")
	if spawner == null:  # a place without floor items yet
		spawner = PickupSpawner.new()
		spawner.name = "Pickups"
		spawner.place_id = place_id
		scene.add_child(spawner)
	spawner.spawn_dropped(entry)
	selected = -1
	if is_open:
		_fill()
	return true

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
		parts.append("%s %s kg" % [nm, _fmt(float(contains[k]))])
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

# First word of the name is short enough to fit a 1x1 square.
func _short_names(bag: Array) -> Array:
	var out: Array = []
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	for id in bag:
		out.append(String(items[String(id)]["name"]).split(" ")[0])
	return out

func _colours(bag: Array) -> Array:
	var out: Array = []
	var icons: Dictionary = GameData.load_data("inventory")["ICONS"]
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	for id in bag:
		var ic: Dictionary = icons.get(String(id), {})
		if ic.has("skin"):
			out.append(Color(String(ic["skin"])))
		elif ic.has("board"):
			out.append(Color(String(ic["board"])))
		else:
			out.append(KIND_COLOURS.get(String(items[String(id)].get("kind", "")), Palette.CONCRETE))
	return out

# The grid: empty squares as thin lines, every piece as a plain rectangle with its short name. Click = pick a piece.
class Grid extends Control:
	signal picked(index: int)
	var cols := 8
	var rows := 5
	var cell := 46
	var placed: Array = []
	var names: Array = []
	var colours: Array = []
	var selected := -1
	var font: Font

	func _draw() -> void:
		var line := Color(Palette.PANEL_DARK, 0.45)
		for y in rows:
			for x in cols:
				draw_rect(Rect2(x * cell, y * cell, cell, cell), line, false, 1.5)
		for p in placed:
			var r := Rect2(p["x"] * cell + 2, p["y"] * cell + 2, p["w"] * cell - 4, p["h"] * cell - 4)
			draw_rect(r, Palette.GRID_FILLED)  # the square behind the picture (icons are child nodes)
			var sel: bool = p["index"] == selected
			draw_rect(r, Palette.BRASS if sel else Palette.PANEL_DARK, false, 4.0 if sel else 2.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var cx := int((event as InputEventMouseButton).position.x / cell)
			var cy := int((event as InputEventMouseButton).position.y / cell)
			for p in placed:
				if cx >= p["x"] and cx < p["x"] + p["w"] and cy >= p["y"] and cy < p["y"] + p["h"]:
					picked.emit(p["index"])
					return
			picked.emit(-1)
