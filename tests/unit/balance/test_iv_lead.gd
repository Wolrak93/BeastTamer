extends GutTest
## Tests for IvLead: the IV sum of a team and how often the team with more IVs wins (Individual
## beasts spec §9 item 8).

const Fx = preload("res://tests/helpers/fixtures.gd")


## A beast whose nine IVs are all [param iv] (a multiple of 4: four alleles of iv / 4 each).
func _beast_with_iv(iv: int) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	for stat in Stat.all():
		var genes: Array[Gene] = []
		for i in GeneGroups.STAT_GENES:
			genes.append(Gene.new(Allele.new(iv / 4.0), Allele.new()))
		beast.genome.set_group(GeneGroups.stat_group(stat), genes)
	return beast


func _team(beasts: Array) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastInstance in beasts:
		team.members.append(TeamMember.of_beast(beast))
	return team


func _setup(team_a: TeamSetup, team_b: TeamSetup) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign([team_a, team_b])
	return setup


func test_team_iv_sum_adds_every_iv_of_every_beast() -> void:
	var team := _team([_beast_with_iv(8), _beast_with_iv(20)])
	assert_eq(IvLead.team_iv_sum(team), 9 * 8 + 9 * 20)


func test_members_without_a_beast_add_nothing() -> void:
	var team := _team([_beast_with_iv(8)])
	team.members.append(TeamMember.of(Fx.species()))
	team.members.append(null)
	assert_eq(IvLead.team_iv_sum(team), 9 * 8)


func test_leader_is_the_team_with_more_ivs() -> void:
	var low := _team([_beast_with_iv(8)])
	var high := _team([_beast_with_iv(20)])
	assert_eq(IvLead.leader(_setup(high, low)), 0)
	assert_eq(IvLead.leader(_setup(low, high)), 1)


func test_no_leader_on_a_tie_or_without_beasts() -> void:
	assert_eq(IvLead.leader(_setup(_team([_beast_with_iv(8)]), _team([_beast_with_iv(8)]))), -1)
	var plain := TeamSetup.new()
	plain.members.append(TeamMember.of(Fx.species()))
	var other := TeamSetup.new()
	other.members.append(TeamMember.of(Fx.species()))
	assert_eq(IvLead.leader(_setup(plain, other)), -1)


func test_win_rate_counts_timeouts_as_not_won() -> void:
	var lead := IvLead.new()
	lead.record(0, 0)
	lead.record(1, 0)
	lead.record(1, 1)
	lead.record(0, BattleRules.ONGOING)
	assert_eq(lead.get_battles(), 4)
	assert_almost_eq(lead.get_win_rate(), 0.5, 0.001)


func test_report_line() -> void:
	var lead := IvLead.new()
	assert_eq(lead.report_line(), "", "no line without IV-lead battles")
	lead.record(0, 0)
	lead.record(1, 0)
	assert_eq(lead.report_line(), "IV lead: the team with more IVs won 1 of 2 (50.0 %)")
