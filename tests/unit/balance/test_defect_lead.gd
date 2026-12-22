extends GutTest
## Tests for DefectLead (the healthier team) and for the counting in TeamLead.

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")


## A team of one beast with [param defects] defective Strength genes.
func _team(defects: int) -> TeamSetup:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	beast.genome = Genome.random(RandomNumberGenerator.new())
	Genes.make_defective(beast, Stat.Type.STRENGTH, defects)
	var team := TeamSetup.new()
	team.members.append(TeamMember.of_beast(beast))
	return team


func _setup(team_a: TeamSetup, team_b: TeamSetup) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign([team_a, team_b])
	return setup


func test_the_team_with_fewer_defective_genes_leads() -> void:
	assert_eq(DefectLead.leader(_setup(_team(0), _team(2))), 0)
	assert_eq(DefectLead.leader(_setup(_team(3), _team(2))), 1)


func test_no_leader_when_equal_or_without_beasts() -> void:
	assert_eq(DefectLead.leader(_setup(_team(2), _team(2))), -1)
	var plain := TeamSetup.new()
	plain.members.append(TeamMember.of(Fx.species()))
	plain.members.append(null)
	assert_eq(DefectLead.leader(_setup(plain, _team(0))), -1)


func test_battles_without_a_leader_do_not_count() -> void:
	var lead := TeamLead.new("Lead", "the team ahead")
	lead.record(-1, 0)
	assert_eq(lead.get_battles(), 0)
	assert_eq(lead.report_line(), "")


func test_report_line_names_the_lead() -> void:
	var lead := DefectLead.new()
	lead.record(0, 0)
	assert_eq(
		lead.report_line(), "Health lead: the team with fewer defective genes won 1 of 1 (100.0 %)"
	)
