class_name SeasonTint
extends RefCounted
## One shared material that recolours grass and foliage for the season.

const SHADER := preload("res://assets/shaders/season.gdshader")

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"density", float(ArtScale.DENSITY))
	refresh()
	return _material


static func refresh() -> void:
	if _material:
		_material.set_shader_parameter(&"season", int(Season.current()))
