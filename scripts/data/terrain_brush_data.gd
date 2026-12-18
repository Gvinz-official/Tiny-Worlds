class_name TerrainBrushData
extends Resource
## A brush of the "Land" catalog tab: paints one terrain type in a square.
## One .tres per brush in res://data/terrain/.

@export var id: StringName
@export var name_key: StringName
@export var icon: Texture2D
## TerrainLayer.Type painted (NONE = eraser).
@export_enum("Eraser:0", "Water:1", "Dirt path:2", "Stone path:3", "Planks:4", "Sand:5") var terrain_type := 1
## Side of the square in tiles (1 = free painting, 2-3 = pond stamps).
@export_range(1, 5) var size := 1
## Price in leaves per painted tile (milestone 6).
@export var cost := 0
## Island level that opens this brush.
@export_range(1, 10) var unlock_level := 1


## Cells covered when the brush is centred on [param cell].
func cells_at(cell: Vector2i) -> Array[Vector2i]:
	var start := cell - Vector2i(floori((size - 1) / 2.0), floori((size - 1) / 2.0))
	var result: Array[Vector2i] = []
	for y in size:
		for x in size:
			result.append(start + Vector2i(x, y))
	return result


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if icon == null:
		problems.append("missing icon")
	if terrain_type < 0 or terrain_type >= TerrainLayer.TYPE_COUNT:
		problems.append("bad terrain type")
	return problems
