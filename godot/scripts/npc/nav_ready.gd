# May the walkable mesh be asked yet (#791)? The navigation map is built on a worker thread, so on a loaded computer the first
# frames after entering a place find it either never built (iteration 0: asking is an engine ERROR) or built but still empty
# (iteration above 0, yet every point answers (0, 0, 0): a guard would be put in the corner of the world).
# NPCs ask ready() first and stand still until it says yes. Used by guard_patrol.gd and dog_brain.gd.
# Do NOT "fix" this by turning async iterations off while the map is being built: it then never finishes (Godot 4.8).
extends RefCounted

const SPAWN_WAIT_MS := 250   # the longest a spawning NPC holds the game for the worker thread (measured: 8 ms at worst under load)

static func ready(node: Node3D) -> bool:
	var map := node.get_world_3d().navigation_map
	return NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, node.global_position).is_valid()

## At spawn (a loading moment): push the map along and give its thread a few milliseconds, so he does not start frozen.
## Gives up at once where there is no mesh region at all; after SPAWN_WAIT_MS he stands and asks ready() every frame.
static func wait(node: Node3D) -> bool:
	var map := node.get_world_3d().navigation_map
	var t0 := Time.get_ticks_msec()
	while not ready(node):
		NavigationServer3D.map_force_update(map)
		if ready(node):
			break
		if NavigationServer3D.map_get_regions(map).is_empty() or Time.get_ticks_msec() - t0 >= SPAWN_WAIT_MS:
			return false
		OS.delay_msec(1)
	return true
