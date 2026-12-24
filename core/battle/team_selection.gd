class_name TeamSelection
extends RefCounted
## What the team select screen edits (Cycle 2 spec §4): the player's team, the enemy team
## and its trainer, the selected slot, and the own beasts' loadouts. The own slots may hold
## collection beasts (Individual beasts spec §8.3). Built from a
## BattleSetup and turned back into one (GameSession.battle_setup), so returning from a
## battle shows the last selection again. Pure logic: the screen only shows it.

## Team indices of [method get_member] and [method select].
const OWN := 0
const ENEMY := 1

## The AI trainer leading the enemy team.
var trainer: TrainerProfile

## Per team (OWN, ENEMY): one TeamMember per slot; null = empty slot.
var _slots: Array = [[], []]
## Beast level per team (OWN, ENEMY), written into every member of the team; 0 = unset
## (only when from_setup got no default level).
var _levels: Array[int] = [0, 0]
var _selected_team := OWN
var _selected_slot := 0


## A selection showing [param setup]: its player team (team 0 when it has none) is the own
## team, the other one the enemy. Members are copied, so editing never changes
## [param setup]'s members; beasts they hold are shared, so loadout edits reach them. Own members
## get their loadout spelled out (empty = the default loadout); own random or dummy members
## become empty slots (only enemies can be those).
## With [param own_beasts] (BeastInstance or null per own slot, see CollectionTeam.beasts_of) the
## own slots hold these beasts instead of the setup's own members; the slot count stays the
## setup's. An empty beast loadout is spelled out in the beast itself (same meaning).
## [param fallback_trainer] leads the enemy when its team has no trainer.
## A team's level is the level of its first member that has one (> 0), else
## [param default_level] (StatConfig.default_level); every member of the team gets that level.
## Expects exactly 2 teams (own and enemy) with at least 1 slot each; fewer than 2 teams
## is a programming error and gives an empty selection.
static func from_setup(
	setup: BattleSetup,
	fallback_trainer: TrainerProfile,
	default_level: int = 0,
	own_beasts: Array = [],
) -> TeamSelection:
	var selection := TeamSelection.new()
	if setup.teams.size() < 2:
		push_error("TeamSelection.from_setup: needs 2 teams, got %d" % setup.teams.size())
		return selection
	var own := maxi(setup.get_player_team(), 0)
	var enemy := 1 if own == 0 else 0
	var own_slots := []
	for slot in setup.teams[own].members.size():
		if own_beasts.is_empty():
			own_slots.append(_own_copy(setup.teams[own].members[slot]))
		else:
			var instance: BeastInstance = own_beasts[slot] if slot < own_beasts.size() else null
			own_slots.append(_beast_member(instance))
	var enemy_slots := []
	for member in setup.teams[enemy].members:
		enemy_slots.append(_copy(member))
	selection._slots = [own_slots, enemy_slots]
	selection._levels = [
		_team_level(setup.teams[own], default_level),
		_team_level(setup.teams[enemy], default_level),
	]
	for team in [OWN, ENEMY]:
		selection._apply_level(team)
	var leader := setup.teams[enemy].trainer
	selection.trainer = leader if leader != null else fallback_trainer
	return selection


func get_slot_count(team: int) -> int:
	return _slots[team].size()


## The member in [param slot] of [param team]; null = empty slot.
func get_member(team: int, slot: int) -> TeamMember:
	return _slots[team][slot]


## Beast level of [param team].
func get_level(team: int) -> int:
	return _levels[team]


## Sets the beast level of [param team] (1–256): every member now, and members placed later.
func set_level(team: int, level: int) -> void:
	assert(level >= StatFormula.MIN_LEVEL and level <= StatFormula.MAX_LEVEL, "level 1-256")
	_levels[team] = level
	_apply_level(team)


func select(team: int, slot: int) -> void:
	_selected_team = team
	_selected_slot = slot


## Empties [param slot] of [param team] and selects it.
func clear_slot(team: int, slot: int) -> void:
	_slots[team][slot] = null
	select(team, slot)


func get_selected_team() -> int:
	return _selected_team


func get_selected_slot() -> int:
	return _selected_slot


func get_selected_member() -> TeamMember:
	return get_member(_selected_team, _selected_slot)


## Whether another slot of the selected slot's team already holds [param species] (greyed out
## in the roster) or, with [param instance], that very beast (greyed out in the beast list):
## beasts are told apart by object, so two beasts of one species may share a team, and
## [param species] is not looked at then. Random members and dummies never count.
func is_used(species: BeastSpeciesData, instance: BeastInstance = null) -> bool:
	var team: Array = _slots[_selected_team]
	for slot in team.size():
		var member: TeamMember = team[slot]
		if slot == _selected_slot or member == null or member.random:
			continue
		if instance != null:
			if member.beast == instance:
				return true
		elif member.beast == null and not member.species.training_dummy:
			if member.species.id == species.id:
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
		member.loadout = _default_loadout(species)
	_place(member)
	return true


## Puts the collection beast [param instance] into the selected own slot (its loadout spelled
## out) and selects the next empty slot. False (nothing changes) for an enemy slot or a beast
## already in another own slot.
func put_beast(instance: BeastInstance) -> bool:
	if _selected_team != OWN or is_used(instance.species, instance):
		return false
	_place(_beast_member(instance))
	return true


## Puts a random member into the selected enemy slot; false for an own slot.
func put_random() -> bool:
	if _selected_team != ENEMY:
		return false
	_place(TeamMember.random_pick())
	return true


## Puts the training dummy [param dummy] of [param dummy_type] into the selected enemy slot;
## false for an own slot or a missing type.
func put_dummy(dummy: BeastSpeciesData, dummy_type: CreatureTypeData) -> bool:
	if _selected_team != ENEMY or not dummy.training_dummy or dummy_type == null:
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


## Equips [param ability] on the selected own beast (a collection beast's own loadout) as its
## last slot, or unequips it if it is equipped. False (nothing changes) for enemies, a full
## loadout (BeastSpeciesData.MAX_SPECIALS) or an ability outside the beast's pool.
func toggle_ability(ability: AbilityData) -> bool:
	var member := _selected_own_beast()
	if member == null:
		return false
	var loadout := member.get_chosen_loadout()
	if loadout.has(ability):
		loadout.erase(ability)
		return true
	var full := loadout.size() >= BeastSpeciesData.MAX_SPECIALS
	if full or not member.species.ability_pool.has(ability):
		return false
	loadout.append(ability)
	return true


## Gives the selected own beast its default loadout again; does nothing for enemies.
func reset_loadout() -> void:
	var member := _selected_own_beast()
	if member != null:
		member.get_chosen_loadout().assign(_default_loadout(member.species))


## Why FIGHT is not possible yet, or "" when it is: at least one beast per side (New game spec
## §7.1), every own beast with 4 abilities (or its whole pool when that is smaller), and the
## enemy all training dummies or none (user decision 2026-12-19).
func get_fight_problem() -> String:
	var own := _filled(OWN)
	var enemies := _filled(ENEMY)
	if own.is_empty():
		return "Your team needs a beast"
	if enemies.is_empty():
		return "The enemy needs a beast"
	for member: TeamMember in own:
		var needed := member.species.get_loadout_size()
		if member.get_chosen_loadout().size() != needed:
			return "%s needs %d abilities" % [member.get_display_name(), needed]
	var dummies: int = enemies.filter(_is_dummy).size()
	if dummies > 0 and dummies < enemies.size():
		return "Training dummies: make every enemy a dummy"
	if trainer == null:
		return "Pick a trainer for the enemy"
	return ""


## The battle this selection describes: team 0 = the player's team (no trainer), team 1 =
## the enemy led by [member trainer]. Members are copied, so later slot and level edits stay
## out of it; collection beasts are shared, not copied (later loadout edits reach them), and
## every other member fights as a throw-away individual beast (BattleSetup.individual_beasts).
func to_battle_setup() -> BattleSetup:
	var own := TeamSetup.new()
	var enemy := TeamSetup.new()
	for member: TeamMember in _slots[OWN]:
		own.members.append(_copy(member))
	for member: TeamMember in _slots[ENEMY]:
		enemy.members.append(_copy(member))
	enemy.trainer = trainer
	var setup := BattleSetup.new()
	setup.individual_beasts = true
	setup.teams.assign([own, enemy])
	return setup


func _place(member: TeamMember) -> void:
	if member.beast == null:
		member.level = _levels[_selected_team]
	_slots[_selected_team][_selected_slot] = member
	_select_next_empty()


func _filled(team: int) -> Array:
	return _slots[team].filter(func(member: TeamMember) -> bool: return member != null)


## The selected member if it is an own beast (not empty, not random); else null.
func _selected_own_beast() -> TeamMember:
	var member := get_selected_member()
	if _selected_team != OWN or member == null or member.random:
		return null
	return member


## Writes the team level into its members; a member holding a beast fights at the beast's level.
func _apply_level(team: int) -> void:
	for member: TeamMember in _slots[team]:
		if member != null and member.beast == null:
			member.level = _levels[team]


## The level of the first member of [param team] that has one; else [param default_level].
static func _team_level(team: TeamSetup, default_level: int) -> int:
	for member in team.members:
		if member != null and member.level > 0:
			return member.level
	return default_level


static func _is_dummy(member: TeamMember) -> bool:
	return member != null and not member.random and member.species.training_dummy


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
	copy.level = member.level
	copy.beast = member.beast
	return copy


static func _own_copy(member: TeamMember) -> TeamMember:
	if member == null or member.random or member.species.training_dummy:
		return null
	var copy := _copy(member)
	if copy.loadout.is_empty():
		copy.loadout = _default_loadout(member.species)
	return copy


## A member holding [param instance], its empty loadout spelled out like a placed species'
## (see [method _default_loadout]); null for null.
static func _beast_member(instance: BeastInstance) -> TeamMember:
	if instance == null:
		return null
	if instance.loadout.is_empty():
		instance.loadout.assign(_default_loadout(instance.species))
	return TeamMember.of_beast(instance)


## The spelled-out default loadout of [param species]: a copy of its specials, or empty
## (= the default) when its pool is empty, because loadouts must come from the pool.
static func _default_loadout(species: BeastSpeciesData) -> Array[AbilityData]:
	var loadout: Array[AbilityData] = []
	if not species.ability_pool.is_empty():
		loadout.assign(species.specials)
	return loadout
