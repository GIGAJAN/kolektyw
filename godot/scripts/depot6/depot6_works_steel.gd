# What carries the high walkways of the new works halls and what they are there for (#1163): hoist girders, wall brackets, the heat
# pipes under the pipe bridges, ducts of the roof vents. Data: works.json "steel" of a building; the decks: halls/works/levels.json.
class_name Depot6WorksSteel
extends RefCounted

const BEAM := "prop:beam"
const CLAD := "prop:metal_zinc"   # the sheet the pipes are wrapped in; where one is torn off you see the wool

static func build(z: Depot6Zone, s: Dictionary) -> void:
	for g: Dictionary in s.get("girders", []):
		_girder(z, g)
	for b: Dictionary in s.get("brackets", []):
		for at: float in b["at"]:
			_bracket(z, b["axis"], at, float(b["wall"]), float(b["edge"]), float(b["y"]), float(b["foot"]))
	for p: Dictionary in s.get("pipes", []):
		_pipe(z, p)
	for d: Dictionary in s.get("ducts", []):  # sheet steel from a roof vent down over the walkway
		var at := Vector2(d["at"][0], d["at"][1])
		z.box(at.x - 0.45, at.x + 0.45, float(d["y"][0]), float(d["y"][1]), at.y - 0.45, at.y + 0.45, "steel", false)
		z.box(at.x - 0.52, at.x + 0.52, float(d["y"][0]), float(d["y"][0]) + 0.08, at.y - 0.52, at.y + 0.52, BEAM, false)

# An I-beam. "walk": its top is a way of its own; else it lies under a deck. "trolley": [where along it, how far down the hook hangs].
static func _girder(z: Depot6Zone, g: Dictionary) -> void:
	var c := float(g["at"])
	var a: Array = g["a"]
	var y := float(g["top"])
	var low := y - float(g["down"])
	Depot6Works._box(z, g["axis"], a[0], a[1], y - 0.05, y, c - 0.18, c + 0.18, BEAM, true)
	Depot6Works._box(z, g["axis"], a[0], a[1], low + 0.05, y - 0.05, c - 0.05, c + 0.05, BEAM, false)
	Depot6Works._box(z, g["axis"], a[0], a[1], low, low + 0.05, c - 0.15, c + 0.15, BEAM, false)
	if g.has("trolley"):
		var t := float(g["trolley"][0])
		var hook := low - float(g["trolley"][1])
		Depot6Works._box(z, g["axis"], t - 0.28, t + 0.28, low - 0.3, low - 0.04, c - 0.2, c + 0.2, "steel", false)
		Depot6Works._box(z, g["axis"], t - 0.02, t + 0.02, hook, low - 0.3, c - 0.02, c + 0.02, BEAM, false)
		Depot6Works._box(z, g["axis"], t - 0.1, t + 0.1, hook - 0.25, hook, c - 0.06, c + 0.06, "steel", false)

# A slanting strut from the wall (at height `foot`) out to under the edge of a deck, with a flat bar along the deck. In the plane
# across `axis`; `at` = where along `axis`.
static func _bracket(z: Depot6Zone, axis: String, at: float, wall: float, edge: float, y: float, foot: float) -> void:
	const T := 0.1
	z.merge.extrude(PackedVector2Array([Vector2(wall, foot), Vector2(edge, y - T), Vector2(edge, y), Vector2(wall, foot + T * 1.6)]), axis, at - 0.04, at + 0.04, z.palette_name(BEAM))
	Depot6Works._box(z, axis, at - 0.05, at + 0.05, y - 0.08, y, minf(wall, edge), maxf(wall, edge), BEAM, false)
	Depot6Works._box(z, axis, at - 0.1, at + 0.1, foot - 0.15, foot + 0.3, minf(wall, wall + 0.04 * signf(edge - wall)), maxf(wall, wall + 0.04 * signf(edge - wall)), "steel", false)

# A lagged heat pipe. axis "x" / "z": at = [the other of the two, height]; "y": at = [x, z], solid.
static func _pipe(z: Depot6Zone, p: Dictionary) -> void:
	var r := float(p["r"])
	var a: Array = p["a"]
	if p["axis"] == "y":
		var ring := PackedVector2Array()
		for i in 8:
			ring.append(Vector2(p["at"][0], p["at"][1]) + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
		z.merge.prism(ring, a[0], a[1], CLAD)
		z.collider(p["at"][0] - r, p["at"][0] + r, a[0], a[1], p["at"][1] - r, p["at"][1] + r)
		return
	Depot6Pipes.pipe(z, p["axis"], a[0], a[1], p["at"][0], p["at"][1], r, CLAD)
	for e: Variant in p.get("torn", []):
		Depot6Pipes.pipe(z, p["axis"], float(e) - 0.12, float(e) + 0.12, p["at"][0], p["at"][1], r - 0.05, "WOOL_DARK")
	var t := float(a[0]) + 0.6
	while t < float(a[1]) - 0.3:  # a clamp; under a bridge it goes up to the deck
		Depot6Pipes.pipe(z, p["axis"], t, t + 0.12, p["at"][0], p["at"][1], r + 0.03, "prop:metal_rust")
		if p.has("deck"):
			Depot6Works._box(z, p["axis"], t + 0.03, t + 0.09, float(p["at"][1]) + r, float(p["deck"]), float(p["at"][0]) - 0.03, float(p["at"][0]) + 0.03, BEAM, false)
		t += 1.9
