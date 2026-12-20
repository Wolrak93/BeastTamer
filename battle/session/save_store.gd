class_name SaveStore
extends RefCounted
## The save files (Individual beasts spec §6.3): one JSON file per slot in a directory (default
## user://saves). A write goes to a temp file that then replaces the slot file, so a crash while
## saving never leaves a half-written save. Knows files and JSON only, not the save format.

const DEFAULT_DIR := "user://saves"
const SLOT_COUNT := 3
const TEMP_SUFFIX := ".tmp"

var _dir: String


func _init(directory: String = DEFAULT_DIR) -> void:
	_dir = directory


## The file of slot [param slot] (1..SLOT_COUNT).
func slot_path(slot: int) -> String:
	assert(slot >= 1 and slot <= SLOT_COUNT, "Unknown save slot %d" % slot)
	return _dir.path_join("slot_%d.json" % slot)


func has_save(slot: int) -> bool:
	_recover(slot)
	return FileAccess.file_exists(slot_path(slot))


## The content of slot [param slot] as a Dictionary, or null when the file is missing, unreadable,
## not valid JSON or not a JSON object.
func read(slot: int) -> Variant:
	if not has_save(slot):
		return null
	return _read_object(slot_path(slot))


## Writes [param data] to slot [param slot]: into a temp file with full float precision, which then
## replaces the slot file. The temp file is read back first: a failed or partial write (e.g. a full
## disk) is removed and returned as an error, so it never replaces a good save. OK or the error.
func write(slot: int, data: Dictionary) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(_dir)
	if error != OK:
		return error
	var path := slot_path(slot)
	var temp := path + TEMP_SUFFIX
	var text := JSON.stringify(data, "\t", false, true)
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(text)
	error = file.get_error()
	file.close()
	# close() reports nothing, so the file is compared with what was meant to be in it.
	if not stored or error != OK or FileAccess.get_file_as_string(temp) != text:
		DirAccess.remove_absolute(temp)
		return error if error != OK else ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temp, path)


## Deletes slot [param slot] (and a left-over temp file); OK when there is nothing to delete.
func delete(slot: int) -> Error:
	var temp := slot_path(slot) + TEMP_SUFFIX
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	if not FileAccess.file_exists(slot_path(slot)):
		return OK
	return DirAccess.remove_absolute(slot_path(slot))


## A temp file without its slot file is a write that stopped after the old file was removed (a
## rename may remove the target before moving): when it holds a JSON object it is the newest save
## and becomes the slot file; otherwise it is a write that stopped halfway and is removed.
func _recover(slot: int) -> void:
	var path := slot_path(slot)
	var temp := path + TEMP_SUFFIX
	if FileAccess.file_exists(path) or not FileAccess.file_exists(temp):
		return
	if _read_object(temp) != null:
		DirAccess.rename_absolute(temp, path)
	else:
		DirAccess.remove_absolute(temp)


## The JSON object in [param file_path], or null when the file cannot be read or holds no JSON
## object.
func _read_object(file_path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
		return null
	return json.data if json.data is Dictionary else null
