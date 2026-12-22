class_name DefectLead
extends TeamLead
## The health lead of a balance run with individual genomes (Breeding spec §5): the team with fewer
## defective stat genes, and how often that team wins.


func _init() -> void:
	super("Health lead", "the team with fewer defective genes")


## The defective stat genes of all beasts of [param team]; placeholders and empty slots add 0.
static func team_defects(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member != null and member.beast != null:
			for count in member.beast.get_defects():
				total += count
	return total


## The index of the healthier team in [param setup] (two teams); -1 when both are equal.
static func leader(setup: BattleSetup) -> int:
	assert(setup.teams.size() == 2, "The health lead compares two teams")
	var first := team_defects(setup.teams[0])
	var second := team_defects(setup.teams[1])
	if first == second:
		return -1
	return 0 if first < second else 1
