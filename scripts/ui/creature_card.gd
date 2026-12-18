class_name CreatureCard
extends PanelContainer
## Small card for the clicked animal: name, description, friendship, and
## "Pet" (leaves + friendship, then a cooldown per animal) / "Feed" (uses its
## favourite food from the bag, more friendship). Closes if the animal leaves.

signal message(text: String)

const PET_COOLDOWN := 120.0
const FEED_FRIENDSHIP := 3

## () -> float: the play clock.
var clock: Callable
var creature: Creature

@onready var _name: Label = %CardName
@onready var _desc: Label = %CardDesc
@onready var _friend: Label = %CardFriendship
@onready var _pet: Button = %Pet
@onready var _feed: Button = %Feed
@onready var _close: Button = %CardClose


func _ready() -> void:
	visible = false
	_pet.pressed.connect(pet)
	_feed.pressed.connect(feed)
	_close.pressed.connect(close)


func show_for(c: Creature) -> void:
	creature = c
	visible = true
	_refresh()


func close() -> void:
	creature = null
	visible = false


func _process(_delta: float) -> void:
	if visible and (creature == null or not is_instance_valid(creature) or creature.is_leaving()):
		close()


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
	if creature.data.activity == CreatureData.Activity.NIGHT:
		GameSession.count(&"night_pets")
	creature.cheer()
	message.emit(tr(&"CREATURE_HAPPY") % [creature.display_name(), creature.data.pet_reward])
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
	if creature.rare:
		_name.add_theme_color_override(&"font_color", ItemData.rarity_color(ItemData.Rarity.RARE).darkened(0.35))
	else:
		_name.remove_theme_color_override(&"font_color")
	_desc.text = tr(&"CREATURE_SLEEPING") if creature.state == Creature.State.SLEEP else tr(d.desc_key)
	_friend.text = tr(&"CREATURE_FRIENDSHIP") % int(GameSession.friendship.get(d.id, 0))
	var item := Database.item(d.favorite_food)
	_feed.text = tr(&"CREATURE_FEED") % (tr(item.name_key) if item else "?")
	_feed.disabled = item == null or GameSession.inventory.count(d.favorite_food) == 0


func _now() -> float:
	return float(clock.call()) if clock.is_valid() else 0.0
