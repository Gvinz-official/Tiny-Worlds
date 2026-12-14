class_name Wallet
extends RefCounted
## The three currencies. Pure data; emits [signal changed] on every change.
## Conversion only goes down: diamonds -> stardust -> leaves.

signal changed(currency: StringName, amount: int, delta: int)

const CURRENCIES: Array[StringName] = [&"leaves", &"stardust", &"diamonds"]
const STARDUST_PER_DIAMOND := 25
const LEAVES_PER_STARDUST := 50
const MAX_AMOUNT := 999_999_999

var _amounts := {&"leaves": 0, &"stardust": 0, &"diamonds": 0}


static func is_currency(id: StringName) -> bool:
	return CURRENCIES.has(id)


func amount(currency: StringName) -> int:
	return _amounts.get(currency, 0)


## [param price]: {currency: amount}.
func can_afford(price: Dictionary) -> bool:
	for c: StringName in price:
		if amount(c) < int(price[c]):
			return false
	return true


func add(currency: StringName, value: int) -> void:
	if not is_currency(currency) or value == 0:
		return
	var before := amount(currency)
	_amounts[currency] = clampi(before + value, 0, MAX_AMOUNT)
	changed.emit(currency, _amounts[currency], _amounts[currency] - before)


## Pays [param price] if affordable. Returns false (and changes nothing) if not.
func spend(price: Dictionary) -> bool:
	if not can_afford(price):
		return false
	for c: StringName in price:
		add(c, -int(price[c]))
	return true


## Converts [param count] units of [param from] one step down. False if the
## direction is not allowed or there is not enough.
func convert_down(from: StringName, count: int = 1) -> bool:
	if count <= 0 or amount(from) < count:
		return false
	match from:
		&"diamonds":
			add(&"diamonds", -count)
			add(&"stardust", count * STARDUST_PER_DIAMOND)
		&"stardust":
			add(&"stardust", -count)
			add(&"leaves", count * LEAVES_PER_STARDUST)
		_:
			return false
	return true


func to_dict() -> Dictionary:
	var d := {}
	for c in CURRENCIES:
		d[String(c)] = amount(c)
	return d


static func from_dict(data: Dictionary) -> Wallet:
	var w := Wallet.new()
	for c in CURRENCIES:
		var v: Variant = data.get(String(c), 0)
		if v is int or v is float:
			w._amounts[c] = clampi(int(v), 0, MAX_AMOUNT)
	return w
