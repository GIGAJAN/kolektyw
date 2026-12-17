# Heat and the militia raid rules (pure statics, testable headless). Port of src/cellar/heat.js + police.js.
# Heat itself is raised by smoke (cellar_processing.gd add_smoke); here it cools, arms a raid and the raid takes its share.
# The raid check runs once per midnight (world_clock.gd), the flag is saved as state["policeDue"]; the cellar plays the scene.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func _police() -> Dictionary:
	return GameData.load_data("police")["POLICE"]

static func heat_of(gs: Node) -> float:
	return clampf(float(gs.state["heat"]), 0.0, 100.0)

static func _upgrade(gs: Node, id: String) -> int:
	return int(gs.state["upgrades"].get(id, 1))

static func has_cabinets(gs: Node) -> bool:
	return _upgrade(gs, "storage") >= int(_police()["cabinetLevel"])

static func has_scanner(gs: Node) -> bool:
	return _upgrade(gs, "radio") >= int(_police()["radioLevelScanner"])

# Once per new day (heat.js coolDownHeat).
static func cool_down(gs: Node) -> void:
	var cool := float(GameData.load_data("cellar")["HEAT"]["dailyCooldown"])
	gs.state["heat"] = clampf(float(gs.state["heat"]) - cool, 0.0, 100.0)

# After the night's cooling: still hot means they knock when you next stand in the cellar (police.js armRaidCheck).
static func arm_raid_check(gs: Node) -> void:
	gs.state["policeDue"] = heat_of(gs) >= float(_police()["raidHeat"])

static func raid_due(gs: Node) -> bool:
	return bool(gs.state.get("policeDue", false))  # .get: saves from before #435 have no key

# Called at every midnight: cool, then check.
static func new_day(gs: Node) -> void:
	cool_down(gs)
	arm_raid_check(gs)

# Product of the "militia takes less" factors of what you built (crafting.js raidShareMult).
static func craft_share_mult(gs: Node) -> float:
	var m := 1.0
	var all: Dictionary = GameData.load_data("crafting")["CRAFTING"]
	for id in all.keys():
		if all[id].has("shareMult") and gs.state["crafted"].get(id, false):
			m *= float(all[id]["shareMult"])
	return m

# Share of the ordinary scrap they take at this Heat (0..1): 25% at raidHeat up to 60% at 100, less with cabinets.
static func confiscation_share(gs: Node) -> float:
	var p := _police()
	var t := clampf((heat_of(gs) - float(p["raidHeat"])) / (100.0 - float(p["raidHeat"])), 0.0, 1.0)
	var share := float(p["shareAtRaidHeat"]) + (float(p["shareAtMaxHeat"]) - float(p["shareAtRaidHeat"])) * t
	if has_cabinets(gs):
		share *= float(p["cabinetShareMult"])
	return share * craft_share_mult(gs)

# Takes the stuff, drops Heat to heatAfter, clears the flag, saves. Returns
# { "items": [{name, count}], "metals": [{name, kg}], "safeMetals": bool } for the panel.
static func carry_out_raid(gs: Node) -> Dictionary:
	var p := _police()
	var share := confiscation_share(gs)
	gs.state["policeDue"] = false
	var items: Array = []
	var item_data: Dictionary = GameData.load_data("items")["ITEMS"]
	for e in (gs.state["inventory"] as Array).duplicate():
		var n := int(roundf(float(e["count"]) * share))
		if n > 0 and gs.remove_item(String(e["item"]), n):
			items.append({"name": String(item_data[String(e["item"])]["name"]), "count": n})
	var metals: Array = []
	var metal_data: Dictionary = GameData.load_data("metals")["METALS"]
	var cabinets := has_cabinets(gs)
	for id in (gs.state["metals"] as Dictionary).keys():
		if cabinets and (p["safeMetals"] as Array).has(id):
			continue
		var kg := float(gs.state["metals"][id])
		var take := roundf(kg * share * 10.0) / 10.0
		if take > 0.0 and gs.remove_metal(String(id), minf(take, kg)):
			metals.append({"name": String(metal_data[String(id)]["name"]), "kg": take})
	gs.state["heat"] = float(p["heatAfter"])
	gs.save_game()
	var kept := false
	if cabinets:
		for id in p["safeMetals"]:
			if float(gs.state["metals"].get(id, 0.0)) > 0.0:
				kept = true
	return {"items": items, "metals": metals, "safeMetals": kept}

# Radio bulletin items about the militia (police.js policeBulletin), same shape as news_logic items.
static func bulletin(gs: Node) -> Array:
	var p := _police()
	var scanner := has_scanner(gs)
	if heat_of(gs) < float(p["warnHeatScanner"] if scanner else p["warnHeat"]):
		return []
	var news: Dictionary = GameData.load_data("police")["POLICE_NEWS"]
	var n: Dictionary = news["scanner"] if scanner else news["warning"]
	return [{"headline": String(n["headline"]), "detail": String(n["detail"]), "meaning": "", "note": ""}]

# What the neighbours are up to at this level (heat.js heatMood): {text, tier 0..3}.
static func mood(heat: float) -> Dictionary:
	if heat < 25.0:
		return {"text": "spokój, nikt nic nie czuje", "tier": 0}
	if heat < 50.0:
		return {"text": "sąsiadka pyta, czym tu tak śmierdzi", "tier": 1}
	if heat < 75.0:
		return {"text": "dozorca węszy pod drzwiami", "tier": 2}
	return {"text": "ktoś dzwoni na milicję!", "tier": 3}
