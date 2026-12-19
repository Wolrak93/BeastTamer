extends GutTest
## Tests for BeastActor.setup: the runtime state and its battle stats.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)


func _spawn(
	team: int = 0,
	at: Vector3 = Vector3.ZERO,
	species: BeastSpeciesData = null,
	stats: StatBlock = null,
) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_world.add_child(actor)
	actor.position = at
	return actor


func test_setup_creates_runtime_state() -> void:
	var species := Fx.species()
	var actor := _spawn(1, Vector3.ZERO, species, Fx.stats(120))
	assert_not_null(actor.state)
	assert_eq(actor.state.species, species)
	assert_eq(actor.state.team, 1)
	assert_eq(actor.state.hp, 120.0)


func test_setup_without_stats_computes_them_at_the_default_level() -> void:
	var species := Fx.species()
	species.base_hp = 130
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var expected := StatBlock.compute(species, config.default_level, config)
	var actor := _spawn(0, Vector3.ZERO, species)
	assert_eq(actor.state.stats.level, config.default_level)
	assert_eq(actor.state.max_hp, float(expected.get_value(Stat.Type.HP)))
