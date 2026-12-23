# The numbers of the cellar phone (#433): the hook for the garage call and the feldsher's visit (#788).
# The garage screen is built elsewhere (vehicles, #434): it sets `PhoneCalls.garage_handler = <Callable>` when it is ready.
# Until then the call only gives a short line of text (shown on the phone screen).
class_name PhoneCalls
extends RefCounted

static var garage_handler := Callable()

const GARAGE_TEXT := "Wiktor: \"Garaż? Przyjedź z kasą, pogadamy. Papierów nie trzeba.\""

# Opens the garage screen if one is connected; returns false when there is none yet (the phone then shows GARAGE_TEXT).
static func open_garage() -> bool:
	if garage_handler.is_valid():
		garage_handler.call()
		return true
	return false

# The feldsher (#788): a nurse from the block who mends everything for money. Price and lines: data/health.json FELDSHER.
const GameData := preload("res://scripts/game_data.gd")

static func feldsher_price(health: Node) -> int:
	var cfg: Dictionary = GameData.load_data("health")["FELDSHER"]
	return int(clampf(ceilf(health.missing_hp()) * float(cfg["rubPerHp"]), float(cfg["minRub"]), float(cfg["maxRub"])))

# What she says on the phone: { "line": String, "offer": rub. to pay, 0 = nothing to agree to }.
static func feldsher_call(gs: Node, health: Node) -> Dictionary:
	var say: Dictionary = GameData.load_data("health")["FELDSHER"]["lines"]
	if health.missing_hp() <= 0.0:
		return {"line": String(say["nothing"]), "offer": 0}
	var price := feldsher_price(health)
	if int(gs.state["money"]) < price:
		return {"line": String(say["poor"]) % price, "offer": 0}
	var legs: bool = health.hp("legs") < health.max_hp("legs")
	var arms: bool = health.hp("arms") < health.max_hp("arms")
	var what := "both" if legs and arms else ("legs" if legs else "arms")
	return {"line": String(say[what]) % price, "offer": price}

# You agreed. Pays and heals; returns her line. Money is checked again (in a room the cash box is shared). The clock stays.
# A guest is healed only once the host has taken the payment (#1038): `answered(line)` then says what she did say,
# her "done" or why there was no visit. Offline and for the host all of this happens before the function returns.
static func feldsher_visit(gs: Node, health: Node, answered := Callable()) -> String:
	if health.has_meta("nurse_coming"):
		return ""
	var call := feldsher_call(gs, health)
	if int(call["offer"]) == 0:
		if answered.is_valid():
			answered.call(String(call["line"]))
		return String(call["line"])
	gs.state["money"] = int(gs.state["money"]) - int(call["offer"])
	health.set_meta("nurse_coming", true)   # not a second bill while the first is on its way
	gs.save_game()  # in a room this also sends the payment to the host (net_state.gd)
	var done := String(GameData.load_data("health")["FELDSHER"]["lines"]["done"])
	gs.after_agreed(func(ok: bool, why: String) -> void:
		if not is_instance_valid(health):
			return
		health.remove_meta("nurse_coming")
		if ok:
			health.heal_all()
			gs.save_game()
		if answered.is_valid():
			answered.call(done if ok else why))
	return done

# A dial ticking back then one line ringing (phone.js playDial), synthesised so it needs no file.
static func make_ring() -> AudioStreamWAV:
	var rate := 22050
	var n := int(1.3 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 433
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		for k in 6:  # six dial ticks
			var u := t - 0.05 - k * 0.075
			if u >= 0.0:
				v += (rng.randf() * 2.0 - 1.0) * 0.5 * _env(u, 0.0005, 0.012) + sin(TAU * 1300.0 * u) * 0.2 * _env(u, 0.0005, 0.01)
		var r := t - 0.7  # then the low warbling ring
		if r >= 0.0:
			v += sin(TAU * 425.0 * r) * (0.5 + 0.5 * sin(TAU * 25.0 * r)) * 0.22 * _env(r, 0.01, 0.35)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

static func _env(t: float, attack: float, decay: float) -> float:
	return minf(1.0, t / attack) * exp(-t / decay)
