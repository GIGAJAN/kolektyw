# Scrapyard prices and selling (port of src/market/prices.js and selling.js). Pure logic, no nodes: every function takes the
# GameState node, so tests can call them without a scene. Today's prices live in state.prices / state.priceHistory (saved).
# News events (news_logic.gd) push prices here; left out for now: the reputation bonus (priceBonus).
# advance_day() is ported but nothing calls it: Godot has no day clock yet.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const News := preload("res://scripts/news_logic.gd")
const Karma := preload("res://scripts/karma_logic.gd")

# The same numbers as hard-coded in prices.js (they are not in src/data/market.js).
const FLOOR_FACTOR := 0.2  # a price never drops below a fifth of the base price...
const CAP_FACTOR := 3.0    # ...or climbs above three times the base

static func metals() -> Dictionary:
	return GameData.load_data("metals")["METALS"]

static func _market() -> Dictionary:
	return GameData.load_data("market")["MARKET"]

static func _precious() -> Dictionary:
	return GameData.load_data("market")["PRECIOUS"]

# First visit: everything starts at its base price.
static func ensure_prices(gs: Node) -> void:
	var prices: Dictionary = gs.state["prices"]
	var history: Dictionary = gs.state["priceHistory"]
	var all := metals()
	for id in all.keys():
		if not prices.has(id):
			prices[id] = float(all[id]["pricePerKg"])
		if not history.has(id):
			history[id] = [float(prices[id])]

# Today's price per kg for one metal.
static func price_of(gs: Node, metal_id: String) -> float:
	ensure_prices(gs)
	return float(gs.state["prices"][metal_id])

static func is_precious(metal_id: String) -> bool:
	return metal_id in (_precious()["metals"] as Array)

# The price per kg as the buyer pays it to you: today's price less what the talk about lids takes off (#1128).
static func paid_price_of(gs: Node, metal_id: String) -> float:
	return price_of(gs, metal_id) * Karma.price_mult(gs)

# What a buyer pays for `kg` sold in one go, and the price afterwards.
# Precious metals have limited demand: a big batch slides the price down (PRECIOUS in data/market.json).
static func quote_sale(gs: Node, metal_id: String, kg: float) -> Dictionary:
	var price := price_of(gs, metal_id)
	if not is_precious(metal_id):
		return {"pay": kg * price, "newPrice": price}
	var depth_kg := float(_precious()["depthGrams"][metal_id]) / 1000.0
	var k := kg / depth_kg
	return {"pay": price * depth_kg * (1.0 - exp(-k)), "newPrice": price * exp(-k)}

# Call after a sale: precious metals stay cheaper today (and recover over the next days).
static func apply_sale(gs: Node, metal_id: String, kg: float) -> void:
	if not is_precious(metal_id):
		return
	var floor_price := float(metals()[metal_id]["pricePerKg"]) * FLOOR_FACTOR
	var next := maxf(floor_price, roundf(float(quote_sale(gs, metal_id, kg)["newPrice"]) * 10.0) / 10.0)
	gs.state["prices"][metal_id] = next
	var h: Array = gs.state["priceHistory"][metal_id]
	h[h.size() - 1] = next  # today's chart point follows

# Yesterday's price (or today's on day 1), to show the arrow.
static func yesterday_of(gs: Node, metal_id: String) -> float:
	ensure_prices(gs)
	var h: Array = gs.state["priceHistory"][metal_id]
	return float(h[h.size() - 2]) if h.size() > 1 else float(h[h.size() - 1])

# Change since yesterday in per cent (0 when flat).
static func change_percent(gs: Node, metal_id: String) -> float:
	var before := yesterday_of(gs, metal_id)
	return (price_of(gs, metal_id) - before) / before * 100.0 if before > 0.0 else 0.0

# Whole roubles (the buyer rounds). Karma cuts only what is paid here, never the stored price (it would pile up sale by sale).
static func value_of(gs: Node, metal_id: String, kg: float) -> int:
	return roundi(float(quote_sale(gs, metal_id, kg)["pay"]) * Karma.price_mult(gs))

# Sells `kg` (default: all you have). Returns the roubles paid. Does not save: the caller does.
static func sell_metal(gs: Node, metal_id: String, kg := -1.0) -> int:
	var have := float(gs.state["metals"].get(metal_id, 0.0))
	var amount := have if kg < 0.0 else minf(kg, have)
	if not (amount > 0.0):
		return 0
	var pay := value_of(gs, metal_id, amount)
	gs.remove_metal(metal_id, amount)
	apply_sale(gs, metal_id, amount)
	gs.state["money"] = int(gs.state["money"]) + pay
	return pay

static func sell_all(gs: Node) -> int:
	var total := 0
	for id in (gs.state["metals"] as Dictionary).keys():
		total += sell_metal(gs, String(id))
	return total

# A random number between -1 and 1, more often near 0 (three dice make a bell curve).
static func _wobble() -> float:
	return (randf() + randf() + randf() - 1.5) / 1.5

# One new in-game day: every metal takes a random step, with a pull back towards its base price.
static func advance_day(gs: Node) -> void:
	ensure_prices(gs)
	gs.state["day"] = int(gs.state["day"]) + 1
	var cfg := _market()
	# Take yesterday's news push off, let the price walk, then put today's push on (JS prices.js).
	var before := {}
	for id in metals().keys():
		before[id] = News.event_multiplier(gs, String(id))
	News.roll_news_day(gs)
	for id in metals().keys():
		var metal: Dictionary = metals()[id]
		var base := float(metal["pricePerKg"])
		var now := float(gs.state["prices"][id]) / float(before[id])
		var step := now * float(metal["volatility"]) * float(cfg["swing"]) * _wobble()
		var pull := (base - now) * float(cfg["pullToBase"])
		var next := minf(base * CAP_FACTOR, maxf(base * FLOOR_FACTOR, (now + step + pull) * News.event_multiplier(gs, String(id))))
		gs.state["prices"][id] = roundf(next * 10.0) / 10.0
		var h: Array = gs.state["priceHistory"][id]
		h.append(gs.state["prices"][id])
		if h.size() > int(cfg["historyDays"]):
			h.pop_front()

# ---- text helpers (Polish) ----

# 1234.5 -> "1 235 rub."
static func rub_text(n: float) -> String:
	var s := str(absi(int(roundf(n))))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += " "
		out += s[i]
	return ("-" if roundf(n) < 0.0 else "") + out + " rub."

# JS formatPrice: from 100 up whole roubles with spaces, below that one decimal with a comma.
static func price_text(p: float) -> String:
	if p >= 100.0:
		return rub_text(p).trim_suffix(" rub.")
	return ("%.1f" % p).replace(".", ",")

# 80 -> "80 kg", 0.05 -> "50 g", money -> "20 000 rub."
static func format_need(id: String, amount: float) -> String:
	if id == "money":
		return rub_text(amount)
	if amount <= 0.0:
		return "0 kg"
	if amount < 1.0 and not Proc.per_gram(id):
		return "%d g" % maxi(1, roundi(amount * 1000.0))
	return Proc.amount_text(id, amount, 0.1)
