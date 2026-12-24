class_name SaveSlots
extends RefCounted
## Loads, creates, writes and deletes the saves of the slots (Individual beasts spec §6.3–§6.6):
## SaveStore for the files, SaveSerializer for the format, NewGame for new games.

var store: SaveStore
## Called with each load warning; push_warning by default. Tests replace it.
var warning_sink: Callable
var _species_by_id := {}
var _stat_config: StatConfig
var _xp_config: XpConfig
var _genetics: GeneticsConfig
var _economy: EconomyConfig


func _init(
	save_store: SaveStore,
	roster: Array[BeastSpeciesData],
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
	economy: EconomyConfig = null,
) -> void:
	store = save_store
	for species in roster:
		_species_by_id[species.id] = species
	_stat_config = stat_config
	_xp_config = xp_config
	_genetics = genetics
	_economy = economy
	warning_sink = _push_warning


## The state and summary of slot [param slot]. Quiet: load warnings are reported when the save is
## loaded to be played (see [method load_save]), not on every look at the slot.
func get_info(slot: int) -> SlotInfo:
	var info := SlotInfo.new()
	info.slot = slot
	if not store.has_save(slot):
		info.state = SlotInfo.State.EMPTY
		return info
	var ignored: Array[String] = []
	var save := _load(slot, ignored)
	if save == null:
		info.state = SlotInfo.State.CORRUPT
		return info
	info.state = SlotInfo.State.OK
	info.beast_count = save.collection.size()
	info.highest_level = save.get_highest_level()
	info.played_at = save.played_at
	return info


## The save in slot [param slot], or null when it is empty or corrupt. Load warnings go to
## [member warning_sink].
func load_save(slot: int) -> SaveData:
	if not store.has_save(slot):
		return null
	var warnings: Array[String] = []
	var save := _load(slot, warnings)
	for warning in warnings:
		warning_sink.call("Save slot %d: %s" % [slot, warning])
	return save


## A new game in slot [param slot] with [param starter] named [param nickname] (New game spec
## §3.3) and an own team of [param team_size] slots, written at once. Null when the slot holds a
## file (a save is never overwritten silently) or writing failed.
func create(
	slot: int,
	starter: BeastSpeciesData,
	nickname: String,
	team_size: int,
	now: int,
	rng: RandomNumberGenerator,
) -> SaveData:
	if store.has_save(slot):
		return null
	var save := NewGame.create_save(
		starter, nickname, team_size, now, rng, _stat_config, _xp_config, _genetics, _economy
	)
	return save if write(slot, save, now) == OK else null


## Writes [param save] to slot [param slot] with played_at = [param now].
func write(slot: int, save: SaveData, now: int) -> Error:
	save.played_at = now
	return store.write(slot, SaveSerializer.to_data(save))


func delete(slot: int) -> Error:
	return store.delete(slot)


## The save in slot [param slot] (which holds a file), or null; problems go to [param warnings].
func _load(slot: int, warnings: Array[String]) -> SaveData:
	var data: Variant = store.read(slot)
	if data == null:
		warnings.append("the file cannot be read or holds no JSON object")
		return null
	return SaveSerializer.from_data(
		data, _species_by_id, _stat_config, _xp_config, warnings, null, _economy
	)


func _push_warning(text: String) -> void:
	push_warning(text)
