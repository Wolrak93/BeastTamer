class_name TeamSelection
extends RefCounted
## What the team select screen edits (Cycle 2 spec §4): the player's team, the enemy team
## and its trainer, the selected slot, and the own beasts' loadouts. Built from a
## BattleSetup and turned back into one (GameSession.battle_setup), so returning from a
## battle shows the last selection again. Pure logic: the screen only shows it.

## Team indices of [method get_member] and [method select].
const OWN := 0
const ENEMY := 1

## The AI trainer leading the enemy team.
var trainer: TrainerProfile

## Per team (OWN, ENEMY): one TeamMember per slot; null = empty slot.
var _slots: Array = [[], []]
var _selected_team := OWN
var _selected_slot := 0


## A selection showing [param setup]: its player team (team 0 when it has none) is the own
## team, the other one the enemy. Members are copied, so editing never changes
## [param setup]. Own members get their loadout spelled out (empty = the default loadout);
## own random or dummy members become empty slots (only enemies can be those).
## [param fallback_trainer] leads the enemy when its team has no trainer.
static func from_setup(setup: BattleSetup, fallback_trainer: TrainerProfile) -> TeamSelection:
	var selection := TeamSelection.new()
	var own := maxi(setup.get_player_team(), 0)
	var enemy := 1 if own == 0 else 0
	var own_slots := []
	for member in setup.teams[own].members:
		own_slots.append(_own_copy(member))
	var enemy_slots := []
	for member in setup.teams[enemy].members:
		enemy_slots.append(_copy(member))
	selection._slots = [own_slots, enemy_slots]
	var leader := setup.teams[enemy].trainer
	selection.trainer = leader if leader != null else fallback_trainer
	return selection


func get_slot_count(team: int) -> int:
	return _slots[team].size()


## The member in [param slot] of [param team]; null = empty slot.
func get_member(team: int, slot: int) -> TeamMember:
	return _slots[team][slot]


func select(team: int, slot: int) -> void:
	_selected_team = team
	_selected_slot = slot


func get_selected_team() -> int:
	return _selected_team


func get_selected_slot() -> int:
	return _selected_slot


func get_selected_member() -> TeamMember:
	return get_member(_selected_team, _selected_slot)


## Whether another slot of the selected slot's team already holds [param species]
## (greyed out in the roster). Random members and dummies never count.
func is_used(species: BeastSpeciesData) -> bool:
	var team: Array = _slots[_selected_team]
	for slot in team.size():
		var member: TeamMember = team[slot]
		if slot == _selected_slot or member == null or member.random:
			continue
		if not member.species.training_dummy and member.species.id == species.id:
			return true
	return false


## Puts [param species] into the selected slot and selects the next empty slot. Own beasts
## start with their default loadout, enemies keep it. False (nothing changes) for a
## species already in that team or a training dummy (see [method put_dummy]).
func put_species(species: BeastSpeciesData) -> bool:
	if species.training_dummy or is_used(species):
		return false
	var member := TeamMember.of(species)
	if _selected_team == OWN:
		member.loadout = species.specials.duplicate()
	_place(member)
	return true


## Puts a random member into the selected enemy slot; false for an own slot.
func put_random() -> bool:
	if _selected_team != ENEMY:
		return false
	_place(TeamMember.random_pick())
	return true


## Puts the training dummy [param dummy] of [param dummy_type] into the selected enemy slot;
## false for an own slot.
func put_dummy(dummy: BeastSpeciesData, dummy_type: CreatureTypeData) -> bool:
	if _selected_team != ENEMY or not dummy.training_dummy:
		return false
	var member := TeamMember.of(dummy)
	member.dummy_type = dummy_type
	_place(member)
	return true


## Sets the creature type of the dummy in enemy [param slot]; ignored for other members.
func set_dummy_type(slot: int, dummy_type: CreatureTypeData) -> void:
	var member := get_member(ENEMY, slot)
	if member != null and not member.random and member.species.training_dummy:
		member.dummy_type = dummy_type


func _place(member: TeamMember) -> void:
	_slots[_selected_team][_selected_slot] = member
	_select_next_empty()


## Selects the first empty slot after the selected one (own slots, then enemy slots,
## wrapping around); keeps the selection when every slot is filled.
func _select_next_empty() -> void:
	var order := []
	for team in [OWN, ENEMY]:
		for slot in _slots[team].size():
			order.append([team, slot])
	var start: int = _selected_slot + (_slots[OWN].size() if _selected_team == ENEMY else 0)
	for step in range(1, order.size()):
		var pair: Array = order[(start + step) % order.size()]
		if _slots[pair[0]][pair[1]] == null:
			select(pair[0], pair[1])
			return


static func _copy(member: TeamMember) -> TeamMember:
	if member == null:
		return null
	var copy := TeamMember.new()
	copy.species = member.species
	copy.loadout = member.loadout.duplicate()
	copy.random = member.random
	copy.dummy_type = member.dummy_type
	return copy


static func _own_copy(member: TeamMember) -> TeamMember:
	if member == null or member.random or member.species.training_dummy:
		return null
	var copy := _copy(member)
	if copy.loadout.is_empty():
		copy.loadout = member.species.specials.duplicate()
	return copy
