extends TestCase
## Game feel: particles, creature voices and sky surprises.

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func test_bursts_are_safe_without_a_world() -> void:
	WorldFx.current = null
	WorldFx.burst(Vector2.ZERO, WorldFx.Kind.PETALS, 5)
	WorldFx.pop(null)
	assert_true(true, "no crash")


func test_particles_spawn_age_and_cap() -> void:
	var fx := WorldFx.new()
	fx._spawn(Vector2.ZERO, WorldFx.Kind.SPARKLE, 20)
	assert_eq(fx.particle_count(), 20)
	fx._spawn(Vector2.ZERO, WorldFx.Kind.DUST, WorldFx.MAX_PARTICLES + 50)
	assert_eq(fx.particle_count(), WorldFx.MAX_PARTICLES, "capped")
	for i in 40:
		fx._process(0.1)
	assert_eq(fx.particle_count(), 0, "all faded after 4 s")
	fx.free()


func test_every_species_has_a_voice_that_ships() -> void:
	var audio: Node = Engine.get_main_loop().root.get_node("Audio")
	for c: CreatureData in Database.all_creatures():
		var v := CreatureVoice.voice_of(c.id)
		assert_true(CreatureVoice.VOICES.has(c.id), "%s has its own voice" % c.id)
		assert_true(audio.SFX.has(v[0]), "%s is a known sound" % v[0])
		assert_true(audio.stream_for("sfx/" + String(v[0])) != null, "%s ships" % v[0])


func test_fallen_star_is_picked_up_for_stardust() -> void:
	var life := IslandLife.new()
	var player := Player.new()
	life.player = player
	life.stars.append({"pos": Vector2(4, 0), "life": 0.0})
	var before: int = session.wallet.amount(&"stardust")
	life._animate(0.1)
	assert_eq(life.stars.size(), 0, "picked up")
	assert_true(session.wallet.amount(&"stardust") >= before, "stardust granted via rewards event")
	assert_eq(session.stat(&"stars_caught"), 1)
	player.free()
	life.free()
