extends Node
## Small interface motion, applied to every window and button in the game:
## windows pop in (a quick scale-up and fade), buttons squash a little when
## pressed. Purely visual; tweens keep running while the tree is paused.

const POP_FROM := 0.94
const POP_SECONDS := 0.14
const PRESS_SCALE := 0.94
const PRESS_SECONDS := 0.06


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Button and not (node is CatalogCard):
		var b := node as Button
		var down := _squash.bind(b, true)
		if not b.button_down.is_connected(down):
			b.button_down.connect(down)
			b.button_up.connect(_squash.bind(b, false))
	if node is Control or node is CanvasLayer:
		if node.is_node_ready():
			_watch_window(node)
		else:
			# Group membership is set in the window's own _ready, so look then.
			node.ready.connect(_watch_window.bind(node), CONNECT_ONE_SHOT)


## Windows are CanvasLayers (most) or Controls; both say when they show.
static func is_open(w: Node) -> bool:
	if w is CanvasLayer:
		return (w as CanvasLayer).visible
	if w is CanvasItem:
		return (w as CanvasItem).is_visible_in_tree()
	return false


func _watch_window(w: Node) -> void:
	if not w.is_in_group(&"ui_window") or not w.has_signal(&"visibility_changed"):
		return
	var cb := _on_window_visibility.bind(w)
	if not w.is_connected(&"visibility_changed", cb):
		w.connect(&"visibility_changed", cb)


func _on_window_visibility(w: Node) -> void:
	if not is_open(w):
		return
	# A CanvasLayer can't scale: pop its first Control (the centring box).
	var c: Control = w as Control
	if w is CanvasLayer:
		for child in w.get_children():
			if child is Control:
				c = child as Control
				break
	if c:
		pop(c)


## Plays the pop-in on [param c] (safe to call again mid-animation).
func pop(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * POP_FROM
	c.modulate.a = 0.0
	var tw := _tween()
	tw.set_parallel()
	tw.tween_property(c, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, POP_SECONDS * 0.8)


func _squash(b: Button, down: bool) -> void:
	if not is_instance_valid(b) or b.disabled:
		return
	b.pivot_offset = b.size * 0.5
	var tw := _tween()
	if down:
		tw.tween_property(b, "scale", Vector2.ONE * PRESS_SCALE, PRESS_SECONDS)
	else:
		tw.tween_property(b, "scale", Vector2.ONE, PRESS_SECONDS * 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tween() -> Tween:
	return get_tree().create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
