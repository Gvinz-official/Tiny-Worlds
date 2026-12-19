extends TestCase

const C := Vector2i(28, 28)

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var holder: Node2D
var director: CreatureDirector


func before_each() -> void:
	island = IslandState.create_new(11)
	objects = ObjectLayer.new(island, Database.placeable)
	terrain = TerrainLayer.new(island)
	terrain.objects = objects
	objects.terrain = terrain
	eco = EcologyMap.new(Database.placeable)
	eco.attach(objects, terrain)
	GameSession.new_game()


func after_each() -> void:
	if holder:
		holder.free()
		holder = null
	if director:
		director.free()
		director = null


func _add(id: StringName, cell: Vector2i) -> int:
	var o := PlacedObject.create(objects.next_uid(), id, cell, 0, 0)
	objects.add(o)
	return o.uid


func _director() -> void:
	holder = Node2D.new()
	Engine.get_main_loop().root.add_child(holder)
	director = CreatureDirector.new()
	director.setup(eco, island, Database.all_creatures(), holder)


## Runs a few rounds with the random waits skipped (one arrival per species
## per round, like in the game).
func _force_spawns(rounds: int = 3) -> void:
	for i in rounds:
		director.step()           # plans spawns
		for id: StringName in director._spawn_at:
			if float(director._spawn_at[id]) > 0.0:
				director._spawn_at[id] = 0.0
		director.step()           # spawns


func test_influence_adds_and_removes() -> void:
	var uid := _add(&"flowers", C)
	assert_eq(eco.value(&"flowers", C), 1.0)
	assert_eq(eco.value(&"flowers", C + Vector2i(2, 0)), 1.0, "radius 2")
	assert_eq(eco.value(&"flowers", C + Vector2i(3, 0)), 0.0)
	assert_eq(eco.value(&"meadow", C), 0.5)
	_add(&"flowers", C + Vector2i(1, 0))
	assert_eq(eco.value(&"flowers", C), 2.0, "strengths add up")
	objects.remove(uid)
	assert_eq(eco.value(&"flowers", C), 1.0)
	objects.update(objects.uid_at(C + Vector2i(1, 0)), C + Vector2i(10, 0), 0, 0)
	assert_eq(eco.value(&"flowers", C), 0.0, "moved away")
	assert_eq(eco.value(&"flowers", C + Vector2i(10, 0)), 1.0)


func test_water_gives_moisture() -> void:
	terrain.paint(C, TerrainLayer.Type.WATER)
	terrain.paint(C + Vector2i.RIGHT, TerrainLayer.Type.WATER)
	assert_eq(eco.value(&"water", C), 1.0)
	assert_eq(eco.value(&"moisture", C + Vector2i(0, 2)), 2.0)
	terrain.paint(C, TerrainLayer.Type.NONE)
	assert_eq(eco.value(&"water", C), 0.0)
	assert_eq(eco.value(&"moisture", C + Vector2i(0, 2)), 1.0)


func test_habitat_zones() -> void:
	var butterfly := Database.creature(&"butterfly")
	var land: Array[Vector2i] = []
	for y in 64:
		for x in 64:
			if island.is_land(Vector2i(x, y)):
				land.append(Vector2i(x, y))
	assert_true(Habitat.find(butterfly, eco, land, Callable()).is_empty())
	_add(&"flowers", C)
	assert_true(Habitat.find(butterfly, eco, land, Callable()).is_empty(), "one bed is not enough")
	_add(&"flowers", C + Vector2i(1, 0))
	var h := Habitat.find(butterfly, eco, land, Callable())
	assert_eq(h.zones.size(), 1)
	assert_true(h.zone_at(C) == 0)
	assert_true((h.zones[0] as Array).size() >= 10)
	_add(&"flowers", C + Vector2i(-8, 0))
	_add(&"flowers", C + Vector2i(-7, 0))
	assert_eq(Habitat.find(butterfly, eco, land, Callable()).zones.size(), 2, "separate gardens")


func test_spawn_discovery_and_leaving() -> void:
	_director()
	GameSession.achievements.check(func(_k: StringName) -> int: return 1000000)  # keep achievement rewards out
	GameSession.rare_found[&"butterfly"] = true   # a rare roll (3%) would pay its own reward
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	director.step()
	assert_eq(director.count_of(&"butterfly"), 0, "arrives after a short wait")
	_force_spawns()
	assert_eq(director.count_of(&"butterfly"), 2, "two butterflies come on their own")
	assert_true(GameSession.is_discovered(&"butterfly"))
	assert_eq(GameSession.wallet.amount(&"stardust"), Database.creature(&"butterfly").discover_reward,
		"discovery paid once")
	objects.remove(objects.uid_at(C))
	director.step()
	assert_eq(director.count_of(&"butterfly"), 0, "they leave when the flowers are gone")


func test_spawn_wait_counts_down_in_real_time() -> void:
	_director()
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	# Simulate 20 seconds of frames of uneven length.
	var t := 0.0
	while t < 20.0:
		director._process(0.37)
		t += 0.37
	assert_true(director.count_of(&"butterfly") >= 1, "arrives within the wait window")


func test_full_island_still_lets_new_species_in() -> void:
	_director()
	var butterfly := Database.creature(&"butterfly")
	for i in CreatureDirector.MAX_CREATURES:
		director.spawn(butterfly, Vector2(C * IslandRenderer.TILE), true)
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	_add(&"flowers", C + Vector2i(0, 1))
	_add(&"flowers", C + Vector2i(1, 1))
	_force_spawns()
	assert_eq(director.count_of(&"bee"), 1, "a new species comes even when the island is full")
	assert_eq(director.count_of(&"butterfly"), CreatureDirector.MAX_CREATURES, "but no more of one it has")


func test_frog_needs_water_and_cover() -> void:
	_director()
	for x in 3:
		terrain.paint(C + Vector2i(x, 0), TerrainLayer.Type.WATER)
	_force_spawns()
	assert_eq(director.count_of(&"frog"), 0, "water alone is not enough")
	_add(&"bush", C + Vector2i(1, 2))
	_force_spawns()
	assert_eq(director.count_of(&"frog"), 1)


func test_night_animals() -> void:
	_director()
	for x in 2:
		_add(&"oak", C + Vector2i(x * 2, 0))
	terrain.paint(C + Vector2i(1, 2), TerrainLayer.Type.WATER)
	_force_spawns()
	assert_eq(director.count_of(&"firefly"), 0, "fireflies don't come by day")
	director.night = true
	_force_spawns()
	assert_true(director.count_of(&"firefly") >= 1)
	_add(&"flowers", C + Vector2i(-6, 6))
	_add(&"flowers", C + Vector2i(-5, 6))
	director.night = false
	_force_spawns()
	director.night = true
	var bf: Array = director.creatures().filter(func(c: Creature) -> bool: return c.data.id == &"butterfly")
	assert_false(bf.is_empty())
	assert_true((bf[0] as Creature).resting, "day animals sleep at night")
	var ff: Array = director.creatures().filter(func(c: Creature) -> bool: return c.data.id == &"firefly")
	director.night = false
	assert_true((ff[0] as Creature).is_hidden(), "night animals hide by day")


func test_save_roundtrip() -> void:
	_director()
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	_force_spawns()
	var data: Array = JSON.parse_string(JSON.stringify(director.to_array()))
	data.append({"id": "dragon", "x": 1, "y": 2})
	data.append("junk")
	var before := GameSession.wallet.amount(&"stardust")
	for c in director.creatures():
		c.free()
	director.load_array(data)
	assert_eq(director.count_of(&"butterfly"), 2)
	assert_eq(GameSession.wallet.amount(&"stardust"), before, "loading is not a discovery")


func test_species_data() -> void:
	var all := Database.all_creatures()
	assert_eq(all.size(), 31)
	var home: Array = all.filter(func(c: CreatureData) -> bool: return c.region == &"")
	assert_eq(home.size(), 23, "23 species of the home sky")
	var legends := 0
	for s in all:
		assert_eq(s.validate(), PackedStringArray(), String(s.id))
		assert_true(Database.item(s.favorite_food) != null, "%s food" % s.id)
		assert_true(s.product == &"" or Database.item(s.product) != null, "%s product" % s.id)
		assert_true(s.rare_texture != null, "%s has a rare colouring" % s.id)
		if s.legendary:
			legends += 1
	assert_eq(legends, 3)
	assert_eq(all[0].id, &"butterfly", "album starts with the butterfly")
	assert_true(home.back().legendary, "legends close the home album")
	assert_true(all.back().region != &"", "far-sky species come after the home sky")


## Advances a creature's own clock (it is not in a running scene tree loop).
func _run(c: Creature, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		c._process(0.05)
		t += 0.05


func test_day_fliers_sleep_on_flowers_not_in_the_air() -> void:
	_director()
	director.objects = objects
	director.def_lookup = Database.placeable
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	_add(&"flowers", C + Vector2i(0, 1))    # spare, so the meadow stays a home
	var butterfly := Database.creature(&"butterfly")
	var a := director.spawn(butterfly, Vector2(C * 16) + Vector2(30, 40), true)
	var b := director.spawn(butterfly, Vector2(C * 16) + Vector2(-20, 30), true)
	_run(a, 1.0)
	_run(b, 1.0)
	assert_eq(a.height(), Creature.FLIGHT_HEIGHT, "flies by day")
	director.night = true
	for i in 40:
		_run(a, 0.5)
		_run(b, 0.5)
	assert_eq(a.state, Creature.State.SLEEP)
	assert_true(a.is_perched() and b.is_perched())
	assert_true(a.roost_uid != 0 and b.roost_uid != 0)
	assert_true(a.roost_uid != b.roost_uid, "one sleeper per flower")
	var flower_def := Database.placeable(&"flowers")
	assert_eq(a.height(), maxf(2.0, flower_def.visible_height() - 5.0), "sits on the flower")
	var anchor := ObjectsView.anchor_of(flower_def, objects.get_object(a.roost_uid).cell, 0)
	assert_true(a.position.distance_to(anchor) <= 4.5, "in front of its flower: %s vs %s" % [a.position, anchor])
	assert_true(a.position.y > anchor.y, "drawn over the flower")
	# Its flower is removed: it settles on the ground.
	objects.remove(a.roost_uid)
	director.step()
	assert_false(a.is_leaving(), "still has a home")
	_run(a, 3.0)
	assert_eq(a.roost_uid, 0)
	assert_eq(a.height(), 0.0)
	# Morning: up again.
	director.night = false
	_run(a, 2.0)
	assert_eq(a.height(), Creature.FLIGHT_HEIGHT)
	assert_false(a.is_perched())


func test_flier_without_perch_lands_on_the_ground() -> void:
	_director()
	director.objects = objects
	director.def_lookup = Database.placeable
	var bee := director.spawn(Database.creature(&"bee"), Vector2(C * 16), true)
	_run(bee, 1.0)
	director.night = true
	_run(bee, 4.0)
	assert_eq(bee.state, Creature.State.SLEEP)
	assert_eq(bee.height(), 0.0)
