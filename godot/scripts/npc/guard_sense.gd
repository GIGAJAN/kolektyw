# The guard's side of stealth (#539): pure numbers in, numbers out. A port of the watcher half of src/raid/detection.js
# (hearThreshold, heardLoudness, hearingMargin, eyeSensitivity, sightNeeded, sightMargin, fillFactor, coverOfHits, thresholdsFor).
# No nodes, no rays: guard_brain.gd gathers distances, angles and walls from the world and asks here. The player's half
# (how loud, how visible) is stealth_sense.gd; the curves are in data/stealth.json (EYE, HEARING, SPOT, FIGURE), the guard's own
# numbers in data/guard_brain.json.
#
#   HEARING: your noise level (1..100) / distance (about -6 dB each time the distance doubles) against his threshold.
#   SIGHT:   your visibility level (1..100) against what his eye needs at that distance and angle off where he looks.
# Both are given as a MARGIN: 1 or more = he notices you; the nearer to 1, the longer he takes to be sure (fill_factor).
class_name GuardSense
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Steps := preload("res://scripts/stealth_sense.gd")

static func _sec(section: String) -> Dictionary:
	return GameData.load_data("stealth")[section] as Dictionary

# ---- hearing -------------------------------------------------------------------------------------------

## The loudness at which he just hears something: running (level 100) is heard exactly `hear_running` metres away.
static func hear_threshold(hear_running: float) -> float:
	return 100.0 / hear_running

## How loud you arrive at his ears: level / distance (distance counts as at least HEARING.minDistance), times the muffle of walls.
static func heard_loudness(noise_level: float, dist: float, muffle := 1.0) -> float:
	return noise_level * muffle / maxf(float(_sec("HEARING")["minDistance"]), dist)

## 1 or more = he hears you.
static func hearing_margin(noise_level: float, dist: float, threshold: float, muffle := 1.0) -> float:
	return heard_loudness(noise_level, dist, muffle) / threshold

## The noise level at which he would just hear you from this distance (the tick on the noise bar).
static func noise_needed(dist: float, threshold: float, muffle := 1.0) -> float:
	return threshold * maxf(float(_sec("HEARING")["minDistance"]), dist) / muffle

## Walls between his ears and you dull a sound: each cuts it by HEARING.wall, two count at most.
static func wall_muffle(walls: int) -> float:
	return pow(float(_sec("HEARING")["wall"]), clampi(walls, 0, 2))

# ---- sight ---------------------------------------------------------------------------------------------

## 0 = standing still, 1 = walking, 2 = running: movement catches the corner of his eye.
static func move_level_of(kind: String) -> int:
	return 0 if kind == "still" else (2 if kind == "run" else 1)

## How well his eye works at this angle (degrees) off where he looks, 0..1: sharp in the middle (fovea), decent to ~60,
## only shapes and movement to ~100, nothing behind. eye_scale = his coneAngle / EYE.refCone. move_level: see move_level_of.
static func eye_sensitivity(angle_off: float, eye_scale := 1.0, move_level := 0) -> float:
	var e := _sec("EYE")
	var a := absf(angle_off) / eye_scale
	var s: float
	if a <= float(e["fovea"]):
		s = 1.0
	elif a <= float(e["mid"]):
		s = lerpf(1.0, float(e["midSens"]), (a - float(e["fovea"])) / (float(e["mid"]) - float(e["fovea"])))
	elif a <= float(e["edge"]):
		s = lerpf(float(e["midSens"]), float(e["edgeSens"]), (a - float(e["mid"])) / (float(e["edge"]) - float(e["mid"])))
	elif a <= float(e["behind"]):
		s = lerpf(float(e["edgeSens"]), 0.0, (a - float(e["edge"])) / (float(e["behind"]) - float(e["edge"])))
	else:
		return 0.0
	var periphery := clampf((a - float(e["fovea"])) / (float(e["mid"]) - float(e["fovea"])), 0.0, 1.0)
	return minf(1.0, s * (1.0 + float((e["moveBoost"] as Array)[clampi(move_level, 0, 2)]) * periphery))

## The visibility level (1..100+) he needs to just notice you; INF = impossible (too far, or behind him). A person shrinks
## with distance, so the need grows with it; a longer view needs less. `limit` = the farthest he can see you at all
## (view_distance, or the torch range when his beam is on you).
static func sight_needed(dist: float, angle_off: float, view_distance: float, eye_scale := 1.0, move_level := 0, limit := -1.0) -> float:
	if dist > (view_distance if limit < 0.0 else limit):
		return INF
	var e := eye_sensitivity(angle_off, eye_scale, move_level)
	if e <= 0.0:
		return INF
	var eye := _sec("EYE")
	return maxf(1.0, dist * float(eye["perMetre"]) * float(eye["refView"]) / view_distance) / e

## How many times over his threshold you are seen (1 or more = he notices you). vis_level 0..100; cover 0..1 = how much of you
## he sees past obstacles; hidden 0..1 = lying under something.
static func sight_margin(vis_level: float, dist: float, angle_off: float, view_distance: float, eye_scale := 1.0, move_level := 0, cover := 1.0, hidden := 0.0, limit := -1.0) -> float:
	var need := sight_needed(dist, angle_off, view_distance, eye_scale, move_level, limit)
	if is_inf(need):
		return 0.0
	return vis_level * (1.0 - float(_sec("SPOT")["hiddenCut"]) * hidden) * cover / need

## How fast awareness fills for a given margin: 0 below the threshold, SPOT.slowFill .. 1 above (full speed at SPOT.fastMargin).
static func fill_factor(margin: float) -> float:
	if margin < 1.0:
		return 0.0
	var s := _sec("SPOT")
	return lerpf(float(s["slowFill"]), 1.0, clampf((margin - 1.0) / (float(s["fastMargin"]) - 1.0), 0.0, 1.0))

## Cover from the body checks (head, chest): only the head clear (peeking over a crate) = a head alone, FIGURE.headOnly; the
## chest clear = all of you.
static func cover_of(head_clear: bool, chest_clear: bool) -> float:
	if chest_clear:
		return 1.0
	if head_clear:
		return float(_sec("FIGURE")["headOnly"])
	return 0.0

## Light from his own torch on you (0..LIGHT.beam levels as 0..1) -> your visibility with the beam on you, given your posture:
## `posture` = your visibility / the light on you (crouch x0.6, still x0.8 ...), so a crouched man in the beam is less lit
## than a standing one. 0 when no beam.
static func beam_visibility(beam_light: float, posture: float) -> float:
	return clampf(beam_light * clampf(posture, 0.0, 1.0), 0.0, 1.0)

## One look and listen. in: {dist, angle_off (deg), vis (0..1), noise (0..1), move_level, view_distance, eye_scale, hear_running,
## muffle, cover, hidden, beam (0..1: his torch light on you, already x posture), beam_range (m), glass (share of your visibility
## left through a window pane, see_through.gd; 1 = no glass)}.
## out: {sight (margin), hear (margin), lit (the visibility 0..1 used), need (visibility level he needs, INF = cannot)}.
static func perceive(i: Dictionary) -> Dictionary:
	var lit := maxf(float(i.get("vis", 0.0)), float(i.get("beam", 0.0)))
	var limit := maxf(float(i["view_distance"]), float(i.get("beam_range", 0.0))) if float(i.get("beam", 0.0)) > 0.0 else float(i["view_distance"])
	var args_cover := float(i.get("cover", 1.0))
	var mv := int(i.get("move_level", 0))
	var sight := sight_margin(lit * 100.0, float(i["dist"]), float(i["angle_off"]), float(i["view_distance"]), float(i.get("eye_scale", 1.0)), mv, args_cover, float(i.get("hidden", 0.0)), limit) * float(i.get("glass", 1.0))
	var thr := hear_threshold(float(i["hear_running"]))
	var hear := hearing_margin(float(i.get("noise", 0.0)) * 100.0, float(i["dist"]), thr, float(i.get("muffle", 1.0)))
	return {"sight": sight, "hear": hear, "lit": lit, "need": sight_needed(float(i["dist"]), float(i["angle_off"]), float(i["view_distance"]), float(i.get("eye_scale", 1.0)), mv, limit)}

## What the eye HUD ticks show for this watcher: the noise level and the visibility level at which he would just notice you now
## (null = out of reach, no tick). Same inputs as perceive. The noise level may pass 100 (a run on a loud floor, #1254):
## it is out of reach only above what any step can make (StealthSense.noise_limit).
static func thresholds_for(i: Dictionary) -> Dictionary:
	var thr := hear_threshold(float(i["hear_running"]))
	var noise := noise_needed(float(i["dist"]), thr, float(i.get("muffle", 1.0)))
	var limit := maxf(float(i["view_distance"]), float(i.get("beam_range", 0.0))) if float(i.get("beam", 0.0)) > 0.0 else float(i["view_distance"])
	var need := sight_needed(float(i["dist"]), float(i["angle_off"]), float(i["view_distance"]), float(i.get("eye_scale", 1.0)), int(i.get("move_level", 0)), limit)
	need = need / (1.0 - float(_sec("SPOT")["hiddenCut"]) * float(i.get("hidden", 0.0))) / maxf(float(i.get("cover", 1.0)), 0.001)
	need /= maxf(float(i.get("glass", 1.0)), 0.001)
	return {"noise": noise if noise <= Steps.noise_limit() else null, "vis": need if need <= 100.0 else null}
