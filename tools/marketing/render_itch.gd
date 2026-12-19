## Renders the raw pieces of the itch.io page art at 1x (game pixels):
## the title logo (transparent, one per language), the cover composition,
## the menu backdrop and a menu screenshot. make_itch.py then scales them up
## with nearest-neighbour and lays out the banner. Needs a display (or Xvfb):
##   ITCH_RAW=/tmp/itch_raw godot --path . --resolution 1920x1080 -s tools/marketing/render_itch.gd
##   python3 tools/marketing/make_itch.py /tmp/itch_raw marketing/itch
extends SceneTree

var out := ""


func _initialize() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func frames(n: int) -> void:
	for i in n:
		await process_frame


## A SubViewport with [param content] inside, rendered once and saved.
func capture(content: Control, size: Vector2i, file: String, transparent: bool, settle := 6) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = transparent
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	vp.add_child(content)
	await frames(settle)
	vp.get_texture().get_image().save_png(out.path_join(file))
	print("saved ", file)
	vp.queue_free()
	await frames(2)


func make_logo() -> Control:
	var logo := MenuLogo.new()
	logo.size = Vector2(320, 80)
	logo.set_process(false)          # frozen at t = 0: a gentle wave, no glint
	return logo


func make_backdrop() -> Control:
	var b := MenuBackdrop.new()
	return b


func _go() -> void:
	out = OS.get_environment("ITCH_RAW")
	if out.is_empty():
		push_error("set ITCH_RAW to an output folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/world/season.gd").forced = 1
	var settings: Node = root.get_node("Settings")
	for loc in ["en", "ru"]:
		settings.set_value(&"locale", loc)
		await frames(2)
		await capture(make_logo(), Vector2i(320, 84), "logo_%s.png" % loc, true)
	settings.set_value(&"locale", "en")
	await frames(2)
	# Backdrop alone (page background, banner source): let petals and clouds
	# drift into place for a moment, then freeze.
	var b := make_backdrop()
	await capture(b, Vector2i(640, 360), "backdrop.png", false, 90)
	# Cover: the island centred under the logo, 315x250 (x2 = 630x500).
	var cover := Control.new()
	cover.size = Vector2(315, 250)
	var cb := make_backdrop()
	cover.add_child(cb)
	var cl := make_logo()
	cl.size = Vector2(315, 80)
	cl.position = Vector2(0, 4)
	cover.add_child(cl)
	await capture(cover, Vector2i(315, 250), "cover.png", false, 90)
	# The main menu as players see it.
	change_scene_to_file("res://scenes/main/boot.tscn")
	await frames(30)
	# Skip the splash, then let the panel slide in.
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(150)
	# The newest save here is a test island: show a sample name instead.
	var info = current_scene.get(&"_continue_info")
	if info is Label:
		(info as Label).text = tr(&"MENU_CONTINUE_INFO") % ["Sunny Isle", 12]
	await frames(4)
	root.get_texture().get_image().save_png(out.path_join("shot_menu.png"))
	print("saved shot_menu.png")
	quit()
