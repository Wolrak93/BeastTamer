class_name IvLead
extends TeamLead
## The IV lead of a balance run with individual genomes (Individual beasts spec §9 item 8): the team
## whose beasts have the higher IV sum, and how often that team wins.


func _init() -> void:
	super("IV lead", "the team with more IVs")


## The sum of all nine IVs of every member of [param team] that holds a beast; members without
## a beast (placeholders) and empty slots add 0.
static func team_iv_sum(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member != null and member.beast != null:
			total += BreedingLine.iv_sum(member.beast.genome)
	return total


## The index of the team with the higher IV sum in [param setup] (two teams); -1 on a tie, which
## includes setups without beasts.
static func leader(setup: BattleSetup) -> int:
	assert(setup.teams.size() == 2, "The IV lead compares two teams")
	var first := team_iv_sum(setup.teams[0])
	var second := team_iv_sum(setup.teams[1])
	if first == second:
		return -1
	return 0 if first > second else 1
