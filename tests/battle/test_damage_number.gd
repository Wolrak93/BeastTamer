extends GutTest
## Tests for DamageNumber: small floating text, colour by type effectiveness.

var _parent: Node3D


func before_each() -> void:
	_parent = Node3D.new()
	add_child_autofree(_parent)


func _result(amount: int, multiplier: float) -> DamageCalculator.Result:
	var result := DamageCalculator.Result.new()
	result.amount = amount
	result.type_multiplier = multiplier
	return result


func _spawned() -> DamageNumber:
	return _parent.get_child(_parent.get_child_count() - 1) as DamageNumber


func test_keeps_constant_screen_size() -> void:
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(7, 1.0))
	assert_true(_spawned().fixed_size, "does not grow when the camera zooms in")


func test_shows_amount() -> void:
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(7, 1.0))
	assert_eq(_spawned().text, "7")


func test_shows_immune_at_zero_multiplier() -> void:
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(0, 0.0))
	assert_eq(_spawned().text, "Immune")


func test_effective_hits_are_slightly_larger() -> void:
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(7, 1.0))
	var normal := _spawned().font_size
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(7, 1.5))
	assert_gt(_spawned().font_size, normal)


func test_color_follows_effectiveness() -> void:
	assert_eq(DamageNumber.color_for(1.5), DamageNumber.COLOR_EFFECTIVE)
	assert_eq(DamageNumber.color_for(1.0), DamageNumber.COLOR_NEUTRAL)
	assert_eq(DamageNumber.color_for(0.5), DamageNumber.COLOR_RESISTED)


func test_frees_itself_after_lifetime() -> void:
	DamageNumber.spawn(_parent, Vector3.ZERO, _result(7, 1.0))
	await wait_seconds(DamageNumber.LIFETIME + 0.2)
	assert_eq(_parent.get_child_count(), 0)


func test_shows_dodge_for_evaded_hit() -> void:
	var result := _result(0, 1.0)
	result.evaded = true
	DamageNumber.spawn(_parent, Vector3.ZERO, result)
	assert_eq(_spawned().text, "Dodge")


func test_heal_shows_a_green_plus() -> void:
	DamageNumber.spawn_heal(_parent, Vector3.ZERO, 12)
	assert_eq(_spawned().text, "+12")
	assert_eq(_spawned().modulate, DamageNumber.COLOR_HEAL)


func test_heal_number_keeps_constant_screen_size() -> void:
	DamageNumber.spawn_heal(_parent, Vector3.ZERO, 12)
	assert_true(_spawned().fixed_size)
