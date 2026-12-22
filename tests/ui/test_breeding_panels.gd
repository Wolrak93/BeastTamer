extends GutTest
## Tests for BeastSummary, PairPanel, EggPanel and HatchedDialog (Breeding spec §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")

var _config: StatConfig
var _save: SaveData
var _dragon: BeastInstance
var _fish: BeastInstance


func before_each() -> void:
	_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_save = Fx.save_of(["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher"], [1, 0])
	_dragon = _save.collection.find(1)
	_fish = _save.collection.find(2)
	_dragon.sex = Sex.Type.MALE
	_fish.sex = Sex.Type.FEMALE


func _pair_panel() -> PairPanel:
	var panel := PairPanel.new()
	panel.setup(_config)
	add_child_autofree(panel)
	return panel


func _pair(first_id: int, second_id: int) -> BreedingPair:
	var pair := BreedingPair.new()
	for id: int in [first_id, second_id]:
		if id != 0:
			pair.toggle(_save.collection.find(id))
	return pair


func _egg(mother: BeastInstance, father: BeastInstance, laid_at: int) -> Egg:
	var child := BeastInstance.new()
	child.species = mother.species
	Kinship.set_parents(child, mother, father)
	return Egg.new(child, laid_at)


func test_a_summary_shows_the_beast() -> void:
	var summary := BeastSummary.new()
	summary.setup(_config)
	add_child_autofree(summary)
	_fish.nickname = "Flosse"
	Genes.make_defective(_fish, Stat.Type.SPEED, 1)
	summary.show_beast(_fish, "Mother")
	assert_eq(summary.get_role(), "Mother")
	assert_eq(summary.get_title(), "Flosse")
	for part: String in ["Gezeitenschlund", "Female", "Level 5", "Size"]:
		assert_string_contains(summary.get_info(), part)
	for stat in Stat.all():
		assert_eq(summary.get_iv_text(stat), str(_fish.get_ivs()[stat]))
	assert_eq(summary.get_ailment_text(), "Lame Leg: Speed −10 %")
	assert_not_null(summary.get_portrait())
	summary.show_hint("Pick a beast")
	assert_eq(summary.get_title(), "Pick a beast")
	assert_eq(summary.get_info(), "")
	assert_eq(summary.get_ailment_text(), "")
	assert_null(summary.get_portrait())


func test_an_incomplete_pair_cannot_breed() -> void:
	var panel := _pair_panel()
	for pair: BreedingPair in [_pair(0, 0), _pair(1, 0)]:
		panel.show_pair(pair)
		assert_true(panel.get_breed_button().disabled)
		assert_false(panel.get_swap_button().visible)
		assert_eq(panel.get_child_text(), "")
		assert_eq(panel.get_warning(), "")
	assert_eq(panel.get_summary(0).get_title(), "Glutschwinge")


func test_a_pair_shows_roles_and_child() -> void:
	var panel := _pair_panel()
	panel.show_pair(_pair(1, 2))
	assert_eq(panel.get_summary(0).get_role(), "Mother")
	assert_eq(panel.get_summary(0).get_title(), "Gezeitenschlund")
	assert_eq(panel.get_summary(1).get_role(), "Father")
	assert_eq(panel.get_child_text(), "Child: Gezeitenschlund")
	assert_eq(panel.get_warning(), "")
	assert_false(panel.get_breed_button().disabled)
	assert_false(panel.get_swap_button().visible)
	watch_signals(panel)
	panel.get_breed_button().pressed.emit()
	assert_signal_emitted(panel, "breed_requested")


func test_relatives_cause_a_warning() -> void:
	_fish.father_id = 1
	var panel := _pair_panel()
	panel.show_pair(_pair(1, 2))
	assert_eq(panel.get_warning(), "Closely related: higher risk of ailments")
	assert_false(panel.get_breed_button().disabled, "a warning only")


func test_two_genderless_beasts_offer_swap() -> void:
	var panel := _pair_panel()
	panel.show_pair(_pair(3, 4))
	assert_true(panel.get_swap_button().visible)
	watch_signals(panel)
	panel.get_swap_button().pressed.emit()
	assert_signal_emitted(panel, "swap_requested")


func test_time_format() -> void:
	assert_eq(EggPanel.format_time(3600), "1:00:00")
	assert_eq(EggPanel.format_time(3599), "59:59")
	assert_eq(EggPanel.format_time(61), "1:01")
	assert_eq(EggPanel.format_time(5), "0:05")


func test_eggs_count_down_and_hatch() -> void:
	var panel := EggPanel.new()
	panel.setup(GeneticsConfig.new())
	add_child_autofree(panel)
	var eggs: Array[Egg] = []
	panel.show_eggs(eggs, _save.collection, 0)
	assert_true(panel.is_empty_note_visible())
	eggs.append(_egg(_fish, _dragon, 1000))
	eggs.append(_egg(_save.collection.find(3), _save.collection.find(4), 2000))
	panel.show_eggs(eggs, _save.collection, 2000)
	assert_false(panel.is_empty_note_visible())
	assert_eq(panel.get_title(0), "Gezeitenschlund egg")
	assert_eq(panel.get_parents_text(0), "Gezeitenschlund × Glutschwinge")
	assert_eq(panel.get_time_text(0), "43:20")
	assert_false(panel.get_hatch_button(0).visible)
	panel.update_time(4600)
	assert_eq(panel.get_time_text(0), "Ready to hatch")
	assert_true(panel.get_hatch_button(0).visible)
	assert_false(panel.get_hatch_button(1).visible)
	watch_signals(panel)
	panel.get_hatch_button(0).pressed.emit()
	assert_signal_emitted_with_parameters(panel, "hatch_requested", [eggs[0]])


func test_the_dialog_presents_the_new_beast() -> void:
	var dialog := HatchedDialog.new()
	dialog.setup(_config)
	add_child_autofree(dialog)
	assert_false(dialog.visible)
	dialog.present(_fish)
	assert_true(dialog.visible)
	assert_eq(dialog.get_summary().get_title(), "Gezeitenschlund")
	dialog.get_close_button().pressed.emit()
	assert_false(dialog.visible)
	assert_null(dialog.get_summary().get_portrait(), "stops rendering")
