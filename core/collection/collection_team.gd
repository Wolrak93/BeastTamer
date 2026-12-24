class_name CollectionTeam
extends RefCounted
## The own team between a save and the team select (Individual beasts spec §8.3): the save keeps
## beast ids in slot order (0 = empty slot), TeamSelection keeps members holding the beasts.


## The beasts of [param save]'s team for [param slot_count] slots, in slot order: null for an
## empty slot, an id not in the collection or a slot beyond the saved team.
static func beasts_of(save: SaveData, slot_count: int) -> Array:
	var beasts := []
	for slot in slot_count:
		var beast_id: int = save.team[slot] if slot < save.team.size() else 0
		beasts.append(save.collection.find(beast_id) if beast_id != 0 else null)
	return beasts


## The beasts of [param save]'s team without empty slots, in slot order.
static func present_beasts(save: SaveData) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for beast: BeastInstance in beasts_of(save, save.team.size()):
		if beast != null:
			beasts.append(beast)
	return beasts


## The beast ids of [param selection]'s own slots; 0 for a slot without a beast.
static func ids_of(selection: TeamSelection) -> Array[int]:
	var ids: Array[int] = []
	for slot in selection.get_slot_count(TeamSelection.OWN):
		var member := selection.get_member(TeamSelection.OWN, slot)
		ids.append(member.beast.id if member != null and member.beast != null else 0)
	return ids


## The rounded average level of the beasts in [param selection]'s own slots; 0 when none holds
## a beast. A fresh enemy starts at this level (spec §8.3).
static func average_level(selection: TeamSelection) -> int:
	var beasts: Array[BeastInstance] = []
	for slot in selection.get_slot_count(TeamSelection.OWN):
		var member := selection.get_member(TeamSelection.OWN, slot)
		if member != null and member.beast != null:
			beasts.append(member.beast)
	return average_level_of(beasts)


## The rounded average level of [param beasts]; 0 without beasts.
static func average_level_of(beasts: Array[BeastInstance]) -> int:
	var total := 0
	for beast in beasts:
		total += beast.level
	return roundi(float(total) / beasts.size()) if not beasts.is_empty() else 0
