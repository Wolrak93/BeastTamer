extends GutTest
## Tests for BeastDetailPanel, the collection screen's beast details (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")

var _save: SaveData
var _beast: BeastInstance
var _config: StatConfig
var _xp_config: XpConfig
var _panel: BeastDetailPanel


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "felsbrecher"], [1, 0])
	_beast = _save.collection.find(2)
	_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_panel = BeastDetailPanel.new()
	_panel.setup(_config, _xp_config)
	add_child_autofree(_panel)


func test_shows_name_species_types_and_level() -> void:
	_beast.nickname = "Brocken"
	_panel.show_beast(_beast, false)
	assert_eq(_panel.get_name_edit().text, "Brocken")
	assert_eq(_panel.get_name_edit().placeholder_text, "Felsbrecher")
	assert_eq(_panel.get_name_edit().max_length, NicknameRules.MAX_LENGTH)
	assert_string_contains(_panel.get_species_text(), "Felsbrecher")
	assert_string_contains(
		_panel.get_species_text(), RosterTile.type_names(_beast.species.creature_types)
	)
	assert_eq(_panel.get_level_text(), "Level 5")


func test_the_xp_bar_shows_the_progress_in_the_level() -> void:
	_beast.xp += 10
	_panel.show_beast(_beast, false)
	var expected := XpRules.level_progress(_beast.xp, _beast.level, _xp_config)
	assert_almost_eq(_panel.get_xp_bar().value, expected, 0.001)


func test_the_stat_table_shows_value_iv_and_training() -> void:
	_panel.show_beast(_beast, false)
	var stats := StatBlock.compute(
		_beast.species, _beast.level, _config, _beast.get_ivs(), _beast.training
	)
	for stat in Stat.all():
		var row := _panel.get_stat_row(stat)
		assert_eq(row[0], str(stats.get_value(stat)), "value of %s" % Stat.display_name(stat))
		assert_eq(row[1], str(_beast.get_ivs()[stat]))
		assert_eq(row[2], str(_beast.training[stat]))


func test_focus_picker_and_banked_points() -> void:
	_beast.training[Stat.Type.SPEED] = _config.training_max
	_beast.banked_points = 2
	_panel.show_beast(_beast, false)
	assert_eq(_panel.get_focus_picker().selected, _beast.focus)
	assert_eq(_panel.get_focus_picker().get_item_text(Stat.Type.SPEED), "Speed (full)")
	assert_eq(_panel.get_focus_picker().get_item_text(Stat.Type.HP), "HP")
	assert_eq(_panel.get_banked_text(), "Banked points: 2")


func test_picking_a_focus_emits_it() -> void:
	_panel.show_beast(_beast, false)
	watch_signals(_panel)
	_panel.get_focus_picker().item_selected.emit(Stat.Type.REFLEX)
	assert_signal_emitted_with_parameters(_panel, "focus_changed", [Stat.Type.REFLEX])


func test_enter_and_focus_loss_emit_the_name() -> void:
	_panel.show_beast(_beast, false)
	watch_signals(_panel)
	_panel.get_name_edit().text = "Brocken"
	_panel.get_name_edit().text_submitted.emit("Brocken")
	assert_signal_emitted_with_parameters(_panel, "name_confirmed", [_beast, "Brocken"])
	_panel.get_name_edit().focus_exited.emit()
	assert_signal_emit_count(_panel, "name_confirmed", 2)


func test_release_is_blocked_for_team_members() -> void:
	_panel.show_beast(_save.collection.find(1), true)
	assert_true(_panel.get_release_button().disabled)
	assert_eq(_panel.get_release_note(), "In your team")
	_panel.show_beast(_beast, false)
	assert_false(_panel.get_release_button().disabled)
	assert_eq(_panel.get_release_note(), "")
	watch_signals(_panel)
	_panel.get_release_button().pressed.emit()
	assert_signal_emitted(_panel, "release_requested")


func test_release_is_blocked_for_parents_of_an_egg() -> void:
	_panel.show_beast(_beast, false, true)
	assert_true(_panel.get_release_button().disabled)
	assert_eq(_panel.get_release_note(), "Has an egg")
	_panel.show_beast(_beast, true, true)
	assert_eq(_panel.get_release_note(), "In your team · Has an egg")


func test_clear_hides_the_details() -> void:
	_panel.show_beast(_beast, false)
	_panel.clear()
	assert_null(_panel.get_beast())
	assert_false(_panel.is_details_visible())


func test_switching_beasts_confirms_the_typed_name_first() -> void:
	_panel.show_beast(_beast, false)
	_panel.get_name_edit().grab_focus()
	await wait_process_frames(1)
	_panel.get_name_edit().text = "Brocken"
	watch_signals(_panel)
	_panel.show_beast(_save.collection.find(1), true)
	assert_signal_emitted_with_parameters(_panel, "name_confirmed", [_beast, "Brocken"])
	assert_eq(_panel.get_name_edit().text, "")


func test_show_beast_does_not_emit_focus_changed() -> void:
	watch_signals(_panel)
	_panel.show_beast(_beast, false)
	assert_signal_not_emitted(_panel, "focus_changed")


func test_shows_the_sex() -> void:
	_panel.show_beast(_beast, false)
	assert_string_ends_with(_panel.get_species_text(), "Genderless")
	var dragon := _save.collection.find(1)
	dragon.sex = Sex.Type.FEMALE
	_panel.show_beast(dragon, false)
	assert_string_ends_with(_panel.get_species_text(), "Female")


func test_an_ailment_is_named_and_marked() -> void:
	Genes.make_defective(_beast, Stat.Type.AGILITY, 2)
	_panel.show_beast(_beast, false)
	assert_eq(_panel.get_ailment_text(), "Stiff Joints: Agility −20 %")
	assert_true(_panel.is_stat_marked(Stat.Type.AGILITY))
	assert_false(_panel.is_stat_marked(Stat.Type.HP))
	var stats := StatBlock.compute(
		_beast.species,
		_beast.level,
		_config,
		_beast.get_ivs(),
		_beast.training,
		_beast.get_defects()
	)
	assert_eq(_panel.get_stat_row(Stat.Type.AGILITY)[0], str(stats.get_value(Stat.Type.AGILITY)))


func test_a_healthy_beast_shows_no_ailment() -> void:
	Genes.make_defective(_beast, Stat.Type.AGILITY, 1)
	_panel.show_beast(_beast, false)
	_panel.show_beast(_save.collection.find(1), false)
	assert_eq(_panel.get_ailment_text(), "")
	assert_false(_panel.is_stat_marked(Stat.Type.AGILITY))
