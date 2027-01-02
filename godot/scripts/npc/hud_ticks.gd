# What the HUD shows when several watch you (#1284): each bar on its own takes whoever is best at it, so nobody calms anybody.
#   Guards: every one keeps his OWN entry on a player's eye (his visibility and noise thresholds); the eye's tick is the LOWEST of
#   each, possibly of two different men. The eye is StealthEye for a lone player, NetGuards.RemoteEye for a friend's stand-in.
#   Dogs: merge_dogs, shared by the noise bar and the message to a guest.
# An indicator only: who hears and sees whom is decided in guard_sense.gd and the brains.
extends RefCounted

const ENTRIES := &"hud_ticks"   # meta on an eye: brain instance id -> [vis, noise, his age (s of game time) when he said it]
const NO_VIS := 101.0           # no visibility tick
const NO_NOISE := INF           # no noise tick (101 is a real threshold, #1254)

## One guard's word to this eye.
static func put(eye: Node, brain: GuardBrain, vis: float, noise: float) -> void:
	var entries: Dictionary = eye.get_meta(ENTRIES, {})
	entries[brain.get_instance_id()] = [vis, noise, brain.age]
	_show(eye, entries)

## He says nothing any more; the others' entries stay. Nothing happens to an eye he never spoke to.
static func drop(eye: Node, brain_id: int) -> void:
	var entries: Dictionary = eye.get_meta(ENTRIES, {})
	if entries.erase(brain_id):
		_show(eye, entries)

## Nobody's word counts (a new place).
static func clear(eye: Node) -> void:
	if eye.has_meta(ENTRIES):
		eye.remove_meta(ENTRIES)
	eye.call("set_tick", {})

# The lowest of each over the live entries. Staleness in the holder's own game time, not the computer's clock (#991, #994).
static func _show(eye: Node, entries: Dictionary) -> void:
	var vis := NO_VIS
	var noise := NO_NOISE
	for id: int in entries.keys():
		var holder := (instance_from_id(id) if is_instance_id_valid(id) else null) as GuardBrain
		var e: Array = entries[id]
		# the margin: 24 frames of 1/60 s are not quite 0.4
		if holder == null or holder.age - float(e[2]) > float(holder.cfg["eyeClaimSeconds"]) + 0.0001:
			entries.erase(id)
			continue
		vis = minf(vis, float(e[0]))
		noise = minf(noise, float(e[1]))
	if entries.is_empty():
		eye.remove_meta(ENTRIES)
		eye.call("set_tick", {})
		return
	eye.set_meta(ENTRIES, entries)
	eye.call("set_tick", {"vis": vis, "noise": noise})

## His visibility threshold on the scale of the player's bar. With his torch on you he judges the brighter `lit` (your visibility
## or his beam) but the bar shows only your visibility, so the threshold shrinks by the same share: red exactly when he sees you.
## `inputs`: those of GuardSense.perceive. Without a torch this is `need` unchanged.
static func vis_on_bar(need: float, inputs: Dictionary) -> float:
	var vis := float(inputs.get("vis", 0.0))
	var lit := maxf(vis, float(inputs.get("beam", 0.0)))
	if lit <= vis:
		return need
	return maxf(1.0, need * maxf(1.0, vis * 100.0) / (lit * 100.0))

## Dogs that spoke lately (id -> {dist, noise, smell, hear, deaf}) as one: the LOWEST noise threshold (with its id and dist), smell
## and hear if ANY of them does. A `deaf` one (barked out, just cuffed you) counts only when no dog is listening: it must not
## turn the bar red over one that is. {} = no dog.
static func merge_dogs(dogs: Dictionary) -> Dictionary:
	var out := {}
	var smell := false
	var hear := false
	for id: int in dogs:
		var d: Dictionary = dogs[id]
		smell = smell or bool(d["smell"])
		hear = hear or bool(d["hear"])
		var deaf := bool(d.get("deaf", false))
		if out.is_empty() or (bool(out["deaf"]) and not deaf) or (deaf == bool(out["deaf"]) and float(d["noise"]) < float(out["noise"])):
			out = {"id": id, "dist": d["dist"], "noise": d["noise"], "deaf": deaf}
	if not out.is_empty():
		out["smell"] = smell
		out["hear"] = hear
	return out
