extends GutTest
## Tests for AbilityBar: the selected beast's specials + "Dodge now!" with cooldowns.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")

var _bar: AbilityBar
var _actor: BeastActor


func before_each() -> void:
	var world := Node3D.new()
	add_child_autofree(world)
	_actor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign([Fx.ability(&"one"), Fx.ability(&"two"), Fx.ability(&"three")])
	_actor.setup(species, 0)
	world.add_child(_actor)
	_bar = AbilityBar.new()
	add_child_autofree(_bar)


func test_shows_one_slot_per_special_plus_dodge() -> void:
	_bar.show_beast(_actor)
	assert_eq(_bar.get_slot_count(), 4)
	assert_eq(_bar.get_slot_name(0), "One")
	assert_eq(_bar.get_slot_name(2), "Three")
	assert_eq(_bar.get_slot_name(3), "Dodge")


func test_ready_slots_show_no_cooldown() -> void:
	_bar.show_beast(_actor)
	await wait_process_frames(1)
	assert_eq(_bar.get_slot_cooldown_text(0), "")


func test_cooldown_is_shown_in_seconds() -> void:
	_bar.show_beast(_actor)
	_actor.state.cooldowns.start(&"two", 4.2)
	await wait_process_frames(1)
	assert_eq(_bar.get_slot_cooldown_text(1), "5")
	_actor.state.cooldowns.start(BeastBrain.DODGE_NOW_COOLDOWN_KEY, 2.5)
	await wait_process_frames(1)
	assert_eq(_bar.get_slot_cooldown_text(3), "3")


func test_switching_beast_rebuilds_slots() -> void:
	_bar.show_beast(_actor)
	_bar.show_beast(null)
	assert_eq(_bar.get_slot_count(), 0)


func test_fourth_special_gets_the_r_slot() -> void:
	var specials := _actor.state.species.specials
	specials.append(Fx.ability(&"four"))
	_bar.show_beast(_actor)
	assert_eq(_bar.get_slot_count(), 5)
	assert_eq(_bar.get_slot_name(3), "Four")
	assert_eq(_bar.get_slot_name(4), "Dodge")
