class_name CreatureVoice
extends RefCounted
## Each species has its own little sound (assets/audio/sfx/voice_*.ogg).
## Played when petted, and now and then when the player walks past.

const VOICES := {
	&"bee": [&"voice_buzz", 1.1], &"dragonfly": [&"voice_buzz", 1.4], &"ladybug": [&"voice_chime", 1.5],
	&"butterfly": [&"voice_chime", 1.2], &"firefly": [&"voice_chime", 1.35], &"snail": [&"voice_squeak", 0.7],
	&"sparrow": [&"voice_chirp", 1.0], &"owl": [&"voice_hoot", 1.0], &"duck": [&"voice_quack", 1.0],
	&"chicken": [&"voice_cluck", 1.0], &"frog": [&"voice_croak", 1.0], &"turtle": [&"voice_croak", 0.75],
	&"rabbit": [&"voice_squeak", 1.2], &"vole": [&"voice_squeak", 1.45], &"hedgehog": [&"voice_squeak", 0.95],
	&"squirrel": [&"voice_chirp", 1.4], &"fox": [&"voice_yip", 1.0], &"cat": [&"voice_meow", 1.0],
	&"crab": [&"voice_click", 1.0], &"fish": [&"voice_bubble", 1.0], &"moon_deer": [&"voice_chime", 0.7],
	&"star_moth": [&"voice_chime", 0.9], &"sky_whale": [&"voice_whale", 1.0],
	&"cloud_bunny": [&"voice_squeak", 1.35], &"cloud_swift": [&"voice_chirp", 1.25],
	&"storm_firefly": [&"voice_chime", 1.6], &"spark_dragonfly": [&"voice_buzz", 1.6],
	&"aurora_fox": [&"voice_yip", 1.2], &"aurora_butterfly": [&"voice_chime", 1.1],
	&"star_snail": [&"voice_chime", 0.8], &"night_cat": [&"voice_meow", 0.85],
}


static func voice_of(species_id: StringName) -> Array:
	return VOICES.get(species_id, [&"voice_chime", 1.0])


static func speak(species_id: StringName, volume_db := 0.0) -> void:
	var v := voice_of(species_id)
	Audio.sfx(v[0], float(v[1]), volume_db)
