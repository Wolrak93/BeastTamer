extends GutTest
## Tests for FocusMeter (design spec §4.1): per-battle slow-motion budget in real seconds.

var _config: CombatConfig
var _meter: FocusMeter


func before_each() -> void:
	_config = CombatConfig.new()
	_config.focus_capacity = 6.0
	_config.focus_recharge_rate = 1.0 / 15.0
	_config.focus_time_scale = 0.3
	_config.focus_min_to_start = 0.5
	_meter = FocusMeter.new(_config)


func test_starts_full_and_inactive() -> void:
	assert_almost_eq(_meter.value, 6.0, 0.001)
	assert_almost_eq(_meter.get_fraction(), 1.0, 0.001)
	assert_false(_meter.is_active())
	assert_eq(_meter.get_time_scale(), 1.0)


func test_toggle_switches_slow_motion_on_and_off() -> void:
	assert_true(_meter.toggle())
	assert_true(_meter.is_active())
	assert_almost_eq(_meter.get_time_scale(), 0.3, 0.001)
	assert_false(_meter.toggle())
	assert_eq(_meter.get_time_scale(), 1.0)


func test_drains_in_real_time_while_active() -> void:
	_meter.toggle()
	_meter.tick(2.0)
	assert_almost_eq(_meter.value, 4.0, 0.001)


func test_switches_off_when_empty() -> void:
	_meter.toggle()
	_meter.tick(7.0)
	assert_eq(_meter.value, 0.0)
	assert_false(_meter.is_active())


func test_recharges_slowly_while_inactive() -> void:
	_meter.toggle()
	_meter.tick(3.0)
	_meter.toggle()
	_meter.tick(15.0)
	assert_almost_eq(_meter.value, 4.0, 0.001)


func test_recharge_is_capped_at_capacity() -> void:
	_meter.tick(100.0)
	assert_almost_eq(_meter.value, 6.0, 0.001)


func test_cannot_start_below_minimum() -> void:
	_meter.toggle()
	_meter.tick(5.8)
	_meter.toggle()
	assert_false(_meter.can_start())
	assert_false(_meter.toggle(), "too little left")
	assert_false(_meter.is_active())


func test_stopping_is_always_possible() -> void:
	_meter.toggle()
	_meter.tick(5.7)
	assert_false(_meter.toggle())
	assert_false(_meter.is_active())


func test_reports_state_changes() -> void:
	watch_signals(_meter)
	_meter.toggle()
	assert_signal_emitted_with_parameters(_meter, "active_changed", [true])
	_meter.tick(7.0)
	assert_signal_emitted_with_parameters(_meter, "active_changed", [false])
