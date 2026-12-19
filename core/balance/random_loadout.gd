class_name RandomLoadout
extends RefCounted
## Random loadouts for the balance run (Cycle 2 spec §9): MAX_SPECIALS distinct abilities drawn
## from a species' pool.


## A copy of [param species]' pool shuffled with [param rng] and cut to MAX_SPECIALS abilities.
## A species without a pool gets a copy of its default loadout.
static func draw(species: BeastSpeciesData, rng: RandomNumberGenerator) -> Array[AbilityData]:
	var pool: Array[AbilityData] = species.ability_pool.duplicate()
	if pool.is_empty():
		return species.specials.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	return pool.slice(0, BeastSpeciesData.MAX_SPECIALS)
