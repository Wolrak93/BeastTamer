extends GutTest
## Tests for FocusController: applies the FocusMeter to Engine.time_scale in real time.

var _focus: FocusController


func before_each() -> void:
	_focus = FocusController.new()
	add_child_autofree(_focus)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_toggle_slows_and_restores_time() -> void:
	assert_true(_focus.toggle())
	assert_almost_eq(Engine.time_scale, _focus.meter.get_time_scale(), 0.001)
	assert_lt(Engine.time_scale, 1.0)
	assert_false(_focus.toggle())
	assert_eq(Engine.time_scale, 1.0)


func test_running_empty_restores_time() -> void:
	_focus.toggle()
	_focus.advance(100.0)
	assert_false(_focus.meter.is_active())
	assert_eq(Engine.time_scale, 1.0)


func test_drains_on_real_time_not_game_time() -> void:
	_focus.toggle()
	var start_value := _focus.meter.value
	var start_ms := Time.get_ticks_msec()
	await wait_process_frames(20)
	var real_seconds := (Time.get_ticks_msec() - start_ms) / 1000.0
	var drained := start_value - _focus.meter.value
	assert_almost_eq(drained, real_seconds, 0.1, "drained %.3f in %.3f s" % [drained, real_seconds])


func test_leaving_the_tree_restores_time() -> void:
	var focus := FocusController.new()
	add_child(focus)
	focus.toggle()
	focus.queue_free()
	await wait_process_frames(2)
	assert_eq(Engine.time_scale, 1.0)


func test_reports_state_changes() -> void:
	watch_signals(_focus)
	_focus.toggle()
	assert_signal_emitted_with_parameters(_focus, "active_changed", [true])
