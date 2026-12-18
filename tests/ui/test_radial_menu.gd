extends GutTest
## Tests for RadialMenu: option picked by direction from its center.

const OPTIONS: Array[String] = ["A", "B", "C", "D", "E", "F"]

var _menu: RadialMenu


func before_each() -> void:
	_menu = RadialMenu.new()
	add_child_autofree(_menu)


func test_option_by_direction() -> void:
	assert_eq(RadialMenu.option_at(Vector2(0, -80), 6), 0, "up = first option")
	assert_eq(RadialMenu.option_at(Vector2(70, -40), 6), 1, "clockwise")
	assert_eq(RadialMenu.option_at(Vector2(0, 80), 6), 3, "down")
	assert_eq(RadialMenu.option_at(Vector2(-70, -40), 6), 5)


func test_center_is_a_dead_zone() -> void:
	assert_eq(RadialMenu.option_at(Vector2(8, 8), 6), -1)


func test_open_and_close_returns_pointed_option() -> void:
	_menu.open(Vector2(300, 300), OPTIONS, 0)
	assert_true(_menu.visible)
	_menu.point_at(Vector2(300, 380))
	assert_eq(_menu.get_highlighted(), 3)
	assert_eq(_menu.close(), 3)
	assert_false(_menu.visible)


func test_close_in_dead_zone_cancels() -> void:
	_menu.open(Vector2(300, 300), OPTIONS, 2)
	_menu.point_at(Vector2(302, 301))
	assert_eq(_menu.close(), -1)
