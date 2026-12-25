# Depot 6: which place each guard minds this raid (#1117). The host draws once per raid (depot6_guards.gd) from "pois" in
# data/depot6/guards.json; a guest only copies the host's guards. Works on copies: the GameData cache is never written to.
extends RefCounted

## `list`: the guard entries that are spawned. Returns their copies with "route", "start" and "poi" (the place's id) drawn:
## no two on one place; one that "follows" is not drawn, he starts just behind his leader on the leader's route.
static func draw(list: Array, cfg: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate(true)
	var pois: Array = cfg.get("pois", [])
	if pois.is_empty():
		return out
	var rules: Dictionary = cfg["places"]
	var entry := Vector2(float(rules["entry"]["x"]), float(rules["entry"]["z"]))
	var far := float(rules["minStartDistance"])
	var behind := float(rules["followerBehind"])
	var order: Array = range(pois.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	var taken := 0
	for def: Dictionary in out:
		if def.has("follows") or taken >= order.size():
			continue
		var poi: Dictionary = pois[order[taken]]
		taken += 1
		def["poi"] = String(poi["id"])
		def["route"] = (poi["route"] as Array).duplicate(true)
		var followed := out.any(func(d: Dictionary) -> bool: return String(d.get("follows", "")) == String(def["id"]))
		def["start"] = _start(def["route"], entry, far, behind if followed else 0.0, rng)
	for def: Dictionary in out:
		if not def.has("follows"):
			continue
		for lead: Dictionary in out:
			if lead.get("id") == def["follows"] and lead.has("poi"):
				var p := point_behind(lead["route"], int(lead["start"]), behind)
				def["poi"] = lead["poi"]
				def["route"] = [{"x": p.x, "z": p.y}]
				def["start"] = 0
	return out

# A random route point far enough from where you come in, the man `behind` metres back included.
static func _start(route: Array, entry: Vector2, far: float, behind: float, rng: RandomNumberGenerator) -> int:
	var ok: Array[int] = []
	var best := 0
	var best_d := -1.0
	for i in route.size():
		var d := minf(_at(route, i).distance_to(entry), point_behind(route, i, behind).distance_to(entry))
		if d >= far:
			ok.append(i)
		if d > best_d:
			best_d = d
			best = i
	return best if ok.is_empty() else ok[rng.randi_range(0, ok.size() - 1)]

## The spot `metres` back along the loop from route point `i`.
static func point_behind(route: Array, i: int, metres: float) -> Vector2:
	var at := _at(route, i)
	var left := metres
	for n in route.size():
		if left <= 0.0:
			break
		var prev := _at(route, posmod(i - n - 1, route.size()))
		var leg := at.distance_to(prev)
		if leg >= left:
			return at.move_toward(prev, left)
		left -= leg
		at = prev
	return at

static func _at(route: Array, i: int) -> Vector2:
	return Vector2(float(route[i]["x"]), float(route[i]["z"]))
