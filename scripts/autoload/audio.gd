extends Node
## Plays music, ambience and short sound effects.
##
## Files live in res://assets/audio/{music,ambience,sfx}/<id>.(ogg|mp3|wav).
## A missing file is simply silent, so the game runs before every sound
## exists. Music and ambience cross-fade; effects come from a small pool of
## players with a touch of random pitch so repeats don't sound mechanical.

const DIR := "res://assets/audio/"
const EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]
## Every effect the game asks for (see docs/TDD.md, section 12).
const SFX: Array[StringName] = [&"ui_click", &"ui_open", &"error", &"place", &"remove",
	&"paint", &"clear", &"harvest", &"coins", &"pet", &"discover", &"quest", &"level_up",
	&"voice_buzz", &"voice_chime", &"voice_chirp", &"voice_hoot", &"voice_quack", &"voice_cluck",
	&"voice_croak", &"voice_squeak", &"voice_yip", &"voice_meow", &"voice_click", &"voice_bubble",
	&"voice_whale", &"thunder", &"star_fall", &"splash", &"pop"]
const MUSIC: Array[StringName] = [&"day", &"night"]
const AMBIENCE: Array[StringName] = [&"day", &"night"]
## Weather beds layered over the day/night ambience.
const WEATHER: Array[StringName] = [&"rain", &"wind"]
const POOL_SIZE := 8
const FADE_SECONDS := 2.5
const PITCH_JITTER := 0.06
## The quietest a faded-out track gets before it stops (dB).
const SILENT_DB := -40.0

var _music: Array[AudioStreamPlayer] = []
var _ambience: Array[AudioStreamPlayer] = []
var _music_id: StringName = &""
var _ambience_id: StringName = &""
var _weather: Array[AudioStreamPlayer] = []
var _weather_id: StringName = &""
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}       # path stem -> AudioStream or null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in 2:
		_music.append(_player(&"Music"))
		_ambience.append(_player(&"Ambience"))
		_weather.append(_player(&"Ambience"))
	for i in POOL_SIZE:
		_pool.append(_player(&"SFX"))
	Events.obstacle_cleared.connect(func(_id: StringName, _c: Vector2i) -> void: sfx(&"clear"))
	Events.creature_discovered.connect(func(_id: StringName) -> void: sfx(&"discover"))
	GameSession.level_reached.connect(func(_l: LevelData) -> void: sfx(&"level_up"))
	# Every button in the game clicks softly.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var b := node as BaseButton
		var click := sfx.bind(&"ui_click")
		if b.pressed.is_connected(click):
			return   # re-added to the tree: already wired
		b.pressed.connect(click)
		# A barely-there tick on hover (higher and much quieter than a click).
		b.mouse_entered.connect(func() -> void:
			if not b.disabled:
				sfx(&"ui_click", 1.7, -16.0))


## One short effect. Unknown ids are a programming error (warning once).
func sfx(id: StringName, pitch := 1.0, volume_db := 0.0) -> void:
	if not SFX.has(id):
		push_warning("Audio: unknown sound '%s'" % id)
		return
	var stream := stream_for("sfx/" + String(id))
	if stream == null or _pool.is_empty():   # empty only before _ready
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = pitch * _rng.randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER)
	p.volume_db = volume_db
	p.play()


func play_music(id: StringName) -> void:
	if id == _music_id or _music.is_empty():
		return
	_music_id = id
	_crossfade(_music, stream_for("music/" + String(id)) if id != &"" else null)


func play_ambience(id: StringName) -> void:
	if id == _ambience_id or _ambience.is_empty():
		return
	_ambience_id = id
	_crossfade(_ambience, stream_for("ambience/" + String(id)) if id != &"" else null)


## Layers a weather bed (rain, wind) over the ambience; &"" fades it out.
func play_weather(id: StringName) -> void:
	if id == _weather_id or _weather.is_empty():
		return
	_weather_id = id
	_crossfade(_weather, stream_for("ambience/" + String(id)) if id != &"" else null)


func current_weather() -> StringName:
	return _weather_id


func current_music() -> StringName:
	return _music_id


## The first file found for [param stem] ("sfx/place"), cached; null if none.
func stream_for(stem: String) -> AudioStream:
	if _cache.has(stem):
		return _cache[stem]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path := DIR + stem + "." + ext
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	if stream and not stem.begins_with("sfx/"):
		_set_loop(stream)
	_cache[stem] = stream
	return stream


static func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


## Fades the playing one of [param pair] out and [param stream] in on the other.
func _crossfade(pair: Array[AudioStreamPlayer], stream: AudioStream) -> void:
	var old := pair[0] if pair[0].playing else pair[1]
	var new := pair[1] if old == pair[0] else pair[0]
	if old.playing:
		var t := create_tween()
		t.tween_property(old, ^"volume_db", SILENT_DB, FADE_SECONDS)
		t.tween_callback(old.stop)
	if stream == null:
		return
	new.stream = stream
	new.volume_db = SILENT_DB
	new.play()
	create_tween().tween_property(new, ^"volume_db", 0.0, FADE_SECONDS)


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

