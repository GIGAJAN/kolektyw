# Screenshots of the cable-stripping bench (#684; needs a real window, NOT --headless):
#   godot --path godot -s res://tools/strip_shot.gd -- <folder> [item] [phase]
# Plays the cut by itself and saves start, good, shallow, deep, clean, stuck, ruined (.png); prints the draw calls of the picture.
extends SceneTree

const Minigame := preload("res://scripts/strip_minigame.gd")
# name -> [zone while cutting, how far along the cable, zones of the part already done]
const SHOTS := {
	"start": ["", 0.0], "good": ["good", 0.55], "shallow": ["shallow", 0.55], "deep": ["deep", 0.55], "mixed": ["good", 0.8],
	"clean": ["good", 1.0], "stuck": ["shallow", 1.0], "ruined": ["deep", 1.0],
}
var _dir := ""
var _item := "power_cable_copper"
var _phase := 1.0
var _only: Array = []

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	if a.size() > 1:
		_item = a[1]
	if a.size() > 2:
		_phase = float(a[2])
	_only = Array(a.slice(3))
	root.get_node("Places").autostart = false
	_run()

func _depth(g: Node, zone: String, t: float) -> float:
	var half := float(g.cfg["sweetWidth"]) * 0.5
	return clampf(g.centre(t) + {"good": 0.0, "shallow": -half - 0.12, "deep": half + 0.14, "": -0.02}[zone], 0.0, 1.0)

func _run() -> void:
	await process_frame
	root.get_node("Menu").set("visible", false)  # the title screen would cover it
	var gs := root.get_node("GameState")
	for n: String in SHOTS:
		if not _only.is_empty() and not _only.has(n):
			continue
		var g: Node = Minigame.new()
		root.add_child(g)
		g.setup(gs, _item, _phase)
		g.open(false)
		g.set_process_input(false)
		g.set_process(false)
		var zone: String = SHOTS[n][0]
		var stop: float = SHOTS[n][1]
		g.held = zone != ""
		var ms: Array[int] = []
		for i in 2000:
			var t: float = (g.knife_x - g.X0) / (g.X1 - g.X0)
			var z := zone
			if n == "mixed":
				z = "good" if t < 0.2 or t > 0.62 else ("shallow" if t < 0.4 else "deep")
			g.set_pointer(g.X0 + (g.X1 - g.X0) * stop, g.Y_MIN + _depth(g, z, t) * (g.Y_MAX - g.Y_MIN))
			if not g.ended:
				g.step(0.05)
			var t0 := Time.get_ticks_usec()
			g._view.sync(0.05)
			ms.append(Time.get_ticks_usec() - t0)
			if (t >= stop - 0.001 and i > 30) and (stop < 1.0 or g._view._away >= 1.0):
				break
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
		var rid: RID = g._view.vp.get_viewport_rid()
		var line := ""
		for k: Array in [["picture", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
			line += " %s %d calls %d triangles;" % [k[0], RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(rid, k[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
		ms.sort()
		print("STRIP SHOT %s:%s rebuild %.1f ms (median), %.1f ms (worst); drawn %s; outcome '%s'" % [n, line, ms[ms.size() / 2] / 1000.0, ms[-1] / 1000.0, g._view.cable.drawn, g._view.outcome])
		g.queue_free()
		paused = false
		await process_frame
	quit()
