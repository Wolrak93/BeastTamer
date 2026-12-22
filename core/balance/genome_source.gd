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
## IV 31 in every stat and no defect: the upper limit of what breeding can reach.
const PERFECT := "perfect"
const KINDS: Array[String] = [PLACEHOLDER, RANDOM, WILD, BRED, PERFECT]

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
	if kind == RANDOM or kind == WILD:
		return BeastInstance.create(species, level, rng, config, xp_config, genetics, kind == WILD)
	var genome := _perfect_genome() if kind == PERFECT else _bred_genome(species, rng, genetics)
	var beast := BeastInstance.of_genome(species, level, genome, config, xp_config)
	beast.sex = Sex.random(species, rng)
	return beast


func _bred_genome(
	species: BeastSpeciesData, rng: RandomNumberGenerator, genetics: GeneticsConfig
) -> Genome:
	line.wanted = TrainingRules.focus_order(species).slice(0, wanted_stats)
	return line.run(generations, genetics, rng).back()


static func _perfect_genome() -> Genome:
	var genome := Genome.new()
	for stat in Stat.all():
		var genes: Array[Gene] = []
		for i in GeneGroups.STAT_GENES:
			genes.append(Gene.new(Allele.from_unit(1.0), Allele.from_unit(1.0)))
		genome.set_group(GeneGroups.stat_group(stat), genes)
	return genome
