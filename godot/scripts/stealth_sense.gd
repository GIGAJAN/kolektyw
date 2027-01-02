# How noticeable the player is: pure numbers in, numbers out (port of the player's half of src/raid/stealth.js and detection.js).
# No scene, no node: the later guard brain (which will run only on the multiplayer host) and the eye HUD read the same functions,
# so what you see on the eye and what a guard reacts to can never disagree. All tunable numbers: data/stealth.json (LIGHT, NOISE,
# SLOW_WALK, SURFACES, LAMP, SENSE), each with its real-life meaning in src/data/stealth.js.
#
# Two senses, each 0..1 (the HUD shows them as levels 1..100, see level()):
#   HEARING  = noise(): how loud your movement is. A guard hears it when loudness / distance beats his threshold.
#   SIGHT    = visibility(): how well you stand out against the dark. A guard sees it when it beats what his eye needs at that distance.
# Posture helps hiding (crouch x0.6, prone x0.35, standing still x0.8); your own torch gives you away whatever you do.
class_name StealthSense
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func _sec(section: String) -> Dictionary:
	return GameData.load_data("stealth")[section] as Dictionary

## 0..1 to the 1..100 level shown on the HUD.
static func level(x01: float) -> int:
	return clampi(roundi(x01 * 100.0), 1, 100)

## "still" / "walk" / "run" from the share of run speed you move at (SENSE.movingFrom / runFrom).
static func move_kind(speed_frac: float) -> String:
	var s := _sec("SENSE")
	if speed_frac < float(s["movingFrom"]):
		return "still"
	return "run" if speed_frac >= float(s["runFrom"]) else "walk"

static func is_moving(speed_frac: float) -> bool:
	return speed_frac >= float(_sec("SENSE")["movingFrom"])

## How loud one step is on this floor (SURFACES: concrete 1, metal 1.4, sand 0.6, grass 0.7 ...). An unknown name counts as concrete.
static func surface_noise(surface: String) -> float:
	var all := _sec("SURFACES")
	var row: Dictionary = (all[surface] if all.has(surface) else all["concrete"]) as Dictionary
	return float(row["noise"])

## The step sound key of a floor ("stepDirt" ...), for the footsteps later.
static func surface_sound(surface: String) -> String:
	var all := _sec("SURFACES")
	var row: Dictionary = (all[surface] if all.has(surface) else all["concrete"]) as Dictionary
	return String(row["sound"])

## The light on your spot, 0..1, before posture: a little everywhere, plus every lamp that reaches you.
## lamps: plain data [{distance (m to you), range (m), energy (Godot light energy)}, ...] (only lamps with a clear line to you).
## A lamp lights you by perLamp x energy x gain x (1 - distance / range). torch_on: your own torch lights you up fully
## (extra.torch_seen, default 1, is its give-away: a red filter would lower it).
## extra: sky_light (day / bright moon, added to the base), moon (a moon's intensity x LIGHT.moon).
static func light_level(torch_on: bool, lamps: Array, extra: Dictionary = {}) -> float:
	var l := _sec("LIGHT")
	var gain := float(_sec("LAMP")["gain"])
	var light := float(l["base"]) + float(extra.get("sky_light", 0.0)) + float(l["moon"]) * float(extra.get("moon", 0.0))
	for lamp in lamps:
		var reach := float((lamp as Dictionary).get("range", 0.0))
		var d := float(lamp.get("distance", 0.0))
		if reach <= 0.0 or d >= reach:
			continue
		light += float(l["perLamp"]) * float(lamp.get("energy", 1.0)) * gain * (1.0 - d / reach)
	if torch_on:
		light = maxf(light, float(extra.get("torch_seen", 1.0)))
	return clampf(light, 0.0, 1.0)

## How visible you are, 0..1 (JS currentVisibility).
## light: light_level() of your spot. stance: "stand" / "crouch" / "prone". speed_frac: your speed as a share of run speed.
## extra: torch_on (bool: your torch gives you away whatever your posture), torch_seen (0..1, default 1), covered (under a wagon or table),
## hiding (in a wardrobe or locker), skyline (outline against the sky on a roof).
static func visibility(light: float, stance: String, speed_frac: float, extra: Dictionary = {}) -> float:
	var l := _sec("LIGHT")
	var v := light
	if stance == "prone":
		v *= float(l["prone"])
	elif stance == "crouch":
		v *= float(l["crouch"])
	var covered := bool(extra.get("covered", false))
	var hiding := bool(extra.get("hiding", false))
	if covered:
		v *= float(l["covered"])
	if hiding:
		v *= float(l["hiding"])
	if bool(extra.get("skyline", false)) and not covered:
		v *= float(l["skyline"])
	if not is_moving(speed_frac):
		v *= float(l["still"])
	v = clampf(v, 0.0, 1.0)
	if hiding:
		return v  # shut in, the torch light stays inside
	if bool(extra.get("torch_on", false)):
		v = maxf(v, clampf(float(extra.get("torch_seen", 1.0)), 0.0, 1.0))
	return v

## What is left of a step's noise when you go slower than the full pace of your walk / run / crouch (#931).
## share: your real speed over that full pace. All of it from NOISE.paceFull, NOISE.paceFloor of it at NOISE.paceFrom and below.
static func pace_factor(share: float) -> float:
	var n := _sec("NOISE")
	var from := float(n["paceFrom"])
	var t := clampf((share - from) / maxf(0.01, float(n["paceFull"]) - from), 0.0, 1.0)
	return lerpf(float(n["paceFloor"]), 1.0, t)

## How loud one step can get on this floor: a full run on concrete is 1, a loud floor goes past it by its own SURFACES noise,
## up to NOISE.stepMax (#1254). Quiet floors and unknown names stay at 1.
static func step_cap(surface: String) -> float:
	return clampf(surface_noise(surface), 1.0, step_cap_max())

## The loudest any step can get, in HUD levels (NOISE.stepMax x 100): a hearing threshold above it is out of reach for good.
static func noise_limit() -> float:
	return 100.0 * step_cap_max()

static func step_cap_max() -> float:
	return maxf(1.0, float(_sec("NOISE")["stepMax"]))

## The highest hearing threshold that still gets a tick on the HUD (#1254): what a step can reach on the floor under you
## (100 on concrete, past it on a loud floor), or what you make right now if that is more (the pushed cart, a manhole lid).
static func tick_limit(surface: String, noise01: float) -> float:
	return 100.0 * maxf(step_cap(surface), noise01)

## How loud you are, 0..1 (JS reportMovement). Only your own steps on a loud floor may pass 1, up to step_cap(surface).
## stance: "stand" / "crouch" / "prone". move: a kind ("still", "walk", "run", "slow", "slide", "ladder", "vault", "ledge") or a
## speed_frac float (share of run speed, see move_kind). surface: a SURFACES key.
## extra: load (0..1 bag fill: a full bag clanks, NOISE.load), panting (0..1), landing (bool: just landed), fast (bool: ran into a ledge),
## bump (a pickup, a torn cable: 0..1 level ringing right now), sky_noise (rain hushes you: multiplier, default 1),
## pace (real speed as a share of the full pace of this move, default 1: only steps get quieter, see pace_factor),
## limp (hurt legs, default 1: what your feet do is louder, a step and a landing).
static func noise(stance: String, move: Variant, surface: String, extra: Dictionary = {}) -> float:
	var n := _sec("NOISE")
	var kind: String = String(move) if (move is String or move is StringName) else move_kind(float(move))
	var step := 0.0
	var on_foot := true
	var cap := 1.0   # of the step alone (step_cap: only a loud floor under your feet raises it)
	match kind:
		"still":
			step = float(n["still"])
		"ledge":
			step = float(n["ledgeFast"] if bool(extra.get("fast", false)) else n["ledge"])
			on_foot = false
		"vault", "ladder":
			step = float(n[kind])
			on_foot = false
		"slide":
			step = float(n["slide"])
		_:
			if stance == "prone":
				step = float(n["prone"])
			elif stance == "crouch":
				step = float(n["crouch"])
			elif kind == "run":
				step = float(n["run"])
			elif kind == "slow":
				step = float(_sec("SLOW_WALK")["noise"])
			else:
				step = float(n["walk"])
	if step > 0.0 and on_foot:
		# A heavy bag clanks; glass is loud, sand and grass quiet.
		cap = step_cap(surface)
		step = minf(cap, step * (1.0 + float(n["load"]) * float(extra.get("load", 0.0))) * surface_noise(surface))
		if kind != "slide":  # a slide scrapes, it does not step
			step *= pace_factor(float(extra.get("pace", 1.0)))
	var limp := float(extra.get("limp", 1.0))
	# Everything that is not a step stays within 1.
	var other := 0.0
	if bool(extra.get("landing", false)):
		other = float(n["land"]) * limp
	other = maxf(other, float(n["panting"]) * float(extra.get("panting", 0.0)))
	other = maxf(other, float(extra.get("bump", 0.0)))
	var sky := float(extra.get("sky_noise", 1.0))
	return maxf(clampf(step * limp * sky, 0.0, cap), clampf(other * sky, 0.0, 1.0))

## Light from a torch beam on a spot (JS beamStrength): angle off its axis and the half-angle of the beam (radians), distance and reach (m).
## 0..LIGHT.beam; for the guards' torches later (a beam on you lights you up almost fully, however far he stands).
static func beam_strength(angle: float, half_angle: float, dist: float, reach: float) -> float:
	var l := _sec("LIGHT")
	var t := absf(angle) / maxf(half_angle, 0.0001)
	if t >= 1.0 or dist > reach:
		return 0.0
	var rim := 1.0 if t < 0.55 else 1.0 - (t - 0.55) / 0.45  # soft edge, like the spotlight's penumbra
	return float(l["beam"]) * rim * (1.0 - float(l["beamFar"]) * (dist / reach))
