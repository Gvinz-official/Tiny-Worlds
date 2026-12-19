extends TestCase
## Milestone 15: the audio system works with or without the sound files.


func test_missing_files_are_silent_not_errors() -> void:
	assert_true(Audio.stream_for("sfx/no_such_sound") == null)
	Audio.sfx(&"place")            # no file yet / or a file: either way no crash
	Audio.play_music(&"day")
	assert_eq(Audio.current_music(), &"day")
	Audio.play_music(&"")
	assert_eq(Audio.current_music(), &"")


func test_every_shipped_sound_is_known_and_loops_right() -> void:
	for id in Audio.SFX:
		var s := Audio.stream_for("sfx/" + String(id))
		if s != null:
			assert_false(_loops(s), "effect %s must not loop" % id)
	for group: String in ["music", "ambience"]:
		var ids: Array[StringName] = Audio.MUSIC if group == "music" else Audio.AMBIENCE
		for id in ids:
			var s := Audio.stream_for(group + "/" + String(id))
			if s != null:
				assert_true(_loops(s), "%s/%s loops" % [group, id])
	# Nothing in the folders that the game never plays.
	for group: String in ["music", "ambience", "sfx"]:
		var known: Array = Audio.SFX if group == "sfx" else (Audio.MUSIC if group == "music" else Audio.AMBIENCE + Audio.WEATHER)
		for f in DirAccess.get_files_at(Audio.DIR + group):
			if f.ends_with(".import") or f.begins_with("."):
				continue
			assert_true(known.has(StringName(f.get_basename())), "%s/%s is used" % [group, f])


func test_all_shipped_sounds_are_present() -> void:
	for id in Audio.SFX:
		assert_true(Audio.stream_for("sfx/" + String(id)) != null, "sfx/%s ships" % id)
	for id in Audio.MUSIC:
		assert_true(Audio.stream_for("music/" + String(id)) != null, "music/%s ships" % id)
	for id in Audio.AMBIENCE:
		assert_true(Audio.stream_for("ambience/" + String(id)) != null, "ambience/%s ships" % id)


static func _loops(s: AudioStream) -> bool:
	if s is AudioStreamOggVorbis:
		return (s as AudioStreamOggVorbis).loop
	if s is AudioStreamMP3:
		return (s as AudioStreamMP3).loop
	if s is AudioStreamWAV:
		return (s as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return false
