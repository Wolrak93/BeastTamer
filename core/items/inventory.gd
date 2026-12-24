class_name Inventory
extends RefCounted
## The coins and seal stones of one save slot (Obtaining beasts spec §5). Only its methods change
## them, so neither ever falls below 0. Ids it does not know (e.g. from a newer build) are kept.

var _coins := 0
## SealData id (StringName) -> number of stones.
var _seals := {}


## [param seals] is copied.
func _init(coins: int = 0, seals: Dictionary = {}) -> void:
	assert(coins >= 0, "Coins are never negative")
	_coins = coins
	_seals = seals.duplicate()


## What a new game starts with.
static func starting(config: EconomyConfig) -> Inventory:
	return Inventory.new(config.starting_coins, config.starting_seals)


func get_coins() -> int:
	return _coins


func earn(coins: int) -> void:
	assert(coins >= 0, "Use buy to spend coins")
	_coins += coins


## How many stones of the kind [param seal_id] there are.
func count_of(seal_id: StringName) -> int:
	return _seals.get(seal_id, 0)


## A copy: SealData id (StringName) -> number of stones.
func get_seals() -> Dictionary:
	return _seals.duplicate()


## The kinds in [param seals] that bind a beast of [param level] and of which there is a stone; the
## order stays.
func owned_for(seals: Array[SealData], level: int) -> Array[SealData]:
	return seals.filter(
		func(seal: SealData) -> bool: return seal.can_bind(level) and count_of(seal.id) > 0
	)


func can_buy(seal: SealData) -> bool:
	return _coins >= seal.price


## Buys one stone; false (nothing changes) when the coins do not reach.
func buy(seal: SealData) -> bool:
	if not can_buy(seal):
		return false
	_coins -= seal.price
	_seals[seal.id] = count_of(seal.id) + 1
	return true


## Uses up one stone; false when there is none.
func use(seal: SealData) -> bool:
	if count_of(seal.id) == 0:
		return false
	_seals[seal.id] = count_of(seal.id) - 1
	return true
