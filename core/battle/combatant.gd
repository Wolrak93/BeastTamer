class_name Combatant
extends RefCounted
## One beast of a battle line-up (BattleSetup.get_lineups, BattleManager.setup): the battle
## copy of its species and its level (Combat model v2 spec §8.2).

var species: BeastSpeciesData
## 1–256; 0 = StatConfig.default_level.
var level: int


func _init(beast: BeastSpeciesData, beast_level: int = 0) -> void:
	species = beast
	level = beast_level
