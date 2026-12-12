# The save game (minimal port of src/state.js). Autoload "GameState".
# Same top-level keys and defaults as the JS state, plus "place" (where the player stands).
# Saved to user://save.json as { version, ...state }. Item/metal helpers are ported 1:1; the rest of the logic comes later.
extends Node

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1  # bump when the saved shape changes in a way old saves can't cope with
const DEFAULT_PLACE := "cellar"

var state: Dictionary = {}

func _init() -> void:
	reset_state()

func _fresh_state() -> Dictionary:
	return {
		"place": DEFAULT_PLACE,  # id from Places (scripts/places.gd)
		"money": 0,
		"day": 1,
		"minutes": 1080,  # data/time.json startMinutes
		"worldSeed": randi() % 1000000000,
		"heat": 0,
		"summons": false,
		"inventory": [],  # [{ "item": "extension_cord", "count": 2 }]
		"metals": {},  # kg: { "copper_burnt": 0.8 }
		"prices": {},
		"priceHistory": {},
		"vehicle": "bicycle",  # data/vehicles.json START_VEHICLE
		"elevator": {"stage": 0, "donated": {}},
		"crafted": {},
		"tools": [],
		"lightFilter": "white",
		"reputation": 0,
		"orders": {"active": [], "offers": [], "offeredDay": 0, "nextId": 1, "delivered": 0, "missed": 0, "notices": []},
		"news": {"active": [], "today": null},
		"chemNotes": {},
		"fuel": 0,
		"upgrades": {
			"stove": 1, "strippingBench": 1, "electronicsBench": 1, "chemLab": 1, "powerTools": 1,
			"scrapStation": 1, "generator": 0, "storage": 1, "radio": 1, "garage": 1,
		},
	}

func reset_state() -> void:
	state = _fresh_state()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false  # the game still works, just doesn't save
	var data := state.duplicate(true)
	data["version"] = SAVE_VERSION
	file.store_string(JSON.stringify(data))
	file.close()
	return true

# Copies saved values over fresh defaults, so keys added later keep their defaults and a damaged save can't break the game.
func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return false
	var fresh := _fresh_state()
	for key in fresh.keys():
		if parsed.has(key) and typeof(parsed[key]) == typeof(fresh[key]):
			fresh[key] = parsed[key]
		elif parsed.has(key) and typeof(fresh[key]) in [TYPE_INT, TYPE_FLOAT] and typeof(parsed[key]) in [TYPE_INT, TYPE_FLOAT]:
			fresh[key] = parsed[key]  # JSON has only floats
	state = fresh
	return true

# ---- Items (pieces) ----

func add_item(item_id: String, count: int = 1) -> void:
	for e in state["inventory"]:
		if e["item"] == item_id:
			e["count"] += count
			return
	state["inventory"].append({"item": item_id, "count": count})

# Returns false (and changes nothing) if you don't have enough.
func remove_item(item_id: String, count: int = 1) -> bool:
	var inv: Array = state["inventory"]
	for i in inv.size():
		if inv[i]["item"] == item_id:
			if inv[i]["count"] < count:
				return false
			inv[i]["count"] -= count
			if inv[i]["count"] == 0:
				inv.remove_at(i)
			return true
	return false

func count_item(item_id: String) -> int:
	for e in state["inventory"]:
		if e["item"] == item_id:
			return int(e["count"])
	return 0

# ---- Metals (kg) ----

func add_metal(metal_id: String, kg: float) -> void:
	state["metals"][metal_id] = float(state["metals"].get(metal_id, 0.0)) + kg

func remove_metal(metal_id: String, kg: float) -> bool:
	var have := float(state["metals"].get(metal_id, 0.0))
	if have < kg - 1e-9:
		return false  # tiny tolerance for rounding
	var left := have - kg
	if left < 1e-9:
		state["metals"].erase(metal_id)
	else:
		state["metals"][metal_id] = left
	return true

# Save when the window is closed (the player can also leave through the pause menu later).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
