class_name TraderOffer
extends Resource
## One line a trader may bring: an item, its price and how likely it is to be
## in stock on a given visit.

@export var item: StringName
@export var currency: StringName = &"leaves"
@export_range(1, 100000) var price := 10
@export_range(1, 20) var count_min := 1
@export_range(1, 20) var count_max := 1
## Chance to be in stock on a visit (1 = always).
@export_range(0.0, 1.0) var chance := 1.0
