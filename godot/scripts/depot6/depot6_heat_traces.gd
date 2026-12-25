# What the scrap collector of the old heat node left behind on a given game day (#1120). Pure: the same seed and day give the
# same traces on every computer, so a joint raid shows everybody the host's (they already share worldSeed and the day of the
# loot roll). Numbers: data/depot6/heat_traces.json.
extends RefCounted

const FACES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(1, 0), "W": Vector2(-1, 0)}

# -> {set, radio, marks (strokes on the wall now), pieces: [{piece, at, face, inside}], solids, smoke}
static func of(data: Dictionary, world_seed: int, day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("heat traces %d" % world_seed)  # one stream walked day by day: day N never depends on who asked before
	var sets: Dictionary = data["sets"]
	var name := ""
	var radio := false
	var home_days := 0
	for d in maxi(day, 1):
		name = String(_weighted(rng, data["first"] if d == 0 else sets[name]["next"]))
		radio = rng.randf() < float(sets[name]["radio"])
		if sets[name]["home"]:
			home_days += 1
	var t: Dictionary = data["tally"]
	var per_row := int(t["groups"]) * 5
	var marks := 0 if home_days == 0 else (home_days - 1) % per_row + 1
	var out := {"set": name, "radio": radio, "marks": marks, "pieces": [], "solids": [], "smoke": false}
	for id: String in sets[name]["traces"]:
		var e: Dictionary = data["traces"][id]
		out["pieces"].append({"piece": e["piece"], "at": e["at"], "face": e["face"], "inside": e.get("inside", false)})
		out["solids"].append_array(e.get("solids", []))
		out["smoke"] = out["smoke"] or e.get("smoke", false)
	var face: Vector2 = FACES[t["face"]]
	var along := Vector3(face.y, 0.0, -face.x) * float(t["step"])  # to the right of who reads it
	for g in ceili(marks / 5.0):
		var at := Vector3(t["at"][0], t["at"][1], t["at"][2]) + along * g
		out["pieces"].append({"piece": "tally_%d" % (marks - 5 * g) if marks < 5 * g + 5 else ["tally_5", "tally_5b", "tally_5c"][g % 3], "at": [at.x, at.y, at.z], "face": t["face"], "inside": true})
	return out

static func _weighted(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var sum := 0.0
	for k in weights:
		sum += float(weights[k])
	var roll := rng.randf() * sum
	for k in weights:
		roll -= float(weights[k])
		if roll < 0.0:
			return k
	return weights.keys().back()
