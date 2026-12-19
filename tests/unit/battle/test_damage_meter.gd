extends GutTest
## Tests for DamageMeter: total damage and DPS over the last seconds (Cycle 2 spec §7).


func test_starts_empty() -> void:
	var meter := DamageMeter.new()
	assert_eq(meter.get_total(), 0)
	assert_eq(meter.get_dps(10.0), 0.0)


func test_sums_all_damage() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 30)
	meter.record(2.0, 20)
	assert_eq(meter.get_total(), 50)


func test_dps_counts_only_the_last_window() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	meter.record(7.0, 20)
	meter.record(9.0, 30)
	# At 10 s the window is (5 s, 10 s]: 20 + 30 = 50 over 5 s.
	assert_almost_eq(meter.get_dps(10.0), 50.0 / DamageMeter.WINDOW, 0.001)
	assert_eq(meter.get_total(), 150, "the total keeps old hits")


func test_dps_drops_to_zero_after_the_window() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	assert_eq(meter.get_dps(1.0 + DamageMeter.WINDOW + 0.1), 0.0)


func test_reset_clears_everything() -> void:
	var meter := DamageMeter.new()
	meter.record(1.0, 100)
	meter.reset()
	assert_eq(meter.get_total(), 0)
	assert_eq(meter.get_dps(2.0), 0.0)
