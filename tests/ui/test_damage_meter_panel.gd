extends GutTest
## Tests for DamageMeterPanel: the practice battle's damage readout.


func test_shows_total_and_dps() -> void:
	var panel := DamageMeterPanel.new()
	add_child_autofree(panel)
	panel.set_values(1234, 45.25)
	assert_string_contains(panel.get_text(), "1234")
	assert_string_contains(panel.get_text(), "45.3")
	assert_string_contains(panel.get_text(), "Esc")
