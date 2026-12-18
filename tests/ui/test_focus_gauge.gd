extends GutTest
## Tests for FocusGauge: shows the Focus meter's fill and state.

var _meter: FocusMeter
var _gauge: FocusGauge


func before_each() -> void:
	_meter = FocusMeter.new(CombatConfig.new())
	_gauge = FocusGauge.new()
	add_child_autofree(_gauge)
	_gauge.show_meter(_meter)


func test_shows_fill() -> void:
	_meter.toggle()
	_meter.tick(_meter.value * 0.5)
	await wait_process_frames(1)
	assert_almost_eq(_gauge.get_fraction(), 0.5, 0.01)


func test_shows_active_state() -> void:
	assert_false(_gauge.is_shown_active())
	_meter.toggle()
	await wait_process_frames(1)
	assert_true(_gauge.is_shown_active())


func test_shows_when_it_cannot_start() -> void:
	_meter.toggle()
	_meter.tick(_meter.value)
	await wait_process_frames(1)
	assert_true(_gauge.is_shown_unavailable())
