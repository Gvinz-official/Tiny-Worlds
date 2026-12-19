class_name WorldLighting
extends Node2D
## Sunlight for the island, driven by the DayNightCycle:
## - a DirectionalLight2D sun that rises on the left, stands high at noon
##   and sets on the right; warm and low at dawn/dusk, a faint blue moon at
##   night. With the sprites' normal maps it shades every volume;
## - ground shadows ([SunShadow]) that turn and stretch with the sun;
## - soft sunbeams over the screen at dawn and dusk;
## - a little less ambient light by day, so the sun has room to shine.
##
## Night lights (lanterns, fireflies, windows) are PointLight2D nodes that
## other systems own; this node only dims the sky.

const RAYS_SHADER := preload("res://assets/shaders/light_rays.gdshader")
## Seconds between shadow updates (the sun moves slowly).
const SHADOW_REFRESH := 0.5
## Ground sprites draw under shadows and everything else.
const GROUND_Z := -20

const COLOR_LOW := Color(1.0, 0.74, 0.5)
const COLOR_HIGH := Color(1.0, 0.97, 0.9)
const COLOR_MOON := Color(0.55, 0.66, 1.0)

var cycle: DayNightCycle

var _sun := DirectionalLight2D.new()
var _rays_layer := CanvasLayer.new()
var _rays := ColorRect.new()
var _rays_material := ShaderMaterial.new()
var _refresh_left := 0.0


func _ready() -> void:
	if cycle == null:
		cycle = get_node_or_null(^"%DayNightCycle") as DayNightCycle
	_sun.blend_mode = Light2D.BLEND_MODE_ADD
	_sun.shadow_enabled = false
	add_child(_sun)
	_rays_material.shader = RAYS_SHADER
	_rays.material = _rays_material
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays_layer.layer = 5
	_rays_layer.add_child(_rays)
	add_child(_rays_layer)
	for path in [^"../IslandSprite", ^"../Terrain", ^"../FloatRocks"]:
		var ground := get_node_or_null(path) as CanvasItem
		if ground:
			ground.z_index = GROUND_Z
	update_now()


func _process(delta: float) -> void:
	if cycle == null:
		return
	_apply_sun(cycle.time_seconds)
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = SHADOW_REFRESH
		_refresh_shadows()


## Applies the current time at once (after loading or skipping time).
func update_now() -> void:
	if cycle:
		_apply_sun(cycle.time_seconds)
	_refresh_shadows()


## Sun state for cycle time [param t]: {lean, length, strength, color,
## energy, height, rays, ambient}. Pure, so it can be tested.
static func sun_at(t: float) -> Dictionary:
	t = fposmod(t, DayNightCycle.CYCLE_SECONDS)
	var night_start: float = DayNightCycle.PHASE_STARTS[DayNightCycle.Phase.NIGHT]
	var s := {}
	if t < night_start:
		var p := t / night_start                  # 0 sunrise .. 1 sunset
		var lowness := pow(absf(p * 2.0 - 1.0), 1.5)  # 1 at horizon, 0 at noon
		# Fade the sun in after sunrise and out before nightfall.
		var up := clampf(t / 45.0, 0.0, 1.0) * clampf((night_start - t) / 45.0, 0.0, 1.0)
		s.lean = lerpf(0.85, -0.85, p)
		s.length = lerpf(0.35, 0.8, lowness)
		s.strength = 0.3 * up
		s.color = COLOR_HIGH.lerp(COLOR_LOW, lowness)
		s.energy = 0.26 * up
		s.height = lerpf(0.8, 0.35, lowness)
		s.rays = up * smoothstep(0.35, 0.9, lowness)
		s.ambient = lerpf(1.0, 0.8, up)
	else:
		var n := (t - night_start) / (DayNightCycle.CYCLE_SECONDS - night_start)
		var up := clampf((t - night_start) / 60.0, 0.0, 1.0) * clampf((DayNightCycle.CYCLE_SECONDS - t) / 40.0, 0.0, 1.0)
		s.lean = lerpf(0.5, -0.5, n)
		s.length = 0.5
		s.strength = 0.1 * up
		s.color = COLOR_MOON
		s.energy = 0.08 * up
		s.height = 0.6
		s.rays = 0.0
		s.ambient = lerpf(1.0, 0.82, up)
	return s


func _apply_sun(t: float) -> void:
	var s := WorldLighting.sun_at(t)
	_sun.color = s.color
	_sun.energy = s.energy
	_sun.height = s.height
	# DirectionalLight2D shines along +Y at rotation 0; lean it with the shadows.
	_sun.rotation = -atan(float(s.lean))
	_sun.enabled = float(s.energy) > 0.001
	SunShadow.lean = s.lean
	SunShadow.length = s.length
	SunShadow.set_strength(s.strength)
	_rays_material.set_shader_parameter(&"intensity", s.rays)
	_rays_material.set_shader_parameter(&"ray_color", Color(s.color))
	_rays.visible = float(s.rays) > 0.01
	if cycle:
		cycle.ambient_scale = s.ambient


func _refresh_shadows() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(SunShadow.GROUP):
		(node as SunShadow).refresh()
