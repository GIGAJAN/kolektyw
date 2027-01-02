# The save game (minimal port of src/state.js). Autoload "GameState".
# Same top-level keys and defaults as the JS state, plus "place" (where the player stands).
# Saved to user://save.json as { version, ...state }. Item/metal helpers are ported 1:1; the rest of the logic comes later.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const PlacesScript := preload("res://scripts/places.gd")  # only its PLACES list and home_id

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2  # bump when the saved shape changes in a way old saves can't cope with
const OLD_HOMES := ["cellar", "yard"]  # where you lived before version 2 (#836)

var state: Dictionary = {}
var owns_file := false  # state came from, or went to, the file: a fresh unloaded one must not overwrite a save (#1207)
var net_guest := false  # a guest in a room (#567): the cellar is the host's, nothing of mine is written to disk
var on_commit: Callable  # multiplayer hook (net_state.gd): called by save_game() so shared changes go to the room
var ask_host_take: Callable  # multiplayer hook (net_state.gd): a guest's take from the stash is a request to the host
var put_aside: Callable  # multiplayer hook (net_state.gd): a guest's own surplus goes to HIS home (#1303); true = it is there
var when_agreed: Callable  # multiplayer hook (net_state.gd): tells when the host has accepted what a guest just sent
var save_path := SAVE_PATH  # several players in one test process each have their own file

signal bag_changed
signal bag_refused(item_id: String)  # tried to pick up something too heavy
signal state_replaced  # the whole state was swapped (new game / load): a hosting room sends it to the guests again (net_state.gd)

func _init() -> void:
	reset_state()

func _fresh_state() -> Dictionary:
	return {
		"place": PlacesScript.home_id,  # id from Places (scripts/places.gd)
		"money": 0,
		"day": 1,
		"minutes": 1080,  # data/time.json startMinutes
		"worldSeed": randi() % 1000000000,
		"heat": 0,
		"raidOn": "",  # the place of the raid in progress; still set at launch = the game was closed mid-raid (raid_run.gd, #1207)
		"summons": false,
		"policeDue": false,  # set at midnight while Heat is still >= raidHeat; the cellar plays the raid (heat_logic.gd)
		"karma": {"value": 0.0, "lids": 0, "news": "", "last": ""},  # stolen manhole lids (karma_logic.gd, #1128)
		"inventory": _starting_stash(),  # [{ "item": "extension_cord", "count": 2 }]
		"sausagesGiven": true,  # the stash already got its starting sausages (#324); a save without this key gets them once
		"throwKind": "stone",  # what G throws: the last choice (throwing.gd, #754)
		"bag": [],  # the raid bag: item ids in pickup order (separate from the cellar stash above)
		"picked": {},  # world pickups already taken: { "depot": ["it1"] }
		"lootDay": 0,  # the day of depot 6's standing loot roll (loot_roll.gd, #1101); the seed is worldSeed
		"dropped": {},  # pieces thrown out of the bag, per place: { "depot": [{ "uid": "d1", "item": "medal", "pos": [x, y, z] }] }
		"confiscated": {},  # what guards took and locked in their crate, per place (cuff_props.gd): { "depot6": ["medal"] }
		"cart": {},  # the scrap cart mid-raid, per place (scrap_cart.gd): { "depot": { "pos": [x, y, z], "yaw": 0.0, "load": ["medal"] } }
		"cart_repaired": false,  # the wreck on the allotments is paid for: the cart goes on raids (plots/plots_cart.gd, #852)
		"health": {},  # legs / arms HP, only what was hurt: { "legs": 40 } (player_health.gd); each player's own
		"metals": {},  # kg: { "copper_burnt": 0.8 }
		"prices": {},
		"priceHistory": {},
		"vehicle": "bicycle",  # data/vehicles.json START_VEHICLE: the one you ride now
		"ownedVehicles": ["bicycle"],  # bought in the garage (garage_panel.gd), you may switch between them
		"elevator": {"stage": 0, "donated": {}, "launched": false,  # launched = the finale has been seen (#867)
			"launchDay": 0, "heard": 0, "heardDay": 0},  # #868: the first dawn after it, the radio items heard (elevator_aftermath.gd)
		"sheds": {},  # what you put up on the allotments, paid for once: { "electronics": 1 } (plots/plots_build.gd, #834)
		"crafted": {},
		"nightCall": {},  # the night call (night_call.gd, #1133): each player's own, a guest keeps his in memory
		"radioKnows": {},  # the last raid's haul and when the radio named one (radio_knows.gd, #1134): each player's own
		"shop": {"sold": {}},  # pieces the kiosk sold today: {"d3": {"splint": 1}} (shop_logic.gd)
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

# What the wardrobe holds in a new game: the dog's bait (data/throwing.json SAUSAGE).
func _starting_stash() -> Array:
	var s: Dictionary = GameData.load_data("throwing")["SAUSAGE"]
	return [{"item": String(s["item"]), "count": int(s["startInStash"])}]

func reset_state() -> void:
	state = _fresh_state()
	owns_file = false
	state_replaced.emit()

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

# done(ok, why) runs when the host has taken the last save_game(): at once offline and for the host, later for a guest.
# For what must not happen unless it was really paid for (#1038).
func after_agreed(done: Callable) -> void:
	if net_guest and when_agreed.is_valid():
		when_agreed.call(done)
	else:
		done.call(true, "")

func save_game() -> bool:
	if on_commit.is_valid():
		on_commit.call()
	if net_guest:
		return true  # my own save stays untouched while I play in the host's cellar
	return write_save(state)

# Through a side file, so a game that dies in the middle of writing leaves the old save whole (#1038).
func write_save(what: Dictionary) -> bool:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false  # the game still works, just doesn't save
	var data := what.duplicate(true)
	data["version"] = SAVE_VERSION
	file.store_string(JSON.stringify(data))
	file.close()
	var ok := DirAccess.rename_absolute(save_path + ".tmp", save_path) == OK
	owns_file = owns_file or ok
	return ok

# Copies saved values over fresh defaults, so keys added later keep their defaults and a damaged save can't break the game.
func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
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
	if not fresh["elevator"].has("launched"):  # saved before the finale (#867); the room sync wants the key to be there
		fresh["elevator"]["launched"] = false
	if not fresh["elevator"].has("launchDay"):  # before #868; one that had flown counts from the day it is loaded
		fresh["elevator"]["launchDay"] = int(fresh["day"]) if fresh["elevator"]["launched"] else 0
		fresh["elevator"]["heard"] = 0
		fresh["elevator"]["heardDay"] = 0
	if not parsed.has("cart_repaired"):  # saved before there was a wreck (#852): the cart was his already, it stays his
		fresh["cart_repaired"] = true
	state = fresh
	if float(parsed.get("version", 1)) < 2.0:
		_move_home()
	_forget_removed_places()
	if not parsed.has("sausagesGiven") and parsed.get("inventory") is Array:  # a save from before the sausage
		for e: Dictionary in _starting_stash():
			add_item(e["item"], e["count"])
	state_replaced.emit()
	owns_file = true
	return true

# A save from when home was the cellar (#836): wake on the allotments. What lay on the floor of the old home and its
# yard cannot be walked to any more, so it goes to the stash instead of being lost.
func _move_home() -> void:
	if str(state["place"]) in OLD_HOMES:
		state["place"] = PlacesScript.home_id
	for place_id: String in OLD_HOMES:
		for e: Dictionary in dropped_in(place_id):
			add_item(String(e["item"]))
		(state["dropped"] as Dictionary).erase(place_id)

# A save may name a place that has left the game (#822): wake up at home, forget what lay there.
func _forget_removed_places() -> void:
	if not _place_exists(str(state["place"])):
		state["place"] = PlacesScript.home_id
	for key: String in ["picked", "dropped", "confiscated", "cart"]:
		for place_id: String in (state[key] as Dictionary).keys():
			if not _place_exists(place_id):
				state[key].erase(place_id)

static func _place_exists(id: String) -> bool:
	if PlacesScript.PLACES.has(id) or ResourceLoader.exists("res://scenes/places/%s.tscn" % id):
		return true
	return (GameData.load_data("travel_places")["places"] as Array).any(
			func(p: Dictionary) -> bool: return p["id"] == id or p["scene"] == id)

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

# ---- Stash -> bag (#780). The way back is the sack at the wardrobe (cellar_processing.unload_bag). ----

# Only bag items can be taken: they have an icon entry in data/inventory.json; metals stored by weight have none.
func can_take(item_id: String) -> bool:
	return (GameData.load_data("inventory")["ICONS"] as Dictionary).has(item_id)

# One piece from the stash into the bag. False (and nothing moves) if there is none or the bag is too heavy for it.
# A guest only asks (#905): the host decides who got the last one, the piece arrives with his answer.
func stash_to_bag(item_id: String) -> bool:
	if not can_take(item_id) or not bag_fits(item_id) or count_item(item_id) < 1:
		return false
	if net_guest and ask_host_take.is_valid():
		ask_host_take.call(item_id)
		return false
	remove_item(item_id)
	bag_add(item_id)
	return true

# ---- The bag (src/raid/bag.js): a weight-limited list of item ids ----

# `vehicle_id`: with that vehicle instead of the one in use (#1210).
func bag_capacity(vehicle_id := "") -> float:
	var vehicles: Dictionary = GameData.load_data("vehicles")["VEHICLES"]  # the vehicle adds kg (vehicles.json bonusKg)
	var v: Dictionary = vehicles.get(vehicle_id if vehicle_id != "" else String(state["vehicle"]), {})
	return float(GameData.load_data("player")["PLAYER"]["bagCapacityKg"]) + float(v.get("bonusKg", 0))

func _item_weight(item_id: String) -> float:
	return float(GameData.load_data("items")["ITEMS"][item_id]["weightKg"])

func bag_weight() -> float:
	var kg := 0.0
	for id in state["bag"]:
		kg += _item_weight(String(id))
	return kg

# Small tolerance so 20.0 kg still fits in a 20 kg bag despite rounding.
func bag_fits(item_id: String) -> bool:
	return bag_weight() + _item_weight(item_id) <= bag_capacity() + 1e-9

func bag_add(item_id: String) -> bool:
	if not bag_fits(item_id):
		bag_refused.emit(item_id)
		return false
	state["bag"].append(item_id)
	bag_changed.emit()
	return true

# Takes one piece out (index in pickup order) and returns its id ("" if no such piece).
func bag_remove_at(index: int) -> String:
	var bag: Array = state["bag"]
	if index < 0 or index >= bag.size():
		return ""
	var id := String(bag[index])
	bag.remove_at(index)
	bag_changed.emit()
	return id

# Throws piece number `index` out of the bag onto the floor of a place. Returns the new "dropped" entry ({} if no such piece).
func bag_drop(index: int, place_id: String, pos: Vector3) -> Dictionary:
	var id := bag_remove_at(index)
	if id == "":
		return {}
	var list: Array = _dropped_list(place_id)
	var n := 0
	for e in list:  # the next free "d<number>" in this place
		n = maxi(n, int(String(e["uid"]).substr(1)))
	var entry := {"uid": "d%d" % (n + 1), "item": id, "pos": [pos.x, pos.y, pos.z]}
	list.append(entry)
	return entry

func dropped_in(place_id: String) -> Array:
	return (state["dropped"] as Dictionary).get(place_id, [])

func _dropped_list(place_id: String) -> Array:
	var d: Dictionary = state["dropped"]
	if not d.has(place_id):
		d[place_id] = []
	return d[place_id]

# A dropped piece was picked up again.
func remove_dropped(place_id: String, uid: String) -> void:
	var list: Array = dropped_in(place_id)
	for i in list.size():
		if list[i]["uid"] == uid:
			list.remove_at(i)
			return

# Everything taken comes back on a new game day (#909), so a place's list carries the day it was made ("day:3").
# The mark lives inside the list, not in a key of its own, so a joint raid shares it exactly as it shares the picks.
func is_picked(place_id: String, spot_id: String) -> bool:
	_expire_picked(place_id)
	return spot_id in (state["picked"] as Dictionary).get(place_id, [])

# A list from an earlier day (or from before the mark) is dropped. Older only: a guest's day can lag behind the host's.
# Ids that carry their roll's day ("w1@3", loot_roll.gd) stay one day longer: a raid runs over midnight.
func _expire_picked(place_id: String) -> void:
	var picked: Dictionary = state["picked"]
	if not picked.has(place_id):
		return
	for id: String in picked[place_id]:
		if id.begins_with("day:") and int(id.trim_prefix("day:")) >= int(state["day"]):
			return
	var day := int(state["day"])
	var kept := (picked[place_id] as Array).filter(func(id: String) -> bool: return id.contains("@") and int(id.get_slice("@", 1)) >= day - 1)
	if kept.is_empty():
		picked.erase(place_id)
	else:
		picked[place_id] = ["day:%d" % day] + kept

func mark_picked(place_id: String, spot_id: String) -> void:
	_expire_picked(place_id)
	var picked: Dictionary = state["picked"]
	if not picked.has(place_id):
		picked[place_id] = ["day:%d" % int(state["day"])]
	if not spot_id in picked[place_id]:
		picked[place_id].append(spot_id)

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
