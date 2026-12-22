class_name SaveMigration
extends RefCounted
## Turns the data of older saves into the current schema (Breeding spec §8.2, Obtaining beasts spec
## §7.2), so the serializers only know the current one.


## A copy of [param data] (a save of schema version [param version] with a list of beasts) in the
## current schema version. [param species_by_id]: StringName id -> BeastSpeciesData.
static func upgrade(
	data: Dictionary,
	version: int,
	species_by_id: Dictionary,
	rng: RandomNumberGenerator,
	economy: EconomyConfig,
) -> Dictionary:
	var upgraded := data
	if version < 2:
		upgraded = from_version_1(upgraded, species_by_id, rng)
	return from_version_2(upgraded, economy)


## A copy of [param data] (a version 1 save with a list of beasts) in schema version 2. Every beast
## of a known species gets a random sex, unknown ancestors and random intact appearance genes;
## everything else stays. [param species_by_id]: StringName id -> BeastSpeciesData.
static func from_version_1(
	data: Dictionary, species_by_id: Dictionary, rng: RandomNumberGenerator
) -> Dictionary:
	var upgraded := data.duplicate(true)
	upgraded["schema_version"] = 2
	for raw: Variant in upgraded["beasts"]:
		if raw is Dictionary:
			var species_id := StringName(str(raw.get("species", "")))
			var species: BeastSpeciesData = species_by_id.get(species_id)
			if species != null:
				_upgrade_beast(raw, species, rng)
	return upgraded


## A copy of [param data] in schema version 3: with the coins and seals of a new game (Obtaining
## beasts spec §7.2).
static func from_version_2(data: Dictionary, economy: EconomyConfig) -> Dictionary:
	var upgraded := data.duplicate(true)
	upgraded["schema_version"] = 3
	upgraded.merge(InventorySerializer.to_data(Inventory.starting(economy)), true)
	return upgraded


static func _upgrade_beast(
	raw: Dictionary, species: BeastSpeciesData, rng: RandomNumberGenerator
) -> void:
	raw["sex"] = Sex.to_id(Sex.random(species, rng))
	raw["mother_id"] = 0
	raw["father_id"] = 0
	raw["grandparent_ids"] = [0, 0, 0, 0]
	var genome: Variant = raw.get("genome")
	if not genome is Dictionary:
		return  # GenomeSerializer reports it
	for id in GeneGroups.appearance_groups():
		var genes := Genome.random_genes(rng, GeneGroups.APPEARANCE_GENES)
		genome[String(id)] = GenomeSerializer.genes_to_data(genes)
