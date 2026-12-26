# The rarely lit tail lanterns of depot 6's wagon graveyard (#1135, depot6_tail_lamps.gd): how often, one pair only, waits while the player is
# near, dies when he comes and stays dead, starts fresh with a new raid, no light nodes, and every lantern really hangs on something.
# Prints TAIL LAMPS OK.
extends SceneTree

const RAILS := 0.26
const TOUCH := 0.03        # m between a hook and what it is nailed to
var _bad := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		push_error("tail lamps test: " + what)

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var depot := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(depot)
	await process_frame
	var lamps := depot.get_node("TailLamps") as Depot6TailLamps
	_check(lamps.eye != null and lamps.eye.name == "Player", "it does not know the player")
	_check(lamps.find_children("*", "Light3D", true, false).is_empty(), "a real light: it would count for stealth")
	_check(lamps.find_children("*", "CollisionObject3D", true, false).is_empty(), "lanterns must not have colliders")
	_check(lamps.find_children("*", "MeshInstance3D", true, false).size() == lamps.lanterns.size() * 2, "two meshes a wagon: tin and glass")
	lamps.set_process(false)   # the test turns the clock itself
	_hang(lamps)
	_often(lamps)
	_night(lamps)
	depot.free()
	if _bad == 0:
		print("TAIL LAMPS OK")
	quit(1 if _bad > 0 else 0)

func _often(lamps: Depot6TailLamps) -> void:
	var n := 4000
	var lit := 0
	var which := {}
	var seen := Vector2(1e9, 0)
	for i in n:
		lamps.roll(i)
		if lamps.pair >= 0:
			lit += 1
			which[lamps.pair] = int(which.get(lamps.pair, 0)) + 1
			seen = Vector2(minf(seen.x, lamps._at), maxf(seen.y, lamps._at))
			_check(lamps._burn >= float(lamps.cfg["burn"][0]) and lamps._burn <= float(lamps.cfg["burn"][1]), "burns %.0f s" % lamps._burn)
	var share := float(lit) / n
	print("lit in %.1f%% of %d raids, by wagon %s, from %.0f to %.0f s" % [share * 100.0, n, which, seen.x, seen.y])
	_check(absf(share - float(lamps.cfg["chance"])) < 0.02, "lit in %.3f of the raids" % share)
	var burnt := which.keys()
	burnt.sort()
	_check(burnt == lamps.burning() and burnt.size() == 2, "the wrong pairs burn: %s" % [burnt])
	_check(seen.x >= float(lamps.cfg["after"][0]) and seen.y <= float(lamps.cfg["after"][1]), "lights at the wrong time")

func _shown(lamps: Depot6TailLamps) -> int:
	return lamps.lanterns.filter(func(l: Dictionary) -> bool: return (l["glow"] as Node3D).visible).size()

func _stand(lamps: Depot6TailLamps, m: float) -> void:   # so many metres in front of the pair
	var node: Node3D = lamps.lanterns[lamps.pair]["node"]
	var ends: Array = lamps.lanterns[lamps.pair]["ends"]
	var mid := node.global_transform * (((ends[0] as Transform3D).origin + (ends[1] as Transform3D).origin) * 0.5)
	lamps.eye.global_position = mid - node.global_transform.basis.z * m

func _run_for(lamps: Depot6TailLamps, s: float) -> void:
	for i in ceili(s / 0.1):
		lamps.step(0.1)

func _night(lamps: Depot6TailLamps) -> void:
	var real := lamps.cfg
	lamps.cfg = real.duplicate(true)
	lamps.cfg["chance"] = 1.0
	lamps.cfg["after"] = [5.0, 5.0]
	lamps.cfg["burn"] = [20.0, 20.0]
	for go in 12:
		lamps.roll(go)
		var name := "raid %d: " % go
		_check(_shown(lamps) == 0, name + "lit from the start")
		_stand(lamps, 20.0)
		_run_for(lamps, 30.0)
		_check(_shown(lamps) == 0 and lamps.state == Depot6TailLamps.WAITING, name + "lit while the player stood 20 m away")
		_stand(lamps, 30.0)
		_run_for(lamps, 1.0)
		_check(_shown(lamps) == 1 and lamps.level > 0.1 and lamps.level < 0.6, name + "should be coming up slowly, is at %.2f" % lamps.level)
		_run_for(lamps, 5.0)
		_check(_shown(lamps) == 1 and lamps.level == 1.0, name + "does not burn")
		if go % 2 == 0:
			_stand(lamps, 13.0)
			_run_for(lamps, 1.0)
			_check(lamps.level == 1.0, name + "died at 13 m")
			_stand(lamps, 11.0)
			_run_for(lamps, 1.0)
			_check(lamps.level > 0.3 and lamps.level < 0.7, name + "should be sinking, is at %.2f" % lamps.level)
			_run_for(lamps, 1.5)
		else:
			_run_for(lamps, 30.0)
		_check(_shown(lamps) == 0 and lamps.state == Depot6TailLamps.DONE, name + "still burns")
		_stand(lamps, 60.0)
		_run_for(lamps, 900.0)
		_check(_shown(lamps) == 0, name + "came back in the same raid")
	lamps.roll(3)
	_check(lamps.state == Depot6TailLamps.WAITING and lamps.level == 0.0, "a new raid does not start fresh")
	lamps.cfg = real

# From the nail of every hook a line goes into the wreck: it must meet it at once. The box behind may not sink into the wreck either.
func _hang(lamps: Depot6TailLamps) -> void:
	for k in lamps.lanterns.size():
		var l: Dictionary = lamps.lanterns[k]
		var i := int(lamps.cfg["pairs"][k]["wagon"])
		_check(int(l["tris"]) <= 1200, "wagon %d: %d triangles in two lanterns" % [i, l["tris"]])
		_check(((l["node"] as Node3D).position).distance_to(Depot6Wrecks.stand(i, RAILS).origin) < 0.001, "wagon %d: not in the wreck's frame" % i)
		var wreck: TriangleMesh = (Depot6Wrecks.model(i)["mesh"] as Mesh).generate_triangle_mesh()
		var tin: PackedVector3Array = (l["node"] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for e in 2:
			var hook: Transform3D = l["ends"][e]
			var out := hook.basis.z
			var hit := wreck.intersect_ray(hook.origin + out * 0.5, -out)
			_check(not hit.is_empty(), "wagon %d, lantern %d: nothing behind the hook" % [i, e])
			if hit.is_empty():
				continue
			var gap := (hook.origin - (hit["position"] as Vector3)).dot(out)
			var clear := INF   # room between the tin and whatever stands behind each of its points
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for q in tin:
				if q.distance_to(hook.origin) > 0.6:
					continue
				var h := hook.affine_inverse() * q
				lo = lo.min(h)
				hi = hi.max(h)
				var back := wreck.intersect_ray(q + out * 0.5, -out)
				if h.z > 0.012 and not back.is_empty():
					clear = minf(clear, (q - (back["position"] as Vector3)).dot(out))
			print("wagon %d, lantern %d: hook %.3f m off, room behind %.3f m, size %s, %d triangles a pair" % [i, e, gap, clear, hi - lo, l["tris"]])
			_check(absf(gap) <= TOUCH, "wagon %d, lantern %d: its hook is %.3f m off the wreck" % [i, e, gap])
			_check(clear > -0.005, "wagon %d, lantern %d: sinks %.3f m into the wreck" % [i, e, -clear])
			_check(hi.z < 0.20, "wagon %d, lantern %d: sticks out %.2f m" % [i, e, hi.z])
