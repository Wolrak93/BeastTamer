class_name SaveSerializer
extends RefCounted
## SaveData ↔ JSON-ready Dictionary (Individual beasts spec §6.3, §6.4). The layout is documented in
## docs/superpowers/plans/2026-12-20-save-system.md ("JSON layout") and in the Breeding spec §8.1.


static func to_data(save: SaveData) -> Dictionary:
	var beasts := []
	for beast in save.collection.get_beasts():
		beasts.append(BeastSerializer.to_data(beast))
	for raw in save.unloaded_beasts:
		beasts.append(raw.duplicate(true))
	var eggs := []
	for egg in save.eggs:
		eggs.append(EggSerializer.to_data(egg))
	for raw in save.unloaded_eggs:
		eggs.append(raw.duplicate(true))
	var data := {
		"schema_version": SaveData.SCHEMA_VERSION,
		"created_at": save.created_at,
		"played_at": save.played_at,
		"next_id": save.collection.get_next_id(),
		"team": Array(save.team),
		"beasts": beasts,
		"eggs": eggs,
	}
	data.merge(InventorySerializer.to_data(save.inventory))
	return data


## The save stored in [param data], or null when it is not a save this version can read: not a
## Dictionary, a schema version that is missing, below 1 or newer than SaveData.SCHEMA_VERSION, or
## no list of beasts. Beasts and eggs that cannot be loaded are kept raw; every problem adds a
## line to [param warnings]. An older save is upgraded first (SaveMigration). [param rng] draws
## values an old or damaged save lacks (null = a new one); [param economy] sets the coins and seals
## of saves from before them (null = script defaults).
static func from_data(
	data: Variant,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
	rng: RandomNumberGenerator = null,
	economy: EconomyConfig = null,
) -> SaveData:
	if not data is Dictionary:
		warnings.append("the save is not a dictionary")
		return null
	var version := BeastSerializer.to_int(data.get("schema_version"), 0)
	if version < 1 or version > SaveData.SCHEMA_VERSION:
		warnings.append("unsupported schema version %s" % [data.get("schema_version")])
		return null
	var beasts: Variant = data.get("beasts")
	if not beasts is Array:
		warnings.append("the save has no list of beasts")
		return null
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var migrated := version < SaveData.SCHEMA_VERSION
	if migrated:
		var goods := economy if economy != null else EconomyConfig.new()
		data = SaveMigration.upgrade(data, version, species_by_id, rng, goods)
		beasts = data["beasts"]
	var save := SaveData.new()
	save.migrated = migrated
	save.created_at = BeastSerializer.to_int(data.get("created_at"), 0)
	save.played_at = BeastSerializer.to_int(data.get("played_at"), 0)
	save.collection = Collection.new(_next_id(data.get("next_id"), beasts))
	for raw in beasts:
		_load_beast(save, raw, species_by_id, stat_config, xp_config, warnings, rng)
	_load_team(save, data.get("team", []), warnings)
	save.inventory = InventorySerializer.from_data(data, warnings)
	_load_eggs(save, data.get("eggs", []), species_by_id, stat_config, xp_config, warnings, rng)
	return save


static func _load_beast(
	save: SaveData,
	raw: Variant,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
	rng: RandomNumberGenerator,
) -> void:
	if not raw is Dictionary:
		warnings.append("a beast entry is not a dictionary and is dropped")
		return
	var beast := BeastSerializer.from_data(
		raw, species_by_id, stat_config, xp_config, warnings, rng
	)
	if beast != null and save.collection.add(beast) == 0:
		warnings.append("beast %d: the id is already taken" % beast.id)
		beast = null
	if beast == null:
		save.unloaded_beasts.append(raw.duplicate(true))


## The stored next id, raised above every id in [param beasts]: the raw entries that cannot be
## loaded keep their ids, so a new beast must never get one of them.
static func _next_id(stored: Variant, beasts: Array) -> int:
	var next_id := BeastSerializer.to_int(stored, 1)
	for raw in beasts:
		if raw is Dictionary:
			next_id = maxi(next_id, BeastSerializer.to_int(raw.get("id"), 0) + 1)
	return next_id


## The team ids; entries that are not ids, not in the collection or already in the team become 0
## (an empty slot).
static func _load_team(save: SaveData, raw: Variant, warnings: Array[String]) -> void:
	if not raw is Array:
		warnings.append("the team is not a list")
		return
	for raw_id in raw:
		var beast_id := BeastSerializer.to_int(raw_id, 0)
		if beast_id == 0 and not (raw_id is int or raw_id is float):
			warnings.append("team entry %s is not an id" % [raw_id])
		elif beast_id != 0 and save.collection.find(beast_id) == null:
			warnings.append("team beast %d is not in the collection" % beast_id)
			beast_id = 0
		elif beast_id != 0 and save.team.has(beast_id):
			warnings.append("team beast %d is in the team twice" % beast_id)
			beast_id = 0
		save.team.append(beast_id)


## Saves from before the eggs have no list; that is fine.
static func _load_eggs(
	save: SaveData,
	raw_eggs: Variant,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
	rng: RandomNumberGenerator,
) -> void:
	if not raw_eggs is Array:
		warnings.append("the eggs are not a list")
		return
	for raw: Variant in raw_eggs:
		if not raw is Dictionary:
			warnings.append("an egg entry is not a dictionary and is dropped")
			continue
		var egg := EggSerializer.from_data(
			raw, species_by_id, stat_config, xp_config, warnings, rng
		)
		if egg != null:
			save.eggs.append(egg)
		else:
			save.unloaded_eggs.append(raw.duplicate(true))
