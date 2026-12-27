# The radio knows too much (#1134, magical realism: never explained, no reward, Heat or noise). Once in many days the cellar
# radio types one true line about what you carried out of your last raid. Only statics: what came home is recorded here
# (raid_run.gd), the radio asks for a line and says when it began to type (radio_station.gd).
# Each player's own, nothing over the network. Numbers and words: data/news.json "RADIO_KNOWS".
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const KEY := "radioKnows"   # in GameState.state

static var _guest_memory := {}   # a guest never touches the save (as night_call.gd)

static func config() -> Dictionary:
	return GameData.load_data("news")["RADIO_KNOWS"]

static func memory(gs: Node) -> Dictionary:
	if gs.net_guest:
		return _guest_memory
	if not gs.state.get(KEY) is Dictionary:
		gs.state[KEY] = {}
	return gs.state[KEY]

# A raid ended: what is in the bag now is what really came home. An empty bag leaves nothing to tell.
static func record(gs: Node, place: String, ids: Array) -> void:
	memory(gs)["haul"] = {"place": place, "day": int(gs.state["day"]), "minutes": float(gs.state["minutes"]), "items": ids.duplicate()}

# The cart of a joint raid goes straight to the stash, past the bag: it came home all the same.
static func add(gs: Node, ids: Array) -> void:
	var haul: Variant = memory(gs).get("haul")
	if haul is Dictionary:
		(haul["items"] as Array).append_array(ids)

# The line the radio could type now, {"text", "template"}, or {} on an ordinary day. Changes nothing.
static func pick(gs: Node, dice: RandomNumberGenerator) -> Dictionary:
	var call_mem: Variant = load("res://scripts/night_call.gd")._guest_memory if gs.net_guest else gs.state.get("nightCall", {})
	return line(memory(gs), call_mem, int(gs.state["day"]), float(gs.state["minutes"]), config(), dice)

static func line(mem: Dictionary, call_mem: Dictionary, day: int, minutes: float, cfg: Dictionary, dice: RandomNumberGenerator) -> Dictionary:
	var haul: Variant = mem.get("haul")
	if day < int(cfg["minDay"]) or not haul is Dictionary or (haul["items"] as Array).is_empty():
		return {}
	var age_days := day - int(haul["day"])
	var age := age_days * 1440.0 + minutes - float(haul["minutes"])
	if age_days < 0 or age_days > 1 or age < float(cfg["minAgeMinutes"]) or day < int(mem.get("next", 0)):
		return {}
	var rang := int(call_mem.get("rang", -10))
	if rang == day or rang == day - 1:  # one strange thing at a time
		return {}
	var names: Dictionary = cfg["placeNames"]
	var templates: Array = cfg["templates"]
	var fit: Array = range(templates.size()).filter(func(i: int) -> bool:
		return i != int(mem.get("last", -1)) and (not "{place}" in String(templates[i]) or names.has(haul["place"])))
	var t: int = fit[dice.randi() % fit.size()]
	var text := String(templates[t]).format({"place": names.get(haul["place"], ""), "items": items_text(haul["items"], cfg)})
	return {"text": text, "template": t}

# "Medal, 2× przedłużacz": the first few kinds, as raid_run.gd names_text writes them, then "i inne".
static func items_text(ids: Array, cfg: Dictionary) -> String:
	var kinds: Array = []
	for id in ids:
		if not kinds.has(id):
			kinds.append(id)
	var named := kinds.slice(0, int(cfg["maxNames"]))
	var text: String = load("res://scripts/raid_run.gd").names_text(ids.filter(func(id: Variant) -> bool: return named.has(id)))
	return text + " " + String(cfg["more"]) if kinds.size() > named.size() else text

# It has begun to type: said, whatever happens to it now.
static func say(gs: Node, what: Dictionary, dice: RandomNumberGenerator) -> void:
	var mem := memory(gs)
	var gap: Array = config()["gapDays"]
	mem["said"] = int(gs.state["day"])
	mem["next"] = int(gs.state["day"]) + dice.randi_range(int(gap[0]), int(gap[1]))
	mem["last"] = int(what["template"])
	gs.save_game()

# No telephone in the night of a day on which the line was said (the night has the number of the day it began on).
static func quiet_night(gs: Node, night: int) -> bool:
	var since := int(memory(gs).get("said", -10)) - night
	return since == 0 or since == 1
