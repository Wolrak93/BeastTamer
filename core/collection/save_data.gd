class_name SaveData
extends RefCounted
## The content of one save slot (Individual beasts spec §6.2): the collection, the last own team,
## the eggs (Breeding spec §7), the coins and seal stones, and the raw entries of beasts and eggs
## that could not be loaded, which are written back unchanged.

## Format version of new saves; SaveSerializer refuses newer ones.
const SCHEMA_VERSION := 3

## Unix time of the new game.
var created_at := 0
## Unix time of the last save.
var played_at := 0
var collection := Collection.new()
## The last own team: beast ids in slot order, 0 = empty slot.
var team: Array[int] = []
## Raw entries of beasts that could not be loaded (unknown species, bad or taken id).
var unloaded_beasts: Array[Dictionary] = []
## The eggs that have not hatched (Breeding spec §7), oldest first.
var eggs: Array[Egg] = []
## Raw entries of eggs whose child could not be loaded. They bind nobody.
var unloaded_eggs: Array[Dictionary] = []
## Coins and seal stones (Obtaining beasts spec §5).
var inventory := Inventory.new()
## Loaded from an older schema version and not written since. Not saved; GameSession writes such a
## save once after opening it, so its randomly drawn values are drawn only once.
var migrated := false


## The highest level in the collection; 0 when it is empty.
func get_highest_level() -> int:
	var highest := 0
	for beast in collection.get_beasts():
		highest = maxi(highest, beast.level)
	return highest


## Whether the beast with [param beast_id] is in the own team; never for 0 (an empty slot).
func is_in_team(beast_id: int) -> bool:
	return beast_id != 0 and team.has(beast_id)


## The ids of the parents of all eggs. They cannot breed or be released (Breeding spec §7).
func get_bound_ids() -> Array[int]:
	var ids: Array[int] = []
	for egg in eggs:
		ids.append_array(egg.get_parent_ids())
	return ids


## Whether the beast with [param beast_id] is a parent of an egg; never for 0 (unknown).
func is_bound(beast_id: int) -> bool:
	return beast_id != 0 and get_bound_ids().has(beast_id)


## Releases the beast with [param beast_id] (spec §8.4): false for a team member, a parent of an egg
## or an unknown id. Ids are never handed out again.
func release(beast_id: int) -> bool:
	if is_in_team(beast_id) or is_bound(beast_id):
		return false
	return collection.remove(beast_id)


## Binds the defeated wild [param beast] with one stone of the kind [param seal] (Obtaining beasts
## spec §4): the stone is used up and the beast joins the collection with a new id. False (nothing
## changes) without such a stone, when it is too weak, or for a beast that has an id already.
## "Sealed" in code, because [method is_bound] means a parent of an egg.
func seal_beast(beast: BeastInstance, seal: SealData) -> bool:
	if beast.id != 0 or not seal.can_bind(beast.level) or not inventory.use(seal):
		return false
	collection.add(beast)
	return true


## Hatches [param egg] at the Unix time [param now]: its child joins the collection with a new id
## and is returned. Null when the egg is not ready or not in this save.
func hatch(egg: Egg, now: int, config: GeneticsConfig) -> BeastInstance:
	if not eggs.has(egg) or not egg.is_ready(now, config):
		return null
	eggs.erase(egg)
	collection.add(egg.child)
	return egg.child


## Restarts eggs that were laid after [param now], because the system clock was set back, so none
## takes longer than one incubation from now. Returns whether any changed.
func sync_egg_clocks(now: int) -> bool:
	var changed := false
	for egg in eggs:
		if egg.laid_at > now:
			egg.laid_at = now
			changed = true
	return changed
