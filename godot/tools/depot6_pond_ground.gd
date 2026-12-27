# Writes the shape of the pond's hollow (Depot6Relief, patch "pond", #1155) to data/depot6/pond_ground.json, so the Python bakes know where the
# shore and the bottom are. Run it after every change of that patch in relief.json, then bake the water and the props of the pond again:
#   godot --headless --path godot -s res://tools/depot6_pond_ground.gd
#   python godot/tools/depot_pond_surface.py ; python godot/tools/bake_depot_props.py - pond ; godot --headless --path godot --import
extends SceneTree

func _initialize() -> void:
	Depot6Relief.start()
	var r: Rect2 = Depot6Relief.holes()[0]
	var cell := 0.5
	var nx := int(round(r.size.x / cell)) + 1
	var nz := int(round(r.size.y / cell)) + 1
	var rows := []
	for j in nz:
		var row := []
		for i in nx:
			row.append(snappedf(Depot6Relief.at(minf(r.position.x + i * cell, r.end.x - 0.0001), minf(r.position.y + j * cell, r.end.y - 0.0001)), 0.001))
		rows.append("    " + JSON.stringify(row))
	var f := FileAccess.open("res://data/depot6/pond_ground.json", FileAccess.WRITE)
	f.store_string('{\n  "_comment": "Written by tools/depot6_pond_ground.gd, never by hand (#1155): heights of the ground in the hollow of the pond, a row per z (south first), x runs west to east.",\n  "x0": %s, "z0": %s, "cell": %s,\n  "h": [\n%s\n  ]\n}\n' % [r.position.x, r.position.y, cell, ",\n".join(rows)])
	f.close()
	print("POND GROUND OK: %d x %d" % [nx, nz])
	quit()
