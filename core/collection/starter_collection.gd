class_name StarterCollection
extends RefCounted
## The save of a new game (Individual beasts spec §6.6): one beast per roster species (training
## dummies excluded) at XpConfig.starter_level, the first of them as the own team.


## A new save created at [param now] (Unix time). [param roster]: BeastSpeciesData in roster order;
## the own team gets the first [param team_size] beasts, padded with 0 (empty slots).
## [param economy]: the starting coins and seals (null = script defaults).
static func create_save(
	roster: Array,
	team_size: int,
	now: int,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
	economy: EconomyConfig = null,
) -> SaveData:
	var save := SaveData.new()
	save.created_at = now
	save.played_at = now
	save.inventory = Inventory.starting(economy if economy != null else EconomyConfig.new())
	for species: BeastSpeciesData in roster:
		if species.training_dummy:
			continue
		var beast := BeastInstance.create(
			species, xp_config.starter_level, rng, stat_config, xp_config, genetics
		)
		save.collection.add(beast)
	var beasts := save.collection.get_beasts()
	for slot in team_size:
		save.team.append(beasts[slot].id if slot < beasts.size() else 0)
	return save
