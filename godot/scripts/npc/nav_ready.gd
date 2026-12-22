# May the walkable mesh be asked yet (#791)? The navigation map is built on a worker thread, so on a loaded computer the first
# frames after entering a place find it either never built (iteration 0: asking is an engine ERROR) or built but still empty
# (iteration above 0, yet every point answers (0, 0, 0): a guard would be put in the corner of the world).
# NPCs ask here first and stand still until it says yes. Used by guard_patrol.gd and dog_brain.gd.
extends RefCounted

static func ready(node: Node3D) -> bool:
	var map := node.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, node.global_position).is_valid():
		return true
	# Not yet: have the next physics frames build it themselves, instead of waiting for a worker thread that may be seconds away.
	NavigationServer3D.map_set_use_async_iterations(map, false)
	for region in NavigationServer3D.map_get_regions(map):
		NavigationServer3D.region_set_use_async_iterations(region, false)
	return false
