class_name BattleRules
extends RefCounted
## Win condition (design spec §5.2): a battle is over when at most one team has living
## beasts. Works for any number of teams and team sizes. Training dummies are ignored; a
## battle against a team of only dummies is a practice battle and never ends (Cycle 2 spec §7).

## [method winner] result while two or more teams still fight.
const ONGOING := -1
## [method winner] result when the last beasts of all teams went down together.
const DRAW := -2


## The winning team id, [constant ONGOING] or [constant DRAW]. [param beasts]: BeastStates
## of all teams. Always [constant ONGOING] in a practice battle.
static func winner(beasts: Array) -> int:
	if is_practice(beasts):
		return ONGOING
	var living_teams := {}
	for beast: BeastState in beasts:
		if beast.is_alive() and not beast.species.training_dummy:
			living_teams[beast.team] = true
	if living_teams.size() > 1:
		return ONGOING
	if living_teams.is_empty():
		return DRAW
	return living_teams.keys()[0]


## Whether some team consists only of training dummies (a practice battle).
static func is_practice(beasts: Array) -> bool:
	var real_teams := {}
	var teams := {}
	for beast: BeastState in beasts:
		teams[beast.team] = true
		if not beast.species.training_dummy:
			real_teams[beast.team] = true
	return real_teams.size() < teams.size()
