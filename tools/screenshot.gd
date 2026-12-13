extends SceneTree
## Dev helper: render a scene and save a screenshot.
##   xvfb-run -a godot --path . -s res://tools/screenshot.gd -- <scene> <out.png> [frames] [locale]
## Used for visual checks in CI-like environments without a monitor.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <scene_path> <output_png> [frames=30] [locale]")
		quit(2)
		return
	var scene := load(args[0]) as PackedScene
	if scene == null:
		printerr("cannot load scene %s" % args[0])
		quit(1)
		return
	root.add_child(scene.instantiate())
	if args.size() > 3:
		# After autoloads ran, go through Settings like the game does (not saved).
		await process_frame
		var settings := root.get_node(^"Settings")
		settings.call(&"set_value", &"locale", args[3])
	var frames := int(args[2]) if args.size() > 2 else 30
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(args[1])
	print("screenshot %s -> %s (%dx%d)" % [args[0], args[1], img.get_width(), img.get_height()])
	quit(0 if err == OK else 1)
