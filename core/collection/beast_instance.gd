class_name BeastInstance
extends RefCounted
## One individual beast (Individual beasts spec §6.1): species, genome, level, XP, training and
## loadout. Beasts of a collection have an id > 0; enemy instances keep id 0 and are thrown away
## after the battle.

## [method level_up] result: the training point was banked (the focus stat is full).
const TRAINING_BANKED := -1
## [method level_up] result: no training point (level above StatConfig.training_last_level).
const NO_TRAINING := -2

## Unique within a save slot, handed out by Collection.add; 0 = not in a collection. Only
## Collection and the save serializer set it: changing it later breaks the collection's id rules.
var id := 0
var species: BeastSpeciesData
## Empty = show the species' display name.
var nickname := ""
var genome := Genome.new()
## A Sex.Type; NONE exactly for genderless species.
var sex: int = Sex.Type.NONE
## Ids of the ancestors (Breeding spec §3.4), 0 = unknown. They stay when an ancestor is released.
var mother_id := 0
var father_id := 0
## Mother's mother, mother's father, father's mother, father's father.
var grandparent_ids: Array[int] = [0, 0, 0, 0]
## 1–256.
var level := 1
## Total XP (spec §5.1); Progression keeps the level in step with it.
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


## A new beast of [param beast_species] at [param beast_level] (spec §6.1): a random genome (§3.3)
## with hidden defects (Breeding spec §4.4), a random sex, no known ancestors, the XP of its level
## (§5.1), the automatic training of its level (§4.3) and the species' default loadout, spelled out
## when the species has an ability pool. [param genetics]: null = the script defaults. Only a
## [param wild] beast can have defective genes; others carry at most one broken allele per gene.
## Training dummies are never individual beasts.
static func create(
	beast_species: BeastSpeciesData,
	beast_level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
	wild: bool = false,
) -> BeastInstance:
	assert(not beast_species.training_dummy, "A training dummy is not an individual beast")
	assert(
		beast_level >= StatFormula.MIN_LEVEL and beast_level <= StatFormula.MAX_LEVEL, "level 1-256"
	)
	var chances := genetics if genetics != null else GeneticsConfig.new()
	var random_genome := Genome.random(rng, {}, chances.wild_broken_chance)
	if not wild:
		random_genome.mend_defective_genes()
	var beast := of_genome(beast_species, beast_level, random_genome, config, xp_config)
	beast.sex = Sex.random(beast_species, rng)
	return beast


## A beast with [param beast_genome] (not copied) and the XP, automatic training and default loadout
## of a new beast at [param beast_level]. The caller sets its sex and ancestors.
static func of_genome(
	beast_species: BeastSpeciesData,
	beast_level: int,
	beast_genome: Genome,
	config: StatConfig,
	xp_config: XpConfig,
) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = beast_species
	beast.genome = beast_genome
	beast.level = beast_level
	beast.xp = XpRules.total_xp(beast_level, xp_config)
	if not beast_species.ability_pool.is_empty():
		beast.loadout.assign(beast_species.specials)
	TrainingRules.apply_automatic(beast, config)
	return beast


## The nine IVs from the genome, in Stat.Type order.
func get_ivs() -> Array[int]:
	return genome.get_ivs()


## The defective genes per stat, in Stat.Type order: more than 0 = an ailment (Breeding spec §5).
func get_defects() -> Array[int]:
	return genome.get_stat_defects()


func get_display_name() -> String:
	return nickname if not nickname.is_empty() else species.display_name


## The abilities this beast fights with: [member loadout], or the default loadout if empty. Read
## only: the default loadout is the species' own array.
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
## the banked points when the focus is full; none when the new level adds nothing to
## TrainingRules.budget (above StatConfig.training_last_level). Returns the Stat.Type that got the
## point, [constant TRAINING_BANKED] or [constant NO_TRAINING]. The caller keeps the level below
## StatFormula.MAX_LEVEL.
func level_up(config: StatConfig) -> int:
	assert(level < StatFormula.MAX_LEVEL, "Already at the highest level")
	level += 1
	if TrainingRules.budget(level, config) == TrainingRules.budget(level - 1, config):
		return NO_TRAINING
	if training[focus] < config.training_max:
		training[focus] += 1
		return focus
	banked_points += 1
	return TRAINING_BANKED
