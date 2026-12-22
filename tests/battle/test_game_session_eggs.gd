extends GutTest
## Tests that GameSession corrects eggs laid in the future when it opens a save (Breeding spec §7).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _original_slots: SaveSlots


func before_each() -> void:
	_dir = Fx.temp_dir("eggs")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _write_save_with_egg(laid_at: int) -> void:
	var save := Fx.save_of(["funkenwerk", "felsbrecher"], [1, 0])
	var egg := Breeding.breed(
		save.collection.find(1),
		save.collection.find(2),
		[],
		laid_at,
		RandomNumberGenerator.new(),
		StatConfig.new(),
		XpConfig.new(),
		GeneticsConfig.new()
	)
	save.eggs.append(egg)
	GameSession.slots.write(1, save, 0)


func test_an_egg_from_the_future_starts_now_and_is_saved() -> void:
	var now := int(Time.get_unix_time_from_system())
	_write_save_with_egg(now + 100000)
	assert_true(GameSession.continue_game(1))
	var laid_at := GameSession.save_data.eggs[0].laid_at
	assert_between(laid_at, now, now + 5)
	assert_eq(GameSession.slots.load_save(1).eggs[0].laid_at, laid_at)


func test_an_egg_from_the_past_keeps_its_time() -> void:
	_write_save_with_egg(1000)
	assert_true(GameSession.continue_game(1))
	assert_eq(GameSession.save_data.eggs[0].laid_at, 1000)
	assert_eq(GameSession.slots.load_save(1).played_at, 0, "nothing changed, nothing written")
