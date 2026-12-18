extends TestCase
## Milestone 13: the island spirit's tutorial.


func after_each() -> void:
	GameSession.new_game()


func _facts(over: Dictionary = {}) -> Dictionary:
	var f := {&"moved": 0.0, &"cleared": 0, &"building": 0, &"flowers": 0, &"trees": 0,
		&"species": 0, &"petted": 0, &"board": 0}
	f.merge(over, true)
	return f


func test_steps_have_texts_in_both_languages() -> void:
	for id in Tutorial.STEPS:
		assert_true(Tutorial.NEEDS.has(id), "%s has a need" % id)
		for suffix in ["SAY", "GOAL"]:
			var key := StringName("TUT_%s_%s" % [String(id).to_upper(), suffix])
			for loc in ["ru", "en"]:
				var text := TranslationServer.get_translation_object(loc).get_message(key)
				assert_true(not String(text).is_empty(), "%s in %s" % [key, loc])


func test_new_game_starts_the_tutorial() -> void:
	var t := GameSession.tutorial
	assert_true(t.is_active())
	assert_eq(t.current(), &"walk")


func test_counting_step_needs_new_progress() -> void:
	var t := Tutorial.new()
	t.step = Tutorial.STEPS.find(&"clear")
	# Obstacles cleared before the step don't count.
	assert_false(t.check(_facts({&"cleared": 5}), 3.0))
	assert_false(t.check(_facts({&"cleared": 5}), 3.0))
	assert_true(t.check(_facts({&"cleared": 6}), 0.25))
	assert_eq(t.current(), &"build")


func test_state_step_can_be_met_already() -> void:
	var t := Tutorial.new()
	t.step = Tutorial.STEPS.find(&"flowers")
	assert_false(t.check(_facts({&"flowers": 1}), 3.0))
	assert_true(t.check(_facts({&"flowers": 2}), 0.25))


func test_step_stays_long_enough_to_read() -> void:
	var t := Tutorial.new()
	t.step = Tutorial.STEPS.find(&"build")
	assert_false(t.check(_facts({&"building": 1}), 0.5))
	assert_false(t.check(_facts({&"building": 1}), 1.0))
	assert_true(t.check(_facts({&"building": 1}), 1.5))


func test_whole_run_finishes() -> void:
	var t := Tutorial.new()
	var f := _facts()
	var done := 0
	for id in Tutorial.STEPS:
		var need: Array = Tutorial.NEEDS[id]
		t.check(f, 0.0)  # step begins: counting facts take their base here
		f[need[0]] = float(f[need[0]]) + float(need[1])
		assert_true(t.check(f, Tutorial.MIN_SHOW), "step %s" % id)
		done += 1
	assert_eq(done, Tutorial.STEPS.size())
	assert_true(t.finished)
	assert_false(t.is_active())
	assert_false(t.check(f, 1.0))
	assert_almost_eq(t.progress(), 1.0)


func test_skip_and_save_round_trip() -> void:
	var t := Tutorial.new()
	t.step = 3
	var back := Tutorial.from_dict(t.to_dict())
	assert_eq(back.step, 3)
	assert_true(back.is_active())
	t.skip()
	back = Tutorial.from_dict(t.to_dict())
	assert_true(back.finished)
	assert_true(back.skipped)
	assert_false(back.is_active())
	# Garbage never breaks it.
	back = Tutorial.from_dict({"step": "x", "finished": 7})
	assert_eq(back.step, 0)
	back = Tutorial.from_dict({"step": 999})
	assert_true(back.finished)


func test_session_saves_tutorial_and_old_saves_skip_it() -> void:
	GameSession.tutorial.step = 2
	var data := GameSession.to_dict()
	GameSession.new_game()
	GameSession.load_dict(data)
	assert_eq(GameSession.tutorial.step, 2)
	assert_true(GameSession.tutorial.is_active())
	data.erase("tutorial")
	GameSession.load_dict(data)
	assert_false(GameSession.tutorial.is_active(), "saves from before the spirit skip it")


func test_creature_hints_name_unmet_species() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var line := TutorialDirector.hint_line(rng)
	assert_false(line.is_empty())
	for s in Database.all_creatures():
		GameSession.discovered[s.id] = true
	assert_eq(TutorialDirector.hint_line(rng), "", "no hint once everyone was met")
