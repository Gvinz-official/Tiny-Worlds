## Records the trailer scenes (garden, night, rain and rainbow, fishing) as
## 640×360 frames at 15 fps. Needs a display (a real one or Xvfb):
##   TRAILER_FRAMES=/tmp/frames godot --path . --resolution 1920x1080 --fixed-fps 30 -s tools/marketing/record_trailer.gd
##   python3 tools/marketing/make_gifs.py /tmp/frames marketing/gifs
## With TRAILER_STILLS=<folder> it also saves one full-size (1920x1080)
## screenshot per scene, plus the build mode and the album, for store pages.
## Either variable can be set alone.
extends SceneTree

const OUT := "/tmp/x_"
var w

func _initialize() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await frames(3)
	OS.execute("import", ["-display", ":92", "-window", "root", OUT + name + ".png"])
	print("shot ", name)

func screen_of(p: Vector2) -> Vector2:
	return root.get_final_transform() * (root.get_canvas_transform() * p)

func mouse_to(p: Vector2) -> void:
	root.warp_mouse(root.get_canvas_transform() * p)
	var ev := InputEventMouseMotion.new()
	ev.position = screen_of(p)
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	await frames(2)

func click_at(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await mouse_to(p)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = screen_of(p)
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		await frames(2)

func click_control(c: Control) -> void:
	var p := root.get_final_transform() * c.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		Input.parse_input_event(ev)
		await frames(2)

func key(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await frames(2)
var fx
var db

func clear_around(c: Vector2i, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var uid: int = w.objects.uid_at(c + Vector2i(x, y))
			if uid != 0:
				w.objects.remove(uid)

func put(id: StringName, cell: Vector2i, variant := 0) -> void:
	var uid: int = w.objects.uid_at(cell)
	if uid != 0:
		w.objects.remove(uid)
	w.objects.add(PlacedObject.create(w.objects.next_uid(), id, cell, 0, variant))
	var px := Vector2(cell) * 16.0 + Vector2(8, 8)
	fx.burst(px, 0, 10)

func px(cell: Vector2i) -> Vector2:
	return Vector2(cell) * 16.0 + Vector2(8, 8)

## Saves every other frame of [param seconds] (the engine runs at a fixed 30 fps).
## [param still_at] is the frame kept as the scene's full-size screenshot
## (-1: three quarters of the way in).
func record(name: String, seconds: float, during: Callable = Callable(), still_at := -1) -> void:
	var frames_root := OS.get_environment("TRAILER_FRAMES")
	var dir := frames_root.path_join(name)
	if not frames_root.is_empty():
		DirAccess.make_dir_recursive_absolute(dir)
	var total := int(seconds * 30.0)
	if still_at < 0:
		still_at = total * 3 / 4
	for i in total:
		if during.is_valid():
			during.call(i)
		await process_frame
		if i == still_at:
			still(name)
		if i % 2 == 0 and not frames_root.is_empty():
			var img := root.get_texture().get_image()
			img.resize(640, 360, Image.INTERPOLATE_NEAREST)
			img.save_png("%s/%04d.png" % [dir, i / 2])

## Saves the screen at full size into TRAILER_STILLS, if set.
func still(name: String) -> void:
	var dir := OS.get_environment("TRAILER_STILLS")
	if dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join("shot_%s.png" % name))
	print("still ", name)

func spawn(id: StringName, at: Vector2) -> void:
	var s = db.creature(id)
	if s:
		w._director.spawn(s, at, true)

func hide_ui() -> void:
	if w._tutorial and w._tutorial.bubble:
		w._tutorial.bubble.visible = false
	for n in w.find_children("*", "", true, false):
		if n.is_in_group(&"ui_window") and n.get(&"visible"):
			n.visible = false
	w.get_tree().paused = false

func _go() -> void:
	load("res://scripts/world/season.gd").forced = 1      # summer: green for the trailer
	root.get_node("Settings").set_value(&"locale", "en")
	await frames(10)
	change_scene_to_file("res://scenes/world/island_world.tscn")
	await frames(40)
	w = current_scene
	fx = load("res://scripts/fx/world_fx.gd")
	db = root.get_node("Database")
	var gs: Node = root.get_node("GameSession")
	gs.island_level = 8
	w._tutorial.skip()
	load("res://scripts/world/season_tint.gd").refresh()
	await frames(20)
	hide_ui()
	w.weather.set_kind(0, 9999.0)
	w._day_night.set_time(1, 300.0)
	var c := Vector2i(w._player.position / 16.0)
	clear_around(c, 8)
	w._toast.visible = false
	# pond up-right, woods around it
	for y in range(-3, 0):
		for x in range(3, 6):
			w.terrain.paint(c + Vector2i(x, y), TerrainLayer.Type.WATER)
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"lily", c + Vector2i(4, -2), 0, 0))
	for cell in [Vector2i(7, -2), Vector2i(7, 1), Vector2i(2, -4), Vector2i(5, -5)]:
		w.objects.add(PlacedObject.create(w.objects.next_uid(), &"oak", c + cell, 0, 0))
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"pine", c + Vector2i(-5, -3), 0, 0))
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"bush", c + Vector2i(2, 1), 0, 0))
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"reeds", c + Vector2i(6, -1), 0, 0))
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"mushrooms", c + Vector2i(6, 0), 0, 0))
	w.objects.add(PlacedObject.create(w.objects.next_uid(), &"glow_mushrooms", c + Vector2i(3, 0), 0, 0))
	w._camera.set_zoom_level(2.0)
	await frames(30)
	hide_ui()
	w._toast.visible = false
	# 1. plant a garden, guests arrive
	var beds := [Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2), Vector2i(1, 1)]
	await record("bloom", 7.0, func(i: int) -> void:
		if i % 8 == 0 and i / 8 < beds.size():
			put(&"flowers", c + beds[i / 8], (i / 8) % 3)
		if i == 70:
			put(&"garden_bed", c + Vector2i(-4, 1))
		if i == 80:
			put(&"tulips", c + Vector2i(-3, 2))
		if i == 100:
			spawn(&"butterfly", px(c + Vector2i(-1, 1)))
		if i == 115:
			spawn(&"butterfly", px(c + Vector2i(1, 3)))
		if i == 130:
			spawn(&"bee", px(c + Vector2i(0, 2)))
		if i == 145:
			spawn(&"ladybug", px(c + Vector2i(-3, 2)))
		if i == 160:
			spawn(&"butterfly", px(c + Vector2i(-2, 3))))
	if not OS.get_environment("TRAILER_STILLS").is_empty():
		await key(KEY_B)
		await frames(20)
		w._toast.visible = false
		still("build")
		await key(KEY_B)
		await frames(10)
		await key(KEY_C)
		await frames(25)
		still("album")
		await key(KEY_ESCAPE)
		await frames(10)
		hide_ui()
	# 2. evening into night with lanterns and fireflies
	for cell in [Vector2i(-3, -1), Vector2i(2, 3)]:
		put(&"lantern", c + cell)
	for k in 4:
		spawn(&"firefly", px(c + Vector2i(3 + k % 2 * 3, -4 + k)))
	w._day_night.set_time(1, 560.0)
	w._day_night.time_scale = 40.0
	await frames(5)
	await record("night", 7.0, Callable(), 190)
	w._day_night.time_scale = 1.0
	# 3. rain, then a rainbow
	w._day_night.set_time(1, 300.0)
	w.weather.set_kind(1, 9999.0)
	spawn(&"frog", px(c + Vector2i(2, 0)))
	spawn(&"snail", px(c + Vector2i(5, 0)))
	await frames(30)
	await record("rain", 7.0, func(i: int) -> void:
		if i == 110:
			w.weather.set_kind(0, 9999.0)
			w.weather.rainbow_left = 75.0
			w.weather.rainbow_started.emit())
	# 4. fishing
	w.weather.set_kind(0, 9999.0)
	w._player.place_at(Vector2(c + Vector2i(4, 0)) * 16.0 + Vector2(8, 10))
	w._player.facing = CharacterVisual.Facing.UP
	await frames(20)
	var f: Node = w._fishing
	f.weather = null
	print("water ahead: ", f.water_ahead())
	await key(KEY_E)
	print("fish state: ", f.state)
	var hit := {"t": -1, "reel": -1}
	await record("fishing", 9.0, func(i: int) -> void:
		if i >= 30 and f.state == 2 and f._timer > 0.5:
			f._timer = 0.05
		if f.state == 3 and hit.t < 0:
			hit.t = i + 8          # react like a person, a moment later
		if i == hit.t:
			var ev := InputEventAction.new()
			ev.action = &"interact"
			ev.pressed = true
			Input.parse_input_event(ev)
		if i == hit.t + 2:
			var up := InputEventAction.new()
			up.action = &"interact"
			up.pressed = false
			Input.parse_input_event(up)
		if f.state == 4 and hit.reel < 0:
			hit.reel = i
		if i == hit.reel + 50:
			still("fishing")
		if f.state == 4 and f.reel:
			var g = f.reel
			if g.zone + g.zone_vel * 0.18 < g.fish:
				Input.action_press(&"interact")
			else:
				Input.action_release(&"interact"), 99999)
	Input.action_release(&"interact")
	quit()
