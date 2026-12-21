extends GutTest
## Tests for NicknameRules (Individual beasts spec §8.4).


func test_trims_spaces() -> void:
	assert_eq(NicknameRules.clean("  Blitz  "), "Blitz")


func test_cuts_long_names() -> void:
	var cleaned := NicknameRules.clean("Abcdefghijklmnopqrstuvwxyz")
	assert_eq(cleaned, "Abcdefghijklmnop")
	assert_eq(cleaned.length(), NicknameRules.MAX_LENGTH)


func test_no_trailing_space_after_cutting() -> void:
	assert_eq(NicknameRules.clean("Abcdefghijklmno pqr"), "Abcdefghijklmno")


func test_blank_becomes_empty() -> void:
	assert_eq(NicknameRules.clean("   "), "")
