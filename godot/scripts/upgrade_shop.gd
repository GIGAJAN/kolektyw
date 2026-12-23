# Station upgrades by telephone (#1036, port of src/cellar/upgrades.js buyUpgrade + upgradeShop.js): the next level of each
# station, one at a time, delivered at once. An instance is one call: phone_view.gd hands it the keys and writes its words
# at the bottom of the picture (no panel). Rules are static so the test shares them. Numbers: data/upgrade_shop.json.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")

var marked := 0
var _gs: Node
var _line := ""

func _init(gs: Node) -> void:
	_gs = gs
	_line = String(cfg()["lines"]["ask"])

static func cfg() -> Dictionary:
	return GameData.load_data("upgrade_shop")["UPGRADE_SHOP"]

static func _levels(id: String) -> Array:
	return GameData.load_data("upgrades")["UPGRADES"][id]["levels"]

# What can be bought now: {id, level, name, price, desc}, one per station that is in the game and below the top we sell.
static func offers(gs: Node) -> Array:
	var out := []
	for s: Dictionary in cfg()["stations"]:
		if not ResourceLoader.exists(s["script"]):
			continue
		var next := int(gs.state["upgrades"].get(s["id"], 1)) + 1
		var levels := _levels(s["id"])
		if next > int(cfg()["maxLevelSold"]) or next >= levels.size():
			continue
		var l: Dictionary = levels[next]
		out.append({"id": s["id"], "level": next, "name": l["name"], "price": int(l["price"]), "desc": l["desc"]})
	return out

# "" when bought, else "none" (not for sale) or "money"; then nothing has changed. Money leaves the same way as at the
# kiosk (state["money"], then GameState.save_game(), which sends it to the room).
static func buy(gs: Node, id: String) -> String:
	for o: Dictionary in offers(gs):
		if o["id"] != id:
			continue
		if int(gs.state["money"]) < int(o["price"]):
			return "money"
		gs.state["money"] = int(gs.state["money"]) - int(o["price"])
		gs.state["upgrades"][id] = int(o["level"])
		gs.save_game()
		return ""
	return "none"

# [his line, the list and what the marked one does, keys]
func words() -> Array:
	var list := offers(_gs)
	if list.is_empty():
		var said := String(cfg()["lines"]["none"])
		if _line == String(cfg()["lines"]["bought"]):
			said = _line + " " + said
		return [said, "", String(cfg()["footNone"])]
	marked = mini(marked, list.size() - 1)
	var rows := PackedStringArray()
	for i in list.size():
		rows.append(("> " if i == marked else "") + String(cfg()["row"]) % [i + 1, list[i]["name"], list[i]["price"]])
	var body := "\n".join(rows) + "\n" + String(list[marked]["desc"])
	return [_line, body, String(cfg()["foot"]) % [list.size(), int(_gs.state["money"])]]

# True = the key was for this call (digits never dial another number while he is on the line).
func key(code: int) -> bool:
	var n := offers(_gs).size()
	var digit := -1
	if code >= KEY_1 and code <= KEY_9:
		digit = code - KEY_1
	elif code >= KEY_KP_1 and code <= KEY_KP_9:
		digit = code - KEY_KP_1
	if digit >= 0:
		if digit < n:
			marked = digit
	elif code == KEY_W or code == KEY_UP:
		marked = posmod(marked - 1, maxi(n, 1))
	elif code == KEY_S or code == KEY_DOWN:
		marked = posmod(marked + 1, maxi(n, 1))
	elif code == KEY_E or code == KEY_ENTER or code == KEY_KP_ENTER:
		take()
	else:
		return false
	return true

func take() -> void:
	var list := offers(_gs)
	if list.is_empty():
		return
	var why := buy(_gs, list[mini(marked, list.size() - 1)]["id"])
	_line = String(cfg()["lines"][{"": "bought", "money": "poor", "none": "none"}[why]])
	if why == "":
		Sfx.play("coins", float(GameData.load_data("buyers")["BUYER_SOUNDS"]["coins"]))
