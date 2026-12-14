# Bakes the hall props atlas (#499). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_obj_sheets.gd
# Writes materials/obj/hall_props.png, then docs/img/obj_sheets_atlas.png (x2, labelled; needs python3 + Pillow).
# Afterwards run `godot --headless --path godot --import` (the .import keeps the nearest filter, no mipmaps).
extends SceneTree

func _initialize() -> void:
	var cfg := ObjSheets.config()
	var atlas := ObjSheets.paint(cfg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://materials/obj"))
	atlas.save_png(ProjectSettings.globalize_path(ObjSheets.PNG_PATH))
	for name in cfg["regions"]:
		var img := ObjSheets.paint_region(cfg, name)
		print("%-16s %s  luminance std %.3f" % [name, str(ObjSheets.rect_of(cfg["regions"][name])), ObjSheets.luminance_std(img)])
	var py := ProjectSettings.globalize_path("res://tools/obj_sheets_catalog.py")
	var code := OS.execute("python3", [py])
	print("catalog exit %d" % code)
	print("BAKE_OBJ_SHEETS OK")
	quit()
