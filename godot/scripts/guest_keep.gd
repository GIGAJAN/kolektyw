# What is truly a guest's own while he plays in somebody's room, and how it reaches his own save file (#1038).
# Pure functions; net_state.gd decides when. Nothing of the host's cellar ever goes into that file: it is written from
# the guest's state as it was before he joined, with only these keys (and his raid mark) taken from the game he is in.
extends RefCounted

const PlacesScript := preload("res://scripts/places.gd")  # home_id

# The raid bag, what guards took from it, and his wounds. (The place is written too: always home.)
const OWN := ["bag", "confiscated", "health"]

static func of(state: Dictionary) -> Dictionary:
	var out := {}
	for k: String in OWN:
		var fresh: Variant = [] if k == "bag" else {}
		var v: Variant = state.get(k, fresh)
		out[k] = v.duplicate(true)
	return out

# What he brought: away on a raid only what has LEFT the bag follows; what he picked up there is added once he is
# home. The #1070 rule goes back to this.
static func away(kept: Dictionary, state: Dictionary) -> Dictionary:
	var out := kept.duplicate(true)
	var have: Array = (state.get("bag", []) as Array).duplicate()
	var still: Array = []
	for id: Variant in kept["bag"]:
		var at := have.find(id)
		if at >= 0:
			have.remove_at(at)
			still.append(id)
	out["bag"] = still
	return out

# The bag and the raid mark he is left with if his game ends now (#1266): the one place that says it, for closing,
# leaving, a crash and a dead line. `host_gone`: not his doing, so no mark and the #1070 rule (a guard had him = only
# what he brought). Otherwise all he carries, and the mark, to be paid by settle_quit (raid_run.gd).
static func left_with(kept: Dictionary, state: Dictionary, host_gone: bool, caught: bool) -> Dictionary:
	var bag: Array = kept["bag"] if host_gone and caught else state.get("bag", [])
	return {"bag": bag.duplicate(), "raidOn": "" if host_gone else String(state.get("raidOn", ""))}

# One piece that would not fit the room's vehicle, into his own wardrobe (#1303), counted as save_state.add_item does.
static func shelve(before_room: Dictionary, id: String) -> void:
	for e: Dictionary in before_room["inventory"]:
		if e["item"] == id:
			e["count"] += 1
			return
	before_room["inventory"].append({"item": id, "count": 1})

# His own state as it was before the room, with what is his from the game now.
static func file_of(before_room: Dictionary, held: Dictionary) -> Dictionary:
	var out := before_room.duplicate(true)
	for k: String in OWN:
		out[k] = held[k].duplicate(true)
	out["raidOn"] = held["raidOn"]
	out["place"] = PlacesScript.home_id
	return out

# Did a guard have him when the line went (#1070)? From what HIS machine already has (the copies of the host's guards, his
# eye's tick, his cuffs): a pulled cable looks like a vanished host from here, so it must not be a way out of trouble.
class Alarm extends RefCounted:
	var seen_ago := INF      # game seconds since a guard last had him
	var _quiet := 0.0        # seconds since the host's guards last moved
	var _heard := 0

	func reset() -> void:
		seen_ago = INF
		_quiet = 0.0

	# The count runs only while the host is talking: after a cable is pulled the line takes up to 30 s to be given up,
	# and waiting that out must not wipe the memory.
	func tick(dt: float, guards: NetGuards, player: Node3D, near: float, alive_s: float) -> void:
		var heard: int = guards._seen.hash()
		_quiet = 0.0 if heard != _heard else _quiet + dt
		_heard = heard
		if hands_on(guards, player):
			seen_ago = 0.0
		elif _quiet <= alive_s:
			seen_ago = 0.0 if watched(guards, player, near) else seen_ago + dt

	# Cuffed, being cuffed, or a dog has hold of him.
	static func hands_on(guards: NetGuards, player: Node3D) -> bool:
		if guards._scene != null and is_instance_valid(guards._scene) or not guards._grips.is_empty():
			return true
		var cuffs: Variant = null if player == null else player.get("cuffs")
		return cuffs != null and (bool(cuffs.cuffed) or bool(cuffs.grabbed))

	# A guard would notice him now (the orange eye), or one is giving chase (or a dog is loose) close by.
	static func watched(guards: NetGuards, player: Node3D, near: float) -> bool:
		if player == null or guards._here == null or not is_instance_valid(guards._here):
			return false
		var eye := player.get_node_or_null("StealthEye")
		var st: Object = player.get("stealth")
		if eye != null and st != null:
			var tick: Dictionary = eye.get("tick")
			if not tick.is_empty() and float(st.get("visibility")) * 100.0 >= float(tick["vis"]):
				return true
		for g: Node3D in guards._here.guards:
			if String(g.get_meta("brain_state", "")) in ["chase", "shakedown"] and g.global_position.distance_to(player.global_position) <= near:
				return true
			var dog := g.get_node_or_null("Dog") as Node3D
			if dog != null and String(dog.get("state")) == "loose" and dog.global_position.distance_to(player.global_position) <= near:
				return true
		return false
