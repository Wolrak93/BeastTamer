class_name Breeding
extends RefCounted
## Lets a pair lay an egg (Breeding spec §7).


## The egg of the two beasts, laid at the Unix time [param now], or null when BreedingRules rejects
## the pair. When both are genderless, [param first] is the mother. [param bound_ids]: see
## SaveData.get_bound_ids. The caller adds the egg to SaveData.eggs and saves.
static func breed(
	first: BeastInstance,
	second: BeastInstance,
	bound_ids: Array[int],
	now: int,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> Egg:
	if BreedingRules.check(first, second, bound_ids) != BreedingRules.Problem.NONE:
		return null
	var mother := BreedingRules.mother_of(first, second)
	var father := second if mother == first else first
	var genome := Inheritance.child_genome(mother.genome, father.genome, genetics, rng)
	var child := BeastInstance.of_genome(
		mother.species, genetics.child_level, genome, stat_config, xp_config
	)
	child.sex = Sex.random(mother.species, rng)
	Kinship.set_parents(child, mother, father)
	return Egg.new(child, now)
