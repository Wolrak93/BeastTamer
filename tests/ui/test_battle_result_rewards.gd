extends GutTest
## Tests for the XP rows of the battle result panel (Individual beasts spec §7.2).

const GLUT := preload("res://data/species/glutschwinge.tres")

var _panel: BattleResultPanel
var _xp := XpConfig.new()


func before_each() -> void:
	_panel = BattleResultPanel.new()
	add_child_autofree(_panel)


func _beast(level: int, nickname: String) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = level
	var beast := BeastInstance.create(GLUT, level, rng, StatConfig.new(), _xp)
	beast.nickname = nickname
	return beast


func test_no_rewards_shown_by_default() -> void:
	_panel.show_result(0, 0, 30.0)
	assert_eq(_panel.get_reward_text(), "")
	assert_eq(_panel.get_xp_bars().size(), 0)


func test_one_row_per_beast_with_xp_bar_and_level_up() -> void:
	var ember := _beast(5, "Ember")
	var ash := _beast(30, "Ash")
	var results: Array[LevelUpResult] = []
	results.append(Progression.award(ember, 600, StatConfig.new(), _xp))
	results.append(Progression.award(ash, 10, StatConfig.new(), _xp))
	_panel.show_result(0, 0, 30.0)
	_panel.show_rewards([ember, ash] as Array[BeastInstance], results, _xp)
	var text := _panel.get_reward_text()
	assert_string_contains(text, "Ember  +600 XP")
	assert_string_contains(text, results[0].get_summary())
	assert_string_contains(text, "Ash  +10 XP")
	var bars := _panel.get_xp_bars()
	assert_eq(bars.size(), 2)
	assert_almost_eq(bars[0].value, XpRules.level_progress(ember.xp, ember.level, _xp), 0.0001)


func test_showing_rewards_again_replaces_the_rows() -> void:
	var ember := _beast(5, "Ember")
	var result := Progression.award(ember, 5, StatConfig.new(), _xp)
	var beasts: Array[BeastInstance] = [ember]
	var results: Array[LevelUpResult] = [result]
	_panel.show_rewards(beasts, results, _xp)
	_panel.show_rewards(beasts, results, _xp)
	assert_eq(_panel.get_xp_bars().size(), 1)
	await wait_process_frames(1)  # Lets the replaced row be freed.


func test_the_hud_passes_the_rewards_on() -> void:
	var hud := BattleHud.new()
	add_child_autofree(hud)
	hud.setup([])
	var ember := _beast(5, "Ember")
	var results: Array[LevelUpResult] = [Progression.award(ember, 5, StatConfig.new(), _xp)]
	hud.show_rewards([ember] as Array[BeastInstance], results, _xp)
	assert_string_contains(hud.get_result_panel().get_reward_text(), "Ember  +5 XP")


func test_coins_have_their_own_line() -> void:
	var ember := _beast(5, "Ember")
	var results: Array[LevelUpResult] = [Progression.award(ember, 5, StatConfig.new(), _xp)]
	_panel.show_rewards([ember] as Array[BeastInstance], results, _xp, 100)
	assert_string_contains(_panel.get_reward_text(), "+100 coins")
	_panel.show_rewards([ember] as Array[BeastInstance], results, _xp)
	assert_false(_panel.get_reward_text().contains("coins"), "no line without coins")
	await wait_process_frames(1)  # Lets the replaced rows be freed.
