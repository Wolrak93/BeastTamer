class_name BattleSetup
extends Resource
## Who fights in a battle (team index = team id) and who commands each team.
## Lives in data/battles/. Checked by DataValidator.validate_battle_setup.

@export var teams: Array[TeamSetup] = []


## The team without a trainer (commanded by the player), or -1 for AI vs AI.
func get_player_team() -> int:
	for i in teams.size():
		if teams[i].trainer == null:
			return i
	return -1


## One Array of BeastSpeciesData per team, as BattleManager.setup takes it. Every entry is a
## battle copy of the member's species whose specials are the member's loadout.
func get_lineups() -> Array:
	var lineups := []
	for team in teams:
		var lineup := []
		for member in team.members:
			lineup.append(_battle_copy(member.species, member.get_loadout()))
		lineups.append(lineup)
	return lineups


## A copy of [param beast] for one battle; the species resource itself stays untouched.
static func _battle_copy(beast: BeastSpeciesData, loadout: Array[AbilityData]) -> BeastSpeciesData:
	var copy: BeastSpeciesData = beast.duplicate()
	copy.specials = loadout.duplicate()
	return copy
