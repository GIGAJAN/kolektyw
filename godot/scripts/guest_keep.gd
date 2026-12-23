# What is truly a guest's own while he plays in somebody's room, and how it reaches his own save file (#1038).
# Pure functions; net_state.gd decides when. Nothing of the host's cellar ever goes into that file: it is written from
# the guest's state as it was before he joined, with only these keys taken from the game he is in now.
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

# Away on a raid only what has LEFT the bag follows (so nothing can be in two places); what he picked up there is not
# his until he is home.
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

# His own state as it was before the room, with what is his from the game now.
static func file_of(before_room: Dictionary, kept: Dictionary) -> Dictionary:
	var out := before_room.duplicate(true)
	for k: String in OWN:
		out[k] = kept[k].duplicate(true)
	out["place"] = PlacesScript.home_id
	return out
