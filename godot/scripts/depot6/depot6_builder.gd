# Depot 6, stage 3 (#376): builds the whole grey-box map in _ready() from godot/data/depot6/*.json, in zones that are
# merged per colour (few draw calls), switch off by distance, and carry box colliders. No lights. Loot and cables: data/depot6/loot.json (#404).
# Debug spawn: `godot --path godot res://scenes/places/depot6.tscn -- at=x,z` (facing +z). Default: outside the east gate;
# a trip starts at one of data/depot6/entries.json instead (#1157, depot6_entries.gd).
# Coordinates are the plan's: world position = (x, height, z), exactly as the JS game and the baked depot.glb.
extends Node3D

const LootRoll := preload("res://scripts/loot_roll.gd")
const GameData := preload("res://scripts/game_data.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")
const GATE_SPAWN := Vector2(31.5, 33)  # outside the east gate, looking west (yaw +90 degrees: the player looks along -Z)

# Stage timing for tools/depot6_build_time.gd (#1188): off in the game, the build and its order stay the same.
static var timing_on := false
static var timing: Array = []  # [stage, ms] in build order
static var timing_zones := {}  # zone name -> ms in the merge loop
var _lap_us := 0

var build_ms := 0.0
var zones := {}  # zone name -> Depot6Zone (kept for the tests and the perf script)
var zone_nodes := {}  # zone name -> Node3D
var cells := Depot6Cells.new()
var halls := {}  # hall interiors (#466): collider boxes, prop counts and dropped props per hall, read by the tests
var info := {}  # doors, rects, track runs ...: read by the tests
var old_models := {}  # id -> what Depot6OldModels placed (footprint, scale, collider count), read by the tests
var station_window := {}  # the lit station window: its light and pane (#648), read by the test
var bar: Depot6Bar  # «ПРОМИЛЬЧИК» right of the station (#1123); depot6_doors.gd hangs its front door
var holes: Array[Rect2] = []  # ground holes (x, z, w, d): the transfer-table pit, inspection pits, the tunnel, stairs down
var cfg := {}
var tree_info := {}  # groves, trunks, shrubs, meshes, tris of the groves (#490), read by the tests
var pond := {}  # Depot6Pond.build (#1155), read by the test
var relief := {}  # hills and scarps (Depot6Relief.build, #1147), read by the test
var wild_plots := {}  # the wild allotments (Depot6WildPlots.build, #1147), read by the test
var infra := {}  # poles, heat channel, pump and paths between the places (Depot6Infra.build, #1147), read by the test
var vl10 := {}  # the VL10 under repair in the loco hall (#494): collider spots and bounds, read by the test
var garages := {}  # garage leaves and interiors (Depot6Garages.build, stage 6c part B1), read by the tests
var booth := {}  # foreman's glass booth on the gallery of the loco hall (Depot6ForemanBooth.build, #608), read by the tests
var annex := {}  # rooms of the workshops' annex (Depot6Annex.build, #945), read by the doors and the tests
var wstrip := {}  # service strip of the workshops, 3 floors of rooms (Depot6WorkshopStrip.build, #606), read by the tests
var strip := {}  # canteen + baths and material store interiors (Depot6Strip.build, stage 6c part B2), read by the tests
var office := {}  # office rooms, paint, floors and gate barriers (Depot6Office.build, stage 6c), read by the tests
var yard := {}  # stage 6d (#508): warehouse yard props, ramp steps, weighbridge plate (Depot6Yard.build), read by the tests
var yard_slabs := {}  # paving of the warehouse yard (Depot6YardSlabs.build), read by the tests
var shed := {}  # stage 6d: loco shed props and the sand tower (Depot6Shed.build)
var foundry_yard := {}  # scrap yard, tank farm, pump house, pipe bridges (#506 B): counts, dropped props, routes, read by the test
var works := {}  # the new works buildings (Depot6Works.build, #1163): leaves, locked rooms, stairs; read by the doors and the tests
var under: Dictionary = {}  # see Depot6Under.build
var levels := {}  # stage 5: slabs, stairs, ladders, pits, tunnels (Depot6Levels.build), read by the tests
var nav := Depot6Nav.new()  # walkable mesh for the guards, baked at runtime (#535)
var guards := Depot6Guards.new()  # patrolling guards, spawned when the mesh is ready (#538)
var swing_doors := Depot6Doors.new()  # leaves in the door gaps, opened with E (data/doors.json)
var _segs: Array = []  # wall pieces of the shells, for the doors
var _loot_day := 0  # the day of this raid's loot roll and of the traces at the heat node
var entry_id := ""  # where this trip started (#1157), "" = the east gate; read by the cart and the guards
var _acc := 0.0

# Before every child's _ready: the bike is built at its place there, and the guards' mesh is baked round it (#1157).
func _enter_tree() -> void:
	if Entries.next == "":
		return
	entry_id = Entries.next
	Entries.next = ""   # used once
	Entries.apply(self, entry_id)

func _ready() -> void:
	if timing_on:
		_lap_us = Time.get_ticks_usec()
	# depot6 is not in places.gd yet: do not let "go to the saved place" pull us away when it is opened with F6.
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.autostart = false
	var t0 := Time.get_ticks_usec()
	Depot6Relief.start()  # before _build(): trees, grass and loose things stand on the hills (#1147)
	_lap("relief heights")
	_build()
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	nav.start(self, GATE_SPAWN)  # before update_cells(): every hall interior still has its colliders
	_lap("navmesh: parse colliders")
	swing_doors.build(self, _segs)  # after the mesh took its picture of the colliders: a shut door is no wall for a guard
	Depot6CanteenRooms.paint_door(swing_doors.doors)  # the baths' green one (#1280)
	_lap("swing doors")
	guards.start(self)
	_lap("guards start")
	Depot6Character.install()  # per-building dirt map for the wear shader (#492)
	_lap("dirt map texture (wear shader)")
	Depot6GroundMap.install()  # what ground lies where, read by the ground shader (#559)
	_lap("ground map texture")
	Depot6Surroundings.build(self)  # the wood beyond the fence (#746)
	_lap("surrounding forest")
	Depot6Poplars.build(self)  # planted rows south and east of the works (#1098)
	_lap("poplars")
	add_child(preload("res://scripts/depot6/depot6_hall_clanks.gd").new())  # something metal falls in an empty hall (#1137)
	var meshes := 0
	var tris := 0
	var cols := 0
	for z in zones.values():
		meshes += (z as Depot6Zone).meshes
		tris += (z as Depot6Zone).tris
		cols += (z as Depot6Zone).boxes.size()
	print("DEPOT6 built in %.0f ms: %d zones, %d meshes, %d triangles, %d colliders" % [build_ms, zones.size(), meshes, tris, cols])
	var at := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("at="):
			at = String(a)
	# Default spawn = where depot6.tscn puts the Player (east gate, facing west). Only `at=` moves it, so tools that place
	# the player before the scene is ready (tools/shot.gd) keep working.
	if at != "":
		spawn(at)
	else:
		update_cells()
	_lap("hall clanks, counts, cell update")
	_add_loot()
	add_child(preload("res://scripts/depot6/depot6_phones.gd").new())  # now and then a telephone rings (#1150, data/depot6/phones.json)
	_lap("phones")

# Floor items and wall cables: today's roll over the spots of data/depot6/loot.json + loot_roll.json (#404, #1101). After the build, because the cables snap to the wall
# colliders made in _build() (the flat boxes of the zones, not the hall props).
func _add_loot() -> void:
	var boxes := []
	for z in zones.values():
		for bx in (z as Depot6Zone).boxes:
			if absf(float(bx[2])) < 0.001 and absf(float(bx[3])) < 0.001:  # axis-aligned only: snap_to_wall works on faces
				boxes.append([bx[0], bx[1]])
	var sp := PickupSpawnerScript.new()
	sp.place_id = "depot"  # the travel id (net_loot.gd compares it with the raid's place), not the scene name
	var day := _loot_day
	sp.spots = LootRoll.floor_list(day)
	sp.wall_boxes = boxes
	sp.rest_on_floor = true
	sp.name = "Loot"
	add_child(sp)
	_lap("loot and floor pickups")
	var valve := Depot6WaterValve.new()   # drains the basins of the water works, where some of the loot lies (#1125)
	valve.setup(zone_nodes["water"], sp)
	add_child(valve)
	if get_node("/root/GameState").state["cart_repaired"]:  # until the wreck at home is repaired there is none (#852)
		var cart := preload("res://scripts/scrap_cart.gd").placed("depot")  # the handcart by the vehicle (#850, data/cart.json)
		cart.set("spot_override", Entries.cart_spot(entry_id))
		add_child(cart)
	var stones := PickupSpawnerScript.new()   # the throwing stones (#323): own file, so the loot numbers stay put
	stones.place_id = "depot"
	stones.data_name = "depot6/stones"
	stones.name = "Stones"
	add_child(stones)
	_lap("valve, cart, stones")
	preload("res://scripts/fuse_box.gd").add_all(self, boxes, LootRoll.box_cfg(day))  # electrical boxes on the walls (#846, data/depot6/boxes.json)
	_lap("fuse boxes (snap to wall)")
	add_child(preload("res://scripts/live_wire.gd").new())  # the low live wire over the siding (#768)
	_lap("live wire")
	var cuff_props := CuffPropsScript.new()   # the bits of wire and the sharp edges (#241, data/cuffing.json)
	cuff_props.place_id = "depot6"
	cuff_props.name = "CuffProps"
	add_child(cuff_props)
	_lap("cuff props")
	var floors := Depot6Surface.new()   # which floor a stone lands on (metal rings, grass swallows it)
	floors.name = "Surface"
	add_child(floors)
	_lap("floor surface map")
	var tagged: Dictionary = GameData.load_data("throwing")["DEPOT6_SURFACE"]["tagged"]
	for zn in tagged:   # wagons, buffer stops and fences are steel: tag their collider bodies (player_stealth.gd reads the same tag)
		var body: Node = zone_nodes[zn].get_node_or_null("Colliders") if zone_nodes.has(zn) else null
		if body != null:
			body.set_meta("surface", String(tagged[zn]))
	_lap("surface tags")

func _exit_tree() -> void:
	Depot6Character.clear()  # other places keep the plain wear layers
	Depot6GroundMap.clear()
	Depot6Relief.clear()
	Depot6Shapes.clear()

func _process(delta: float) -> void:
	_acc += delta
	if _acc >= float(cfg.get("cellCheckSeconds", 0.25)):  # a few times per second, not every frame
		_acc = 0.0
		update_cells()

# Moves the player: "at=x,z" faces +z (debug), anything else is the east-gate spawn facing west.
func spawn(arg := "") -> void:
	var pos := GATE_SPAWN
	var yaw := PI / 2.0
	if arg.begins_with("at="):
		var parts := arg.substr(3).split(",")
		if parts.size() == 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
			pos = Vector2(float(parts[0]), float(parts[1]))
			yaw = PI
	var player := get_node_or_null("Player") as CharacterBody3D
	if player != null:
		player.position = Vector3(pos.x, 0.02, pos.y)
		player.rotation.y = yaw
		player.velocity = Vector3.ZERO
	var marker := get_node_or_null("Spawn") as Node3D
	if marker != null:
		marker.position = Vector3(pos.x, 0.0, pos.y)
		marker.rotation.y = yaw
	update_cells()

func update_cells() -> void:
	var player := get_node_or_null("Player") as Node3D
	if player != null:
		cells.update(player.global_position.x, player.global_position.z)

# Books the time since the previous call under `stage`.
func _lap(stage: String) -> void:
	if not timing_on:
		return
	var now := Time.get_ticks_usec()
	timing.append([stage, (now - _lap_us) / 1000.0])
	_lap_us = now

func _is_member(m: String, id: String) -> bool:
	return m == id or (m.ends_with("*") and id.begins_with(m.substr(0, m.length() - 1)))

func _build() -> void:
	cfg = GameData.load_data("depot6/shells")
	Depot6Moon.apply(self)  # disc in the sky + moonlight from one direction (#648)
	var areas := GameData.load_data("depot6/areas")
	var bld := GameData.load_data("depot6/buildings")
	var trk := GameData.load_data("depot6/tracks")
	var lv := GameData.load_data("depot6/levels")
	var lh := Depot6Levels.holes(lv, trk["TRACKS"])
	var depot2 := GameData.load_data("depot2")
	var st: Dictionary = cfg["streaming"]
	var zone_cell: Dictionary = st["zoneCell"]
	var names := (cfg["zones"] as Dictionary).keys() + ["base", "ground", "tracks", "rolling", "fences", "trees", "old", "bounds", "levels", "footbridge", "bar", "busStop", "worksYard", "worksTunnel", "worksWalks"]
	for n in names:
		zones[n] = Depot6Zone.new(n, cfg, float(zone_cell.get(n, st["cell"])))

	var zone_of_id := func(id: String) -> Depot6Zone:
		var hit := []
		for zn in cfg["zones"]:
			for m in cfg["zones"][zn]:
				if _is_member(m, id):
					hit.append(zn)
		if hit.size() != 1:
			push_error("depot6: item %s is in %d zones (must be exactly one)" % [id, hit.size()])
			return zones["halls"]
		return zones[hit[0]]
	_lap("json data and empty zones")

	# 1. walls, roofs and doors of the buildings
	var skip: Array = cfg["skip"]
	var items: Array = (bld["ITEMS"] as Array).filter(func(it): return not skip.has(it["id"]))
	var buildings: Array = items.filter(func(it): return not it.has("works") and (cfg["wallKinds"] as Array).has(it["kind"]) and not (cfg["props"] as Array).has(it["id"]) and not (cfg.get("oldModels", {}) as Dictionary).has(it["id"]))
	var rects := []
	for it in buildings:
		rects.append_array(Depot6Walls.rects_of(it, cfg))
	var segs := Depot6Walls.layout(rects)
	_segs = segs
	var doors := Depot6Walls.make_doors(buildings, segs, cfg, areas["ROADS"])
	var zone_cache := {}
	for it in items:
		zone_cache[it["id"]] = zone_of_id.call(it["id"])
	Depot6Walls.emit_walls(segs, doors, func(r): return zone_cache[r["id"]], cfg)
	_lap("walls and doors")
	var cobra := Depot6CobraLamps.build(GameData.load_data("depot6/lamps"), rects + Depot6Works.rects(), func(id: String): return zone_cache[id])  # #478
	_lap("cobra lamps")
	Depot6Skins.build(items, func(id): return zone_cache[id], cfg)  # whole-building shapes and their porches (#804)
	_lap("building skins")
	Depot6WallDetails.build(func(id): return zone_cache[id], cfg)  # gutters, gate leaves, signs, cables, junk (#477 B)
	_lap("wall details")
	for r in rects:
		if not Depot6Roofs.in_group(String(r["id"]), cfg):
			Depot6Roofs.roof_for(zone_cache[r["id"]], r, cfg)
	var group_roofs := Depot6Roofs.group_roofs(items, func(id): return zone_cache[id], cfg)
	rects.append_array(Depot6Works.rects())  # their own walls and roofs come from depot6_works.gd (#1163)
	_lap("roofs")
	doors.append_array(Depot6Works.outer_doors())
	works = Depot6Works.build(func(id: String) -> Depot6Zone: return zone_cache[id], cfg)
	Depot6Works.add_locked(self, works)
	Depot6CanteenRooms.build(func(id: String) -> Depot6Zone: return zone_cache[id])  # #1280
	_lap("works buildings")
	var roof_ladders := Depot6RoofWalk.ladders(self, group_roofs, cfg)  # over the hall roof, tooth by tooth
	_lap("roof ladders")

	# 2. patches, dock, bund, shelter, containers, tanks, chimneys
	for it in items:
		var zone: Depot6Zone = zone_cache[it["id"]]
		if (cfg["props"] as Array).has(it["id"]):
			Depot6Props.prop_for(zone, it, cfg)
		if (cfg["patchKinds"] as Array).has(it["kind"]) or (cfg["patchColor"] as Dictionary).has(it["id"]):
			Depot6Props.patch(zone, it["rect"], Depot6Ground.GROUND, cfg)  # the ground map says what lies there: no straight edges (#692)
	Depot6Props.tanks(zones["tanks"], bld["TANKS"], cfg)
	Depot6Props.chimney(zones["strip"], bld["CHIMNEYS"], 0, cfg)
	Depot6Props.chimney(zones["foundry"], bld["CHIMNEYS"], 1, cfg)
	Depot6Foundry.build(zones["foundry"], cfg)
	_lap("props, tanks, chimneys, foundry")

	# 3. hall cell interiors (own nodes, switched by update_cells())
	var rects_by_id := {}
	for r in rects:
		if not rects_by_id.has(r["id"]):
			rects_by_id[r["id"]] = []
		rects_by_id[r["id"]].append(r)
	var stairs_up := (lv["STAIRS_UP"] as Array).map(func(st): return Depot6Levels.rect(st["rect"]))
	cells.build_zones(rects_by_id, doors, bld["BACK"], cfg, lh["open"], stairs_up, lh["cellars"])  # nodes are made in step 6, after tracks and wagons joined them
	_lap("hall interiors (cells)")

	# 4. ground, fences, trees, and what the old depot had (grey)
	var map: Dictionary = trk["MAP"]
	for it in items:  # the transfer-table pit: a hole in the ground, a pit with ramps and a deck instead of the old flat patch
		if it["id"] == "table":
			holes.append(Depot6Table.hole(it))
			Depot6Table.build(zone_cache["table"], it, float(trk["TABLE"]["stopZ"]), cfg["tracks"], cfg)
	for h in lh["all"]:
		holes.append(h)
	holes.append_array(Depot6WaterStation.holes())  # the settling basins of the water works (#1125)
	var dry := holes.duplicate()  # the trees do not hear of the pond, or their dice would fall otherwise and old trees would jump (#1155)
	holes.append_array(Depot6Relief.holes())
	holes.append_array(Depot6Under.rects("open"))
	Depot6Ground.base(zones["base"], map, cfg, holes + Depot6Under.ground_holes())  # the roads over the new corridors stay whole (#1164)
	_lap("ground base, pit, holes")
	relief = Depot6Relief.build(zones["base"], self, Depot6GroundMap.material())  # zone "base" is never switched off
	_lap("relief mesh")
	pond = Depot6Pond.build(self)  # water and the angler's jetty (#1155)
	_lap("pond")
	var bridge := [Depot6Levels.rect(bld["BRIDGE"]["deck"])]  # the footbridge and its stairs (#724): nothing grows there, its floor is steel
	for s: Dictionary in bld["BRIDGE"]["stairs"]:
		bridge.append(Depot6Levels.rect(s["rect"]))
	var bushes := Depot6Ground.areas_and_roads(zones["ground"], areas, cfg, holes, trk["TRACKS"], bridge + [Depot6BusStop.rect()])  # the bus stop (#1152) is not in `bridge`: that list also says what is steel
	_lap("ground areas and roads")
	yard_slabs = Depot6YardSlabs.build(zones["ground"], areas, bld["ITEMS"])  # old concrete slabs over the warehouse yard
	_lap("yard slabs")
	for f in areas["FENCES"]:
		if Depot6MeshFence.is_mesh(f):
			Depot6MeshFence.place(zones["fences"], f)
		else:
			Depot6Ground.fence(zones["fences"], f, cfg)
	_lap("fences")
	tree_info = Depot6Trees.build(zones["trees"], areas, trk, bld["ITEMS"], dry + bridge + [Depot6BusStop.rect()], GATE_SPAWN)  # groves of birches, locusts and shrubs (#490)
	_lap("trees")
	Depot6Poplars.colliders(zones["trees"])  # the planted poplars' trunks (#1098)
	_lap("poplar colliders")
	var tracks := Depot6Tracks.build(zones["tracks"], cells, rects_by_id, trk["TRACKS"], bld["ITEMS"], cfg)
	Depot6Tracks.furniture(zones["tracks"], trk, cfg)
	_lap("tracks and track furniture")
	var rolling := GameData.load_data("depot6/rolling")
	var zone_for := func(host: Variant) -> Depot6Zone:
		var cz: Variant = cells.zone_of(String(host)) if host is String else null
		return cz if cz != null else zones["rolling"]
	var wagons := Depot6Rolling.build(zone_for, trk["TRACKS"], rolling, cfg)
	_lap("wagons")
	vl10 = Depot6VL10.build(zone_for, trk["TRACKS"], cfg)  # the VL10 under repair in the loco hall (#494)
	_lap("VL10 loco")
	Depot6Old.station(zones["old"], bld["ITEMS"], cfg)
	_lap("old station")
	Depot6GraveyardGrowth.build(zones["old"], areas, depot2["GRAVEYARD"], cfg)  # tall grass and bushes in the wagon graveyard (#558); the wagons are an old model below
	_lap("graveyard growth")
	wild_plots = Depot6WildPlots.build(zones["old"])  # beds, palings, the leaning shed and the heap of sleepers south of it (#1147)
	pond.merge(Depot6Pond.dress(zones["old"]))  # boards, reeds, the angler's place (#1155)
	infra = Depot6Infra.build(zones["old"])  # dead poles, a heat channel, a pump: what once tied these places together (#1147)
	_lap("wild plots, pond dressing, infra")
	var platform := Depot6OldPlatform.build(zones["old"], cfg, GameData.load_data("depot6/lamps"))  # benches and lamp posts on the platform (#554)
	_lap("old platform")
	old_models = Depot6OldModels.build(self, bld["ITEMS"], cfg)  # old JS buildings as their own models, not grey boxes (#461)
	_lap("old JS building models")
	Depot6TailLamps.build(self, float(cfg["tracks"]["railTop"]), float((st["zoneRange"] as Dictionary).get("yard", st["range"])), float(st["margin"]))  # dead tail lanterns on three wrecks, rarely lit (#1135)
	_lap("tail lamps")
	bar = Depot6Bar.build(self, zones["bar"])  # «ПРОМИЛЬЧИК», the house of the accepted look samples (#1123)
	station_window = StationPhoto.window(old_models["dworzec"]["node"], old_models["dworzec"]["node"].get_node("Look"), GameData.load_data("depot6/lamps")["platform"]["window"])  # cold light from the station (#648)
	_lap("bar and station window")
	levels = _build_levels(lv, trk["TRACKS"], rects, zone_cache, bridge)
	_lap("levels, stairs, ladders")
	under = Depot6Under.build(self, zones["worksTunnel"], Depot6Levels._dug(lv).map(func(t: Dictionary) -> Rect2: return Depot6Levels.rect(t["rect"])), cfg)  # corridors to the warehouse and the office (#1164)
	_lap("corridors underground")
	var built_ladders: Array = (levels.get("ladders", []) as Array).map(func(l): return String(l["id"]))
	foundry_yard = Depot6YardProps.build(zones, items, rects, doors, lv, areas, bld, built_ladders, cfg)  # scrap yard, tank farm, pipe bridges (#506 B)
	if not (foundry_yard["dropped"] as Array).is_empty():
		push_warning("depot6 foundry yard: dropped %s" % str(foundry_yard["dropped"]))
	_lap("foundry yard props")
	halls = Depot6Halls.build(cells, trk["TRACKS"], lv, lh, doors, cfg)  # props of the wagon hall, loco hall and paint shop (#466)
	_lap("hall props")
	office = Depot6Office.build(func(n: String) -> Depot6Zone: return zone_cache[n])  # rooms of the office and gatehouses, barriers (#507)
	garages = Depot6Garages.build(func(id: String) -> Depot6Zone: return zone_cache[id])  # leaves and interiors of the garages (#507)
	_lap("office and garages")
	annex = Depot6Annex.build(self, cells.zone_of("przybudowka") as Depot6Zone, bld, cfg, {"roof": zone_cache["socjal"], "forge": cells.zone_of("kuznia")})  # guard's den, heating, water, gas, store (#945)
	strip = Depot6Strip.build(func(id: String) -> Depot6Zone: return zone_cache[id], doors, annex["partitions"] + [Depot6WaterStation.partition(cells.zone_of("suw") as Depot6Zone)])  # canteen + baths and material store interiors (#507)
	wstrip = Depot6WorkshopStrip.build(cells.zone_of("warsztaty") as Depot6Zone, bld, lv, cfg, doors)  # rooms on 3 floors along the north wall of the workshops (#606)
	booth = Depot6ForemanBooth.build(cells.zone_of("halaLok") as Depot6Zone)  # glass booth on the gallery (#608)
	_lap("annex, strips, booth")
	yard = Depot6Yard.build(zones["yard"], bld["ITEMS"], trk["TRACKS"], lv, lh, doors, cfg, old_models)  # hut, warehouse, ramp steps, weighbridge (#508)
	shed = Depot6Shed.build(zones["shed"], trk["TRACKS"], lv, lh, doors, cfg, old_models)  # loco shed interior and the sand tower (#508)
	_lap("warehouse yard and loco shed")

	Depot6Walks.build(zones["worksWalks"], func(id: String) -> Depot6Zone: return zone_cache[id])  # pipes, conveyor and channel lids of the works (#1165)
	works["yard"] = Depot6WorksYard.build(zones["worksYard"])  # lorries, the old boiler, the slab path (#1163)
	works["overgrown"] = Depot6OvergrownYard.build(zones["worksYard"], Depot6Works.data())  # how the boiler looks, and the grass round it (#1275)
	add_child(Depot6YardHide.new())  # the boiler and the tall grass hide you (#1275)
	_lap("works walks and yard")
	Depot6Catenary.build(zones, cfg)  # overhead traction wires and their masts, zone "catenary" (#767)
	_lap("catenary wires")
	Depot6GatehouseLight.props(zone_cache["portiernia"], GameData.load_data("depot6/lamps")["gatehouse"])  # window bars and the bulb (#693)
	var office_lamps: Dictionary = GameData.load_data("depot6/lamps")["office"]
	for p: Array in office_lamps["bulbs"]:  # the porter and the dispatcher are in
		Depot6GatehouseLight.bulb(zone_cache["biuro"], p, float(office_lamps["ceiling"]))
	Depot6GatehouseLight.glow(zone_cache["biuro"], office_lamps["windows"])

	# 5. floor and invisible walls round the map edge, so nobody falls off or walks into the fog
	var bd: Dictionary = cfg["bounds"]
	var bz: Depot6Zone = zones["bounds"]
	var x0 := float(map["minX"])
	var x1 := float(map["maxX"])
	var z0 := float(map["minZ"])
	var z1 := float(map["maxZ"])
	var t := float(bd["wallT"])
	var wh := float(bd["wallH"])
	bz.box_cut(x0 - t, x1 + t, -float(bd["groundDepth"]), 0.0, z0 - t, z1 + t, "", holes + Depot6Under.ground_holes())
	bz.collider(x0 - t, x1 + t, 0.0, wh, z0 - t, z0)
	bz.collider(x0 - t, x1 + t, 0.0, wh, z1, z1 + t)
	bz.collider(x0 - t, x0, 0.0, wh, z0, z1)
	bz.collider(x1, x1 + t, 0.0, wh, z0, z1)
	_lap("gatehouse and bounds walls")

	_loot_day = LootRoll.build_day(self)  # fixed here: midnight in the raid changes nothing on the floor or at the heat node
	var world_seed := int(get_node("/root/GameState").state["worldSeed"])
	var heat := Depot6HeatNode.build(zones["heatNode"], cells.zone_of("wezel") as Depot6Zone, cfg, world_seed, _loot_day)  # the rival scrap collector's old heat node (#1103)
	_lap("heat node")
	Depot6WaterStation.build(zones["water"], cells.zone_of("suw") as Depot6Zone)  # the old water works by the way to the car (#1125)
	Depot6BusStop.build(zones["busStop"])  # the concrete bus stop by the station road (#1152)
	_lap("water station and bus stop")
	Depot6CastSkin.build(zones.values() + cells.cells.map(func(c: Dictionary) -> Depot6Zone: return c["zone"]))  # photo concrete on whatever is still painted (#1020)
	_lap("cast concrete skin")

	# 6. nodes: meshes (switched by distance) and colliders
	var no_shadow: Array = st["noShadow"]
	for n in zones:
		var z: Depot6Zone = zones[n]
		var range_end := float((st["zoneRange"] as Dictionary).get(n, st["range"]))
		var zt := Time.get_ticks_usec()
		zone_nodes[n] = z.finish(self, range_end, float(st["margin"]), not no_shadow.has(n))
		if timing_on:
			timing_zones[n] = (Time.get_ticks_usec() - zt) / 1000.0
		Depot6WallDetails.attach_labels(z, zone_nodes[n], range_end + float(st["margin"]))
	_lap("mesh merging and colliders (all zones)")
	Depot6GatehouseLight.build(zone_nodes[zone_cache["portiernia"].zone_name], GameData.load_data("depot6/lamps")["gatehouse"])  # the weak warm light in its windows (#693)
	for p: Array in office_lamps["bulbs"]:
		Depot6GatehouseLight.build(zone_nodes[zone_cache["biuro"].zone_name], office_lamps, p, "office")
	cells.finish(self)
	_lap("hall interiors: meshes, warehouse walls, moon patches")
	Depot6HeatNode.dress(zone_nodes["heatNode"], heat["traces"])
	Depot6WaterStation.dress(zone_nodes["water"])
	for f: Dictionary in areas["FENCES"].filter(Depot6MeshFence.is_mesh):
		Depot6MeshFence.body(zone_nodes["fences"], f)
	for c in cells.cells:  # the loco's number plates go into its hall's interior node, so they show only when the hall does
		if c["zone"] == Depot6VL10.label_zone:
			Depot6VL10.attach_labels(c["interior"])
	_lap("fence bodies, dressing, labels")
	info = {"doors": doors, "rects": rects, "segs": segs.size(), "track_runs": tracks["runs"], "stops": tracks["stops"], "wagons": wagons, "bushes": bushes, "group_roofs": group_roofs, "roof_ladders": roof_ladders, "map": map, "cobra": cobra, "platform": platform, "vl10": vl10, "foundry_yard": foundry_yard}

# Stage 5 (#464): walkways, stairs, ladders, pits and the tunnel go into the zone of the building they stand in (a hall
# cell's interior when there is one), else into zone "levels".
func _build_levels(lv: Dictionary, tracks: Array, rects: Array, zone_cache: Dictionary, bridge: Array) -> Dictionary:
	var heights: Dictionary = cfg["height"]
	var blds := []
	for r in rects:
		var id := String(r["id"])
		var h := float(cfg["heightDefault"])
		for k in heights:
			if _is_member(String(k), id):
				h = float(heights[k])
		if Depot6Works.has(id):
			h = float(r["h"])
		blds.append({"rect": Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]), "h": h, "id": id})
	var zone_at := func(x: float, z: float) -> Depot6Zone:
		for b in blds:
			if (b["rect"] as Rect2).has_point(Vector2(x, z)):
				var cz: Variant = cells.zone_of(String(b["id"]))
				if cz != null:
					return cz
				if zone_cache.has(b["id"]):
					return zone_cache[b["id"]]
		for r: Rect2 in bridge:
			if r.has_point(Vector2(x, z)):
				return zones["footbridge"]
		return zones["levels"]
	var solids := func() -> Array:
		var out := []
		for z in zones.values() + cells.cells.map(func(c: Dictionary) -> Depot6Zone: return c["zone"]):
			out.append_array((z as Depot6Zone).boxes)
		return out
	return Depot6Levels.build(self, zone_at, lv, tracks, blds, cfg, solids)
