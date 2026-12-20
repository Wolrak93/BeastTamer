extends GutTest
## Tests for SaveStore (Individual beasts spec §6.3): slot files, atomic writes, broken files.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _store: SaveStore


func before_each() -> void:
	_dir = Fx.temp_dir("save_store")
	_store = SaveStore.new(_dir)


func after_each() -> void:
	Fx.remove_dir(_dir)


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_slot_paths() -> void:
	assert_eq(_store.slot_path(1), _dir.path_join("slot_1.json"))
	assert_eq(_store.slot_path(3), _dir.path_join("slot_3.json"))
	assert_eq(SaveStore.SLOT_COUNT, 3)
	assert_eq(SaveStore.new().slot_path(2), "user://saves/slot_2.json")


func test_an_empty_slot_has_no_save() -> void:
	assert_false(_store.has_save(1))
	assert_null(_store.read(1))


func test_write_then_read() -> void:
	assert_eq(_store.write(2, {"a": 1, "b": [true, "x"]}), OK)
	assert_true(_store.has_save(2))
	assert_eq(_store.read(2), {"a": 1.0, "b": [true, "x"]})


func test_write_creates_the_directory() -> void:
	var nested := _dir.path_join("deeper")
	var store := SaveStore.new(nested)
	assert_eq(store.write(1, {"a": 1}), OK)
	assert_true(store.has_save(1))
	Fx.remove_dir(nested)


func test_write_replaces_an_existing_save_and_leaves_no_temp_file() -> void:
	_store.write(1, {"round": 1})
	assert_eq(_store.write(1, {"round": 2}), OK)
	assert_eq(_store.read(1), {"round": 2.0})
	assert_false(FileAccess.file_exists(_store.slot_path(1) + SaveStore.TEMP_SUFFIX))


func test_floats_keep_full_precision() -> void:
	_store.write(1, {"value": 7.99990000000001})
	assert_eq(_store.read(1)["value"], 7.99990000000001)


func test_invalid_json_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "{not json")
	assert_true(_store.has_save(1))
	assert_null(_store.read(1))


func test_json_that_is_not_an_object_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "[1, 2]")
	assert_null(_store.read(1))


func test_an_empty_file_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "")
	assert_null(_store.read(1))


func test_a_left_over_temp_file_becomes_the_save() -> void:
	_write_text(_store.slot_path(2) + SaveStore.TEMP_SUFFIX, '{"saved": true}')
	assert_true(_store.has_save(2))
	assert_eq(_store.read(2), {"saved": true})
	assert_false(FileAccess.file_exists(_store.slot_path(2) + SaveStore.TEMP_SUFFIX))


func test_delete_removes_the_save() -> void:
	_store.write(3, {"a": 1})
	assert_eq(_store.delete(3), OK)
	assert_false(_store.has_save(3))
	assert_eq(_store.delete(3), OK, "nothing to delete is fine")


func test_a_half_written_temp_file_is_removed_not_promoted() -> void:
	_write_text(_store.slot_path(2) + SaveStore.TEMP_SUFFIX, '{"saved": tr')
	assert_false(_store.has_save(2))
	assert_false(FileAccess.file_exists(_store.slot_path(2) + SaveStore.TEMP_SUFFIX))


func test_the_slot_file_wins_over_a_stale_temp_file() -> void:
	_store.write(1, {"round": 1})
	_write_text(_store.slot_path(1) + SaveStore.TEMP_SUFFIX, '{"round": 0}')
	assert_eq(_store.read(1), {"round": 1.0})


func test_delete_also_removes_a_left_over_temp_file() -> void:
	_store.write(1, {"round": 1})
	_write_text(_store.slot_path(1) + SaveStore.TEMP_SUFFIX, '{"round": 0}')
	assert_eq(_store.delete(1), OK)
	assert_false(_store.has_save(1))
	assert_false(FileAccess.file_exists(_store.slot_path(1) + SaveStore.TEMP_SUFFIX))


func test_a_failed_write_keeps_the_old_save() -> void:
	_store.write(1, {"round": 1})
	# A directory where the temp file should go makes the write fail.
	var blocker := _store.slot_path(1) + SaveStore.TEMP_SUFFIX
	DirAccess.make_dir_absolute(blocker)
	assert_ne(_store.write(1, {"round": 2}), OK)
	DirAccess.remove_absolute(blocker)
	assert_eq(_store.read(1), {"round": 1.0})
