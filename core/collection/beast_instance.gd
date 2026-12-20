class_name BeastInstance
extends RefCounted
## One individual beast (Individual beasts spec §6.1): species, genome, level, XP, training and
## loadout. Beasts of a collection have an id > 0; enemy instances keep id 0 and are thrown away
## after the battle.

## [method level_up] result: the training point was banked (the focus stat is full).
const TRAINING_BANKED := -1
## [method level_up] result: no training point (level above StatConfig.training_last_level).
const NO_TRAINING := -2

## Unique within a save slot, handed out by Collection.add; 0 = not in a collection.
var id := 0
var species: BeastSpeciesData
## Empty = show the species' display name.
var nickname := ""
var genome := Genome.new()
## 1–256.
var level := 1
## Total XP (spec §5); always matches [member level] once Progression exists (Cycle 3.2 item 3).
var xp := 0
## One value per Stat.Type, each 0..StatConfig.training_max (spec §4.1).
var training: Array[int] = []
## The Stat.Type that receives new training points.
var focus: int = Stat.Type.HP
## Training points that did not fit into the focus stat (spec §4.2).
var banked_points := 0
## Equipped abilities in slot order, from the species' pool; empty = the species' default loadout.
var loadout: Array[AbilityData] = []


func _init() -> void:
	training.resize(Stat.Type.size())
	training.fill(0)


## The nine IVs from the genome, in Stat.Type order.
func get_ivs() -> Array[int]:
	return genome.get_ivs()


func get_display_name() -> String:
	return nickname if not nickname.is_empty() else species.display_name


## The abilities this beast fights with: [member loadout], or the default loadout if empty.
func get_loadout() -> Array[AbilityData]:
	return loadout if not loadout.is_empty() else species.specials


## Makes [param stat] (a Stat.Type) the focus; banked points flow into it up to
## StatConfig.training_max (spec §4.2).
func set_focus(stat: int, config: StatConfig) -> void:
	assert(stat >= 0 and stat < Stat.Type.size(), "Unknown stat %d" % stat)
	focus = stat
	var moved := clampi(config.training_max - training[stat], 0, banked_points)
	training[stat] += moved
	banked_points -= moved


## Raises the level by one and hands out its training point (spec §4.2): to the focus stat, or to
## the banked points when the focus is full; none above StatConfig.training_last_level. Returns the
## Stat.Type that got the point, [constant TRAINING_BANKED] or [constant NO_TRAINING]. The caller
## keeps the level below StatFormula.MAX_LEVEL.
func level_up(config: StatConfig) -> int:
	assert(level < StatFormula.MAX_LEVEL, "Already at the highest level")
	level += 1
	if level > config.training_last_level:
		return NO_TRAINING
	if training[focus] < config.training_max:
		training[focus] += 1
		return focus
	banked_points += 1
	return TRAINING_BANKED
