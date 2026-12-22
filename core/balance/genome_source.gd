class_name GenomeSource
extends RefCounted
## Where the beasts of one team in a balance run get their genomes from (Breeding spec §10 item 6).

## No genomes: placeholder IVs, no training, no ailments.
const PLACEHOLDER := "placeholder"
## Like starters and enemies: random, never an ailment.
const RANDOM := "random"
## Like caught beasts: random, ailments possible.
const WILD := "wild"
## The last generation of a BreedingLine.
const BRED := "bred"
const KINDS: Array[String] = [PLACEHOLDER, RANDOM, WILD, BRED]

var kind: String
## Only used by BRED: every beast comes from a line of its own.
var line: BreedingLine
var generations: int
## Only used by BRED: the keeper selects by the IVs of the species' n highest base stats, the ones
## that automatic training fills first; 0 = by all nine.
var wanted_stats := 0


func _init(
	source_kind: String, breeding_line: BreedingLine = null, line_generations: int = 0
) -> void:
	assert(is_known(source_kind), "Unknown genome source %s" % source_kind)
	assert(source_kind != BRED or breeding_line != null, "Bred genomes need a breeding line")
	kind = source_kind
	line = breeding_line
	generations = line_generations


static func is_known(source_kind: String) -> bool:
	return KINDS.has(source_kind)


## A new beast at [param level] with the automatic training of its level. Not for PLACEHOLDER.
func create(
	species: BeastSpeciesData,
	level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> BeastInstance:
	assert(kind != PLACEHOLDER, "Placeholders are not individual beasts")
	if kind != BRED:
		return BeastInstance.create(species, level, rng, config, xp_config, genetics, kind == WILD)
	line.wanted = TrainingRules.focus_order(species).slice(0, wanted_stats)
	var genome: Genome = line.run(generations, genetics, rng).back()
	var beast := BeastInstance.of_genome(species, level, genome, config, xp_config)
	beast.sex = Sex.random(species, rng)
	return beast
