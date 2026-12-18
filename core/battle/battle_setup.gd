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


## One Array of BeastSpeciesData per team, as BattleManager.setup takes it.
func get_lineups() -> Array:
	var lineups := []
	for team in teams:
		lineups.append(team.members.map(func(m: TeamMember) -> BeastSpeciesData: return m.species))
	return lineups
