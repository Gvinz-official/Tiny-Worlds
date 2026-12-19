class_name CreatureCard
extends PanelContainer
## Small card for the clicked animal: name, description, friendship, and
## "Pet" (leaves + friendship, then a cooldown per animal) / "Feed" (uses its
## favourite food from the bag, more friendship). Closes if the animal leaves.

signal message(text: String)

const PET_COOLDOWN := 300.0
const FEED_FRIENDSHIP := 3
## Petting a legendary very rarely leaves a star shard (a secret item).
const STAR_SHARD_CHANCE := 0.004

## () -> float: the play clock.
var clock: Callable
var creature: Creature

@onready var _name: Label = %CardName
@onready var _desc: Label = %CardDesc
@onready var _friend: Label = %CardFriendship
@onready var _pet: Button = %Pet
@onready var _feed: Button = %Feed
@onready var _close: Button = %CardClose
var _collect := Button.new()
## From friendship level 3 the animal can be given a name.
var _name_edit := LineEdit.new()


func _ready() -> void:
	add_to_group(&"ui_window")
	visible = false
	_pet.pressed.connect(pet)
	_feed.pressed.connect(feed)
	_close.pressed.connect(close)
	_collect.name = &"Collect"
	_collect.pressed.connect(collect)
	_pet.add_sibling(_collect)
	_collect.get_parent().move_child(_collect, _pet.get_index())
	_collect.visible = false
	_name_edit.name = &"NameEdit"
	_name_edit.max_length = Creature.NAME_MAX
	_name_edit.placeholder_text = tr(&"CREATURE_NAME_HINT")
	_name_edit.process_mode = Node.PROCESS_MODE_ALWAYS
	_name_edit.focus_entered.connect(func() -> void: get_tree().paused = true)
	_name_edit.focus_exited.connect(_on_name_done)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _name_edit.release_focus())
	_friend.add_sibling(_name_edit)
	_name_edit.visible = false


func show_for(c: Creature) -> void:
	creature = c
	visible = true
	_refresh()


func close() -> void:
	if _name_edit.has_focus():
		_name_edit.release_focus()
	creature = null
	visible = false


## Gives the shown animal a name (needs friendship level 3). "" clears it.
func rename(text: String) -> bool:
	if creature == null or GameSession.friend_level(creature.data.id) < GameSession.NAME_LEVEL:
		return false
	creature.nickname = Creature.clean_name(text)
	_refresh()
	return true


func _on_name_done() -> void:
	get_tree().paused = false
	if creature and _name_edit.text.strip_edges() != creature.nickname:
		if rename(_name_edit.text) and creature.nickname != "":
			message.emit(tr(&"CREATURE_NAMED") % creature.nickname)


func _process(_delta: float) -> void:
	if visible and (creature == null or not is_instance_valid(creature) or creature.is_leaving()):
		close()
	elif visible:
		_collect.visible = creature.has_product()


## Takes the animal's product into the bag. Returns true if there was one.
func collect() -> bool:
	if creature == null or not creature.has_product():
		return false
	var id := creature.take_product()
	GameSession.grant([{"reward": id, "amount": 1}])
	GameSession.count(&"collected")
	Audio.sfx(&"harvest", 1.15)
	creature.cheer()
	var item := Database.item(id)
	message.emit(tr(&"CREATURE_COLLECTED") % (tr(item.name_key) if item else String(id)))
	_refresh()
	return true


## Pets the shown animal. Returns leaves earned.
func pet() -> int:
	if creature == null:
		return 0
	if creature.state == Creature.State.SLEEP:
		message.emit(tr(&"CREATURE_SLEEPING"))
		return 0
	var now := _now()
	if now < creature.pet_ready_at:
		message.emit(tr(&"CREATURE_PET_LATER"))
		return 0
	creature.pet_ready_at = now + PET_COOLDOWN
	GameSession.add_friendship(creature.data.id, 1)
	GameSession.wallet.add(&"leaves", creature.data.pet_reward)
	GameSession.count(&"petted")
	Audio.sfx(&"pet")
	WorldFx.burst(creature.body_center(), WorldFx.Kind.HEART, 3)
	WorldFx.pop(creature, 0.6)
	CreatureVoice.speak(creature.data.id)
	if creature.data.activity == CreatureData.Activity.NIGHT:
		GameSession.count(&"night_pets")
	creature.cheer()
	message.emit(tr(&"CREATURE_HAPPY") % [creature.display_name(), creature.data.pet_reward])
	if creature.data.legendary and randf() < STAR_SHARD_CHANCE:
		GameSession.grant([{"reward": &"star_shard", "amount": 1}])
		GameSession.count(&"star_shards")
		message.emit(tr(&"STAR_SHARD_FOUND"))
	_refresh()
	return creature.data.pet_reward


## Feeds the favourite food. Returns true if fed.
func feed() -> bool:
	if creature == null:
		return false
	var food := creature.data.favorite_food
	var item := Database.item(food)
	if item == null or not GameSession.inventory.remove(food, 1):
		message.emit(tr(&"CREATURE_NO_FOOD") % (tr(item.name_key) if item else String(food)))
		return false
	GameSession.add_friendship(creature.data.id, FEED_FRIENDSHIP)
	GameSession.count(&"fed")
	Audio.sfx(&"pet", 0.9)
	GameSession.wallet.add(&"leaves", creature.data.pet_reward * 2)
	creature.cheer()
	message.emit(tr(&"CREATURE_HAPPY") % [creature.display_name(), creature.data.pet_reward * 2])
	_refresh()
	return true


func _refresh() -> void:
	if creature == null:
		return
	var d := creature.data
	_name.text = creature.display_name()
	if d.legendary:
		_name.add_theme_color_override(&"font_color", ItemData.rarity_color(ItemData.Rarity.LEGENDARY).darkened(0.35))
	elif creature.rare:
		_name.add_theme_color_override(&"font_color", ItemData.rarity_color(ItemData.Rarity.RARE).darkened(0.35))
	else:
		_name.remove_theme_color_override(&"font_color")
	_desc.text = tr(&"CREATURE_SLEEPING") if creature.state == Creature.State.SLEEP else tr(d.desc_key)
	if creature.housed:
		_desc.text += "\n" + tr(&"CREATURE_HOUSED")
	elif d.home != &"":
		var home := Database.placeable(d.home)
		if home:
			_desc.text += "\n" + tr(&"CREATURE_HOME_WANTED") % tr(home.name_key)
	_friend.text = friendship_text(d.id)
	var can_name := GameSession.friend_level(d.id) >= GameSession.NAME_LEVEL
	_name_edit.visible = can_name
	if can_name and not _name_edit.has_focus():
		_name_edit.text = creature.nickname
	var item := Database.item(d.favorite_food)
	_feed.text = tr(&"CREATURE_FEED") % (tr(item.name_key) if item else "?")
	_feed.disabled = item == null or GameSession.inventory.count(d.favorite_food) == 0
	var product := Database.item(d.product)
	_collect.text = tr(&"CREATURE_COLLECT") % (tr(product.name_key) if product else "?")
	_collect.visible = creature.has_product()


static func friendship_text(species_id: StringName) -> String:
	var lvl := GameSession.friend_level(species_id)
	if lvl >= GameSession.MAX_FRIEND_LEVEL:
		return TranslationServer.translate(&"FRIEND_BEST")
	return TranslationServer.translate(&"FRIEND_LEVEL") % [lvl, GameSession.friend_points_to_next(species_id)]


func _now() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0
