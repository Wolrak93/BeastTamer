class_name BreedingLine
extends RefCounted
## One line of descent for balance measurements (Breeding spec §10 item 6), bred with the real
## Inheritance code. Works on genomes only: species, sex and eggs do not matter here.
##
## Every generation the pair has [member litter] children, and the best ones by the IVs of the
## [member wanted] stats breed on. A
## defective gene counts 0 in the IV, so this choice also avoids ailments, as a player would.

## Children per generation: at least 2 when siblings pair up, else at least 1.
var litter: int
## Every n-th generation breeds with a new wild beast instead of a sibling; 0 = never, 1 = always.
var fresh_every: int
## The stats (Stat.Type) whose IVs the keeper selects by; empty = all nine.
var wanted: Array[int] = []


## The defaults are brother and sister without any selection.
func _init(litter_size: int = 2, fresh_mate_every: int = 0) -> void:
	assert(litter_size >= (1 if fresh_mate_every == 1 else 2), "Siblings need a litter of 2")
	assert(fresh_mate_every >= 0, "fresh_every must not be negative")
	litter = litter_size
	fresh_every = fresh_mate_every


## The genome that carries the line on in each generation; index 0 is the wild founder. With a
## sibling as the next mate, one half of the litter is female and the other male, and the best of
## each half pair up: the result is the best daughter. With a fresh mate it is the best child.
func run(generations: int, genetics: GeneticsConfig, rng: RandomNumberGenerator) -> Array[Genome]:
	var keeper := _wild(genetics, rng)
	var mate := _wild(genetics, rng)
	var kept: Array[Genome] = [keeper]
	for generation in range(1, generations + 1):
		var children: Array[Genome] = []
		for i in litter:
			children.append(Inheritance.child_genome(keeper, mate, genetics, rng))
		if fresh_every > 0 and generation % fresh_every == 0:
			keeper = _best(children)
			mate = _wild(genetics, rng)
		else:
			var daughters := ceili(litter / 2.0)
			keeper = _best(children.slice(0, daughters))
			mate = _best(children.slice(daughters))
		kept.append(keeper)
	return kept


## The sum of the IVs of [param stats] (empty = all nine) of [param genome].
static func iv_sum(genome: Genome, stats: Array[int] = []) -> int:
	var total := 0
	for stat in stats if not stats.is_empty() else Stat.all():
		total += genome.get_iv(stat)
	return total


func _best(genomes: Array[Genome]) -> Genome:
	var best := genomes[0]
	var best_sum := iv_sum(best, wanted)
	for i in range(1, genomes.size()):
		var sum := iv_sum(genomes[i], wanted)
		if sum > best_sum:
			best = genomes[i]
			best_sum = sum
	return best


static func _wild(genetics: GeneticsConfig, rng: RandomNumberGenerator) -> Genome:
	return Genome.random(rng, {}, genetics.wild_broken_chance)
