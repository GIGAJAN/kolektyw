# Market news (port of src/market/events.js + flavour.js). Pure logic on the GameState node, no nodes: tests call it directly.
# state.news = {active: [{id, left, days, real}], today: {kind: "event"|"flavour"|"quiet", id} | null}.
# "real": false is a rumour that turned out wrong: announced, but moves no prices.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const HeatLogic := preload("res://scripts/heat_logic.gd")
const KarmaLogic := preload("res://scripts/karma_logic.gd")
const REACTIVE_WEIGHT := 3

static func _data() -> Dictionary:
	return GameData.load_data("news")

static func _by_id(list: Array, id: String) -> Dictionary:
	for e in list:
		if String(e["id"]) == id:
			return e
	return {}

static func _news(gs: Node) -> Dictionary:
	if not (gs.state.get("news") is Dictionary):
		gs.state["news"] = {"active": [], "today": null}
	return gs.state["news"]

# Metal ids a key of "effects" stands for (a metal id, or a group like "copper" / "all").
static func metals_of(key: String) -> Array:
	var groups: Dictionary = _data()["NEWS"]["groups"]
	var all_metals: Dictionary = GameData.load_data("metals")["METALS"]
	if not groups.has(key):
		return [key] if all_metals.has(key) else []
	var g: Dictionary = groups[key]
	if g.get("metals") == null:
		return all_metals.keys()
	return g["metals"]

static func label_of(key: String) -> String:
	var groups: Dictionary = _data()["NEWS"]["groups"]
	if groups.has(key):
		return String(groups[key]["label"])
	var all_metals: Dictionary = GameData.load_data("metals")["METALS"]
	return String(all_metals[key]["name"]) if all_metals.has(key) else key

# Full on the first day, fading to nothing on the last.
static func _strength(a: Dictionary) -> float:
	return float(a["left"]) / float(a["days"])

# Price multiplier from all running (real) events for one metal, e.g. 1.3 = +30%.
static func event_multiplier(gs: Node, metal_id: String) -> float:
	var m := 1.0
	var events: Array = _data()["EVENTS"]
	for a in _news(gs)["active"]:
		var ev := _by_id(events, String(a["id"]))
		if ev.is_empty() or not bool(a["real"]):
			continue
		for key in ev["effects"].keys():
			if metals_of(String(key)).has(metal_id):
				m *= 1.0 + float(ev["effects"][key]) / 100.0 * _strength(a)
	return m

static func _pick_flavour_id(gs: Node) -> String:
	var stage := int((gs.state["elevator"] as Dictionary).get("stage", 0))
	var orders: Dictionary = gs.state["orders"]
	var pool: Array = []
	var total := 0
	for f in _data()["FLAVOUR"]:
		var fits := true
		if f.has("stage"):
			fits = fits and stage >= int(f["stage"][0]) and stage <= int(f["stage"][1])
		if f.has("orders"):
			fits = fits and int(orders.get("delivered", 0)) >= int(f["orders"])
		if f.has("missed"):
			fits = fits and int(orders.get("missed", 0)) >= int(f["missed"])
		if fits:
			pool.append(f)
			total += REACTIVE_WEIGHT if (f.has("stage") or f.has("orders") or f.has("missed")) else 1
	var roll := randf() * float(total)
	for f in pool:
		roll -= float(REACTIVE_WEIGHT if (f.has("stage") or f.has("orders") or f.has("missed")) else 1)
		if roll < 0.0:
			return String(f["id"])
	return String(pool[0]["id"])

# Once per new day, BEFORE the prices step: ages events, maybe starts one, picks today's bulletin.
# force_id (tests): start that event instead of rolling.
static func roll_news_day(gs: Node, force_id := "") -> void:
	var d := _data()
	var cfg: Dictionary = d["NEWS"]
	var news := _news(gs)
	var kept: Array = []
	for a in news["active"]:
		a["left"] = int(a["left"]) - 1
		if int(a["left"]) > 0:
			kept.append(a)
	news["active"] = kept
	var started: Dictionary = {}
	if force_id != "":
		started = _by_id(d["EVENTS"], force_id)
	elif kept.size() < int(cfg["maxActive"]) and randf() < float(cfg["chancePerDay"]):
		var pool: Array = []
		var total := 0.0
		for e in d["EVENTS"]:
			var running := false
			for a in kept:
				running = running or String(a["id"]) == String(e["id"])
			if not running:
				pool.append(e)
				total += float(e["weight"])
		var roll := randf() * total
		for e in pool:
			roll -= float(e["weight"])
			if roll < 0.0:
				started = e
				break
		if started.is_empty() and not pool.is_empty():
			started = pool[pool.size() - 1]
	if not started.is_empty():
		var days := randi_range(int(started["days"][0]), int(started["days"][1]))
		var real: bool = (not started.has("truth")) or randf() < float(started["truth"])
		news["active"].append({"id": started["id"], "left": days, "days": days, "real": real})
		news["today"] = {"kind": "event", "id": started["id"]}
	elif randf() < float(cfg["flavourChance"]):
		news["today"] = {"kind": "flavour", "id": _pick_flavour_id(gs)}
	else:
		news["today"] = {"kind": "quiet", "id": "quiet"}

static func _days_text(n: int) -> String:
	return "%d %s" % [n, "dzień" if n == 1 else "dni"]

# "Miedź ↑ (+30%) przez 3 dni"
static func _meaning(ev: Dictionary, left: int) -> String:
	var parts: Array = []
	for key in ev["effects"].keys():
		var pct := int(ev["effects"][key])
		parts.append("%s %s (%s%d%%)" % [label_of(String(key)), "↑" if pct > 0 else "↓", "+" if pct > 0 else "", pct])
	return "%s przez %s" % [", ".join(parts), _days_text(left)]

static func _describe(src: Dictionary, active: Dictionary, is_new: bool) -> Dictionary:
	return {
		"headline": ("" if is_new else "Wciąż aktualne: ") + String(src["headline"]),
		"detail": String(src["detail"]),
		"meaning": _meaning(src, int(active["left"])) if (not active.is_empty() and src.has("effects")) else "",
		"note": "Plotka, nie wszystko musi być prawdą." if src.has("truth") else "",
	}

# Hook for later systems (e.g. #435: Heat >= 50 warning): returns extra bulletin items {headline, detail, meaning, note}.
static func extra_items(gs: Node) -> Array:
	return KarmaLogic.bulletin(gs) + HeatLogic.bulletin(gs)

# Today's bulletin: the main item first, then events still running, then extras.
static func todays_bulletin(gs: Node) -> Array:
	var d := _data()
	var news := _news(gs)
	var items: Array = []
	var today = news["today"]
	var main: Dictionary = d["QUIET"]
	var active_today: Dictionary = {}
	if today is Dictionary:
		if today["kind"] == "event":
			main = _by_id(d["EVENTS"], String(today["id"]))
			for a in news["active"]:
				if String(a["id"]) == String(today["id"]):
					active_today = a
		elif today["kind"] == "flavour":
			main = _by_id(d["FLAVOUR"], String(today["id"]))
		if main.is_empty():
			main = d["QUIET"]
	items.append(_describe(main, active_today, true))
	for a in news["active"]:
		if not active_today.is_empty() and String(a["id"]) == String(active_today["id"]):
			continue
		var ev := _by_id(d["EVENTS"], String(a["id"]))
		if not ev.is_empty():
			items.append(_describe(ev, a, false))
	items.append_array(extra_items(gs))
	return items
