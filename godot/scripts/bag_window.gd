# The bag window (Tab or I; Esc closes). Left: weight and a fill bar. Right: the grid with every piece drawn as a little icon
# (port of src/raid/inventory.js: pack(), details). Click a piece to select it; the button below throws it on the floor.
# While it is open the mouse is free and the player stands still (player.gd asks `is_open`).
# later: tool and equipment slots, flashlight filters, scrap value line (not in Godot yet).
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const IconScript := preload("res://scripts/item_icon.gd")

# The JS keys are hard-coded in src/raid/inventory.js (data/controls.json has no bag key), so they live here.
const KEY_OPEN_1 := KEY_TAB
const KEY_OPEN_2 := KEY_I

var is_open := false
var closed_frame := -1  # frame of the last close: player.gd ignores that frame's Esc (it would free the mouse)

var selected := -1  # index in the bag (pickup order), -1 = none
var _gs: Node
var _player: Node
var _weight: Label
var _bar_fill: ColorRect
var _bar: ColorRect
var _grid: Control
var _details: Label
var _drop: Button
var _root: Control

# One piece in the grid: background, icon, brass frame when selected.
class Piece extends Control:
	const PaletteScript := preload("res://scripts/palette.gd")
	const IconScript := preload("res://scripts/item_icon.gd")
	var item_id := ""
	var bag_index := 0
	var chosen := false
	var on_pick: Callable
	func _ready() -> void:
		clip_contents = true  # an icon never spills into the next square
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(PaletteScript.CONCRETE_DARK, 0.55))
		IconScript.paint(self, item_id, size)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), PaletteScript.BRASS if chosen else PaletteScript.FOG_RAID, false, 3.0 if chosen else 1.0)
	func _gui_input(e: InputEvent) -> void:
		var m := e as InputEventMouseButton
		if m != null and m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			on_pick.call(bag_index)

func setup(player: Node) -> void:
	_player = player
	_gs = get_node("/root/GameState")
	layer = 50  # above the retro pass (layer 1) and the other HUDs
	_build()
	_root.visible = false
	_gs.bag_changed.connect(func() -> void:
		if is_open:
			_refresh())

func _make_label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)  # also swallows clicks behind the window
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PaletteScript.PANEL_DARK
	sb.border_color = PaletteScript.WOOD  # wood border like the other panels (moodboard Menus)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(_make_label(26, PaletteScript.BRASS))
	(col.get_child(0) as Label).text = "TORBA"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	# Left: weight and the fill bar.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(190, 0)
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	_weight = _make_label(22, PaletteScript.TEXT_PAPER)
	left.add_child(_weight)
	_bar = ColorRect.new()
	_bar.color = PaletteScript.CONCRETE_DARK
	_bar.custom_minimum_size = Vector2(190, 14)
	left.add_child(_bar)
	_bar_fill = ColorRect.new()
	_bar_fill.color = PaletteScript.BRASS
	_bar_fill.size = Vector2(0, 14)
	_bar.add_child(_bar_fill)
	# Right: the grid.
	_grid = Control.new()
	row.add_child(_grid)
	_details = _make_label(18, PaletteScript.TEXT_PAPER)
	_details.custom_minimum_size = Vector2(0, 90)
	col.add_child(_details)
	_drop = Button.new()
	_drop.focus_mode = Control.FOCUS_NONE
	_drop.add_theme_font_size_override("font_size", 20)
	_drop.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_drop.add_theme_color_override("font_hover_color", PaletteScript.BRASS)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var b := StyleBoxFlat.new()
		b.bg_color = PaletteScript.CONCRETE_DARK if state != "hover" else PaletteScript.RUST
		b.border_color = PaletteScript.BRASS
		b.set_border_width_all(1)
		b.set_content_margin_all(8)
		_drop.add_theme_stylebox_override(state, b)
	_drop.pressed.connect(_on_drop)
	col.add_child(_drop)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_OPEN_1 or k.physical_keycode == KEY_OPEN_2:
		toggle()
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_ESCAPE and is_open:
		close()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func open() -> void:
	is_open = true
	selected = -1
	_root.visible = true
	_refresh()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	is_open = false
	closed_frame = Engine.get_process_frames()
	_root.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Same sizes as the JS game: data/inventory.json ITEM_SIZE, else by weight.
static func size_of(item_id: String, weight_kg: float) -> Vector2i:
	var sizes: Dictionary = GameData.load_data("inventory")["ITEM_SIZE"]
	if sizes.has(item_id):
		return Vector2i(int(sizes[item_id][0]), int(sizes[item_id][1]))
	if weight_kg <= 1.0:
		return Vector2i(1, 1)
	if weight_kg <= 3.0:
		return Vector2i(1, 2)
	if weight_kg <= 8.0:
		return Vector2i(2, 2)
	return Vector2i(2, 3)

# Every piece into the grid: biggest first, each into the first spot it fits (port of pack() in inventory.js).
# Returns { "placed": [{index, id, x, y, w, h}], "rows": n }.
static func pack(pieces: Array) -> Dictionary:
	var inv: Dictionary = GameData.load_data("inventory")["INVENTORY"]
	var cols := int(inv["cols"])
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var order: Array = []
	for i in pieces.size():
		var id := String(pieces[i])
		order.append({"index": i, "id": id, "size": size_of(id, float(items[id]["weightKg"]))})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var aa: int = a["size"].x * a["size"].y
		var bb: int = b["size"].x * b["size"].y
		return aa > bb if aa != bb else int(a["index"]) < int(b["index"]))
	var taken := {}  # Vector2i -> true
	var placed: Array = []
	var rows := int(inv["minRows"])
	for p in order:
		var sz: Vector2i = p["size"]
		var done := false
		var y := 0
		while not done:
			for x in range(0, cols - sz.x + 1):
				var free := true
				for j in sz.y:
					for i in sz.x:
						if taken.has(Vector2i(x + i, y + j)):
							free = false
				if free:
					for j in sz.y:
						for i in sz.x:
							taken[Vector2i(x + i, y + j)] = true
					placed.append({"index": p["index"], "id": p["id"], "x": x, "y": y, "w": sz.x, "h": sz.y})
					rows = maxi(rows, y + sz.y)
					done = true
					break
			y += 1
	return {"placed": placed, "rows": rows}

func _fmt(kg: float) -> String:
	return str(snappedf(kg, 0.1))

func _refresh() -> void:
	var bag: Array = _gs.state["bag"]
	if selected >= bag.size():
		selected = -1
	var cap: float = _gs.bag_capacity()
	_weight.text = "%s / %s kg" % [_fmt(_gs.bag_weight()), _fmt(cap)]
	_bar_fill.size.x = _bar.custom_minimum_size.x * clampf(_gs.bag_weight() / cap, 0.0, 1.0)
	for c in _grid.get_children():
		c.queue_free()
	var inv: Dictionary = GameData.load_data("inventory")["INVENTORY"]
	var cell := float(inv["cellPx"])
	var packed := pack(bag)
	_grid.custom_minimum_size = Vector2(int(inv["cols"]) * cell, int(packed["rows"]) * cell)
	_grid.size = _grid.custom_minimum_size
	for p in packed["placed"]:
		var piece := Piece.new()
		piece.item_id = p["id"]
		piece.bag_index = p["index"]
		piece.chosen = p["index"] == selected
		piece.on_pick = _select
		piece.position = Vector2(p["x"], p["y"]) * cell
		piece.size = Vector2(p["w"], p["h"]) * cell
		_grid.add_child(piece)
	_show_details()

func _select(index: int) -> void:
	selected = index
	_refresh()

func _show_details() -> void:
	if selected < 0:
		_details.text = "Kliknij rzecz, żeby ją obejrzeć." if not (_gs.state["bag"] as Array).is_empty() else "Torba jest pusta."
		_drop.visible = false
		return
	var id := String(_gs.state["bag"][selected])
	var it: Dictionary = GameData.load_data("items")["ITEMS"][id]
	var lines: Array = ["%s · %s kg" % [it["name"], _fmt(float(it["weightKg"]))]]
	match String(it.get("kind", "")):
		"cable":
			var cu := float((it.get("contains", {}) as Dictionary).get("copper", 0.0))
			if cu > 0.0:
				lines.append("Miedzi w środku: %s kg" % _fmt(cu))
			lines.append("W piwnicy: spal w piecu albo obierz na stole.")
		"electronics":
			lines.append("Elektronika: srebro, złoto i miedź w środku.")
		"scrap":
			lines.append("Złom stalowy. W piwnicy: przetop na stal albo sprzedaj w skupie.")
		_:
			lines.append("Kosztowność.")
	_details.text = "\n".join(lines)
	_drop.text = "Wyrzuć: %s" % it["name"]
	_drop.visible = true

func _on_drop() -> void:
	if selected < 0 or _player == null or not _player.has_method("drop_bag_item"):
		return
	_player.call("drop_bag_item", selected)  # the bag_changed signal refreshes the window
	selected = -1
	_refresh()
