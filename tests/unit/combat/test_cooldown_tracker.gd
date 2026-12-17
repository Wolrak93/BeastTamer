extends GutTest
## Tests for CooldownTracker.

var _cd: CooldownTracker


func before_each() -> void:
	_cd = CooldownTracker.new()


func test_unknown_key_is_ready() -> void:
	assert_true(_cd.is_ready(&"fire_breath"))
	assert_eq(_cd.remaining(&"fire_breath"), 0.0)


func test_started_cooldown_is_not_ready() -> void:
	_cd.start(&"fire_breath", 5.0)
	assert_false(_cd.is_ready(&"fire_breath"))
	assert_eq(_cd.remaining(&"fire_breath"), 5.0)


func test_tick_reduces_remaining() -> void:
	_cd.start(&"fire_breath", 5.0)
	_cd.tick(2.0)
	assert_almost_eq(_cd.remaining(&"fire_breath"), 3.0, 0.0001)


func test_ready_once_fully_elapsed() -> void:
	_cd.start(&"fire_breath", 5.0)
	_cd.tick(5.0)
	assert_true(_cd.is_ready(&"fire_breath"))


func test_remaining_never_negative() -> void:
	_cd.start(&"fire_breath", 1.0)
	_cd.tick(3.0)
	assert_eq(_cd.remaining(&"fire_breath"), 0.0)


func test_keys_are_independent() -> void:
	_cd.start(&"a", 1.0)
	_cd.start(&"b", 3.0)
	_cd.tick(1.5)
	assert_true(_cd.is_ready(&"a"))
	assert_false(_cd.is_ready(&"b"))


func test_zero_duration_is_ready() -> void:
	_cd.start(&"a", 0.0)
	assert_true(_cd.is_ready(&"a"))


func test_restart_overrides_remaining() -> void:
	_cd.start(&"a", 5.0)
	_cd.tick(4.0)
	_cd.start(&"a", 5.0)
	assert_eq(_cd.remaining(&"a"), 5.0)


func test_reset_all_makes_everything_ready() -> void:
	_cd.start(&"a", 5.0)
	_cd.start(&"b", 5.0)
	_cd.reset_all()
	assert_true(_cd.is_ready(&"a"))
	assert_true(_cd.is_ready(&"b"))
