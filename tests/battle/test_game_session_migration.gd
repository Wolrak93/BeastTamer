extends GutTest
## Tests that GameSession writes an older save once after opening it (Breeding spec §8.2, Obtaining
## beasts spec §7.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OldSaves = preload("res://tests/helpers/old_saves.gd")

var _dir := ""
var _original_slots: SaveSlots


func before_each() -> void:
	_dir = Fx.temp_dir("migration")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	var save := Fx.save_of(["glutschwinge", "dornranke", "aschmotte"], [1, 2])
	GameSession.slots.store.write(1, OldSaves.as_version_1(SaveSerializer.to_data(save)))


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _stored_version() -> int:
	return int((GameSession.slots.store.read(1) as Dictionary)["schema_version"])


func test_looking_at_the_slot_does_not_write() -> void:
	assert_eq(GameSession.slots.get_info(1).state, SlotInfo.State.OK)
	assert_eq(_stored_version(), 1)


func test_continue_writes_the_new_version_with_the_drawn_values() -> void:
	assert_true(GameSession.continue_game(1))
	assert_eq(_stored_version(), SaveData.SCHEMA_VERSION)
	assert_false(GameSession.save_data.migrated)
	var reloaded := GameSession.slots.load_save(1)
	assert_false(reloaded.migrated)
	for beast in GameSession.save_data.collection.get_beasts():
		var copy := reloaded.collection.find(beast.id)
		assert_eq(copy.sex, beast.sex)
		for id in GeneGroups.appearance_groups():
			assert_eq(copy.genome.get_value(id), beast.genome.get_value(id))


func test_continue_writes_the_starting_goods_into_a_version_2_save() -> void:
	var save := Fx.save_of(["glutschwinge", "dornranke"], [1, 2])
	var old := OldSaves.as_version_2(SaveSerializer.to_data(save))
	GameSession.slots.store.write(1, old)
	assert_true(GameSession.continue_game(1))
	assert_eq(_stored_version(), SaveData.SCHEMA_VERSION)
	var reloaded := GameSession.slots.load_save(1)
	assert_false(reloaded.migrated)
	assert_eq(reloaded.inventory.count_of(&"cracked"), 3)
	assert_eq(reloaded.inventory.get_coins(), 0)
