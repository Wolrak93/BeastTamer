class_name Combatant
extends RefCounted
## One beast of a battle line-up (BattleSetup.get_lineups, BattleManager.setup): the battle copy
## of its species, its level (Combat model v2 spec §8.2), and its IVs and training (Individual
## beasts spec §7.1).

var species: BeastSpeciesData
## 1–256; 0 = StatConfig.default_level.
var level: int
## One IV per Stat.Type; empty = StatConfig.iv_placeholder.
var ivs: Array[int] = []
## One training value per Stat.Type; empty = StatConfig.training_placeholder.
var training: Array[int] = []


## [param beast_ivs] and [param beast_training] are copied.
func _init(
	beast: BeastSpeciesData,
	beast_level: int = 0,
	beast_ivs: Array[int] = [],
	beast_training: Array[int] = [],
) -> void:
	species = beast
	level = beast_level
	ivs = beast_ivs.duplicate()
	training = beast_training.duplicate()
