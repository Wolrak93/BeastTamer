class_name BattleRules
extends RefCounted
## Win condition (design spec §5.2): a battle is over when at most one team has living
## beasts. Works for any number of teams and team sizes.

## [method winner] result while two or more teams still fight.
const ONGOING := -1
## [method winner] result when the last beasts of all teams went down together.
const DRAW := -2


## The winning team id, [constant ONGOING] or [constant DRAW]. [param beasts]: BeastStates
## of all teams.
static func winner(beasts: Array) -> int:
	var living_teams := {}
	for beast: BeastState in beasts:
		if beast.is_alive():
			living_teams[beast.team] = true
	if living_teams.size() > 1:
		return ONGOING
	if living_teams.is_empty():
		return DRAW
	return living_teams.keys()[0]
