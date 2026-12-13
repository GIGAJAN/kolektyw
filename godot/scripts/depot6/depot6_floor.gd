class_name Depot6Floor
extends RefCounted
# Varied hall floors (#466): one rectangle is cut into bays (x) and strips (z); each piece gets a wear step of the
# same PS1 floor texture (light/base/heavy, they line up) from where it lies, plus a deterministic hash jitter.
# All rules are data: shells.json "hallFloor".

static func _h(a: int, b: int, salt: int) -> float:  # stable 0..1 hash, same on every build
	var n: int = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	return float(absi(n ^ (n >> 16)) % 10000) / 10000.0

# Returns [[x0, x1, z0, z1, material]] covering the rect exactly.
static func pieces(r: Dictionary, f: Dictionary) -> Array:
	var bay := float(f["bay"])
	var xs: Array = [float(r["x0"])]
	var k := floori(float(r["x0"]) / bay) + 1
	while k * bay < float(r["x1"]) - 0.01:
		if k * bay > xs[-1] + 0.5:
			xs.append(k * bay)
		k += 1
	xs.append(float(r["x1"]))
	var half := float(f["trackHalf"])
	var zs: Array = [float(r["z0"]), float(r["z1"])]
	for tz in f["trackZ"]:
		for e in [float(tz) - half, float(tz) + half]:
			if e > float(r["z0"]) + 0.3 and e < float(r["z1"]) - 0.3:
				zs.append(e)
	zs.sort()
	var steps: Array = f["steps"]
	var out := []
	for i in xs.size() - 1:
		var cx: float = (xs[i] + xs[i + 1]) * 0.5
		var at_gate := false
		for gx in f["gateX"]:
			at_gate = at_gate or absf(cx - float(gx)) <= float(f["gateReach"])
		for j in zs.size() - 1:
			var cz: float = (zs[j] + zs[j + 1]) * 0.5
			var on_track := false
			for tz in f["trackZ"]:
				on_track = on_track or absf(cz - float(tz)) < half
			var step := int(f["base"])
			if on_track:
				step = int(f["track"])
			elif cz - float(r["z0"]) < float(f["wallW"]) or float(r["z1"]) - cz < float(f["wallW"]):
				step = int(f["wall"])
			var a := roundi(cx * 10.0)
			var b := roundi(cz * 10.0)
			var jr := _h(a, b, 1)
			if jr < float(f["jitter"]) * 0.5:
				step -= 1
			elif jr < float(f["jitter"]):
				step += 1
			var mat := String(steps[clampi(step, 0, steps.size() - 1)])
			if on_track and at_gate and f.has("gateMat"):
				mat = String(f["gateMat"])
			elif not on_track and f.has("patchMat") and _h(a, b, 2) < float(f["patchChance"]):
				mat = String(f["patchMat"])
			for p in f.get("patches", []):
				if cx >= float(p["x0"]) and cx <= float(p["x1"]) and cz >= float(p["z0"]) and cz <= float(p["z1"]):
					mat = String(p["mat"])
			out.append([xs[i], xs[i + 1], zs[j], zs[j + 1], mat])
	return out
