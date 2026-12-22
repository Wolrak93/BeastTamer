class_name SaveMigration
extends RefCounted
## Turns the data of older saves into the current schema (Breeding spec §8.2), so the serializers
## only know the current one.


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
