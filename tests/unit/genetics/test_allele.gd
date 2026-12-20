extends GutTest
## Tests for Allele (Individual beasts spec §3.1).


func test_holds_value_and_broken_flag() -> void:
	var allele := Allele.new(3.25, true)
	assert_almost_eq(allele.value, 3.25, 0.00001)
	assert_true(allele.broken)


func test_defaults_to_zero_and_intact() -> void:
	var allele := Allele.new()
	assert_eq(allele.value, 0.0)
	assert_false(allele.broken)


func test_value_stays_below_max() -> void:
	assert_lt(Allele.new(8.0).value, Allele.MAX_VALUE)
	assert_lt(Allele.new(100.0).value, Allele.MAX_VALUE)
	assert_almost_eq(Allele.new(8.0).value, Allele.TOP_VALUE, 0.0000001)


func test_value_is_never_negative() -> void:
	assert_eq(Allele.new(-2.0).value, 0.0)


func test_four_top_alleles_floor_to_31() -> void:
	assert_eq(floori(Allele.TOP_VALUE * 4.0), 31)


func test_from_unit_scales_to_the_value_range() -> void:
	assert_eq(Allele.from_unit(0.0).value, 0.0)
	assert_almost_eq(Allele.from_unit(0.5).value, 4.0, 0.00001)
	assert_lt(Allele.from_unit(1.0).value, Allele.MAX_VALUE, "randf() may return 1.0")


func test_random_alleles_are_in_range_and_intact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 500:
		var allele := Allele.random(rng)
		assert_true(allele.value >= 0.0 and allele.value < Allele.MAX_VALUE)
		assert_false(allele.broken)


func test_assigned_values_are_clamped_too() -> void:
	var allele := Allele.new(1.0)
	allele.value = 99.0
	assert_eq(allele.value, Allele.TOP_VALUE)
	allele.value = -1.0
	assert_eq(allele.value, 0.0)


func test_non_finite_values_become_zero() -> void:
	assert_eq(Allele.new(NAN).value, 0.0)
	assert_eq(Allele.new(INF).value, 0.0)
