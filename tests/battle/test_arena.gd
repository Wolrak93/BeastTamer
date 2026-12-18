extends GutTest
## Tests for the Arena scene: spawn layout for N beasts per team and runtime navigation.

const ARENA_SCENE := preload("res://battle/arena/arena.tscn")

var _arena: Arena


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)


func test_teams_spawn_on_opposite_sides() -> void:
	var a := _arena.get_spawn_position(0, 0, 2)
	var b := _arena.get_spawn_position(1, 0, 2)
	assert_lt(a.z * b.z, 0.0, "team 0 and team 1 must start on opposite halves")


func test_spawn_positions_are_distinct_for_any_team_size() -> void:
	for count in [1, 2, 3, 4]:
		var seen: Array[Vector3] = []
		for i in count:
			var p := _arena.get_spawn_position(0, i, count)
			for other in seen:
				assert_gt(p.distance_to(other), 1.5, "spawns too close for team size %d" % count)
			seen.append(p)


func test_spawn_positions_are_inside_the_arena() -> void:
	for team in [0, 1]:
		for i in 4:
			var p := _arena.get_spawn_position(team, i, 4)
			assert_lt(absf(p.x), _arena.half_size, "x out of bounds")
			assert_lt(absf(p.z), _arena.half_size, "z out of bounds")


func test_reports_navigation_ready() -> void:
	watch_signals(_arena)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)
	assert_true(_arena.is_navigation_ready)
	assert_signal_emitted(_arena, "navigation_ready")


func test_navigation_finds_a_path_across_the_arena() -> void:
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)
	var map := _arena.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, Vector3(-8, 0, 8), Vector3(8, 0, -8), true)
	assert_gt(path.size(), 0, "baked navigation mesh should produce a path")
