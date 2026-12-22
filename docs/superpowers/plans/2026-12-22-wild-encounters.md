# Wild Encounters Implementation Plan (Cycle 3.4, item 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player picks an area, sees whether it fits the team, and fights one or more wild beasts there.

**Architecture:** `WildAreaData` and `WildConfig` are data. `WildEncounter` (pure logic) rolls the wild beasts and builds
the `BattleSetup`. `GameSession.start_wild_battle` hands it to the battle scene through the existing one-time
`replay_setup`, so the team select's own setup stays untouched. `BattleSetup.wild_area` tells the scene that it is a
wild battle: no coins, no replay, back to the areas. `WildScreen` shows areas, team, seals and coins.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-22-obtaining-beasts-design.md` §3, §5 (no coins), §6.1, §6.3 (way to the
mage), §8 item 3, §9.

---

## Conventions for every task

- Branch: `feature/wild-encounters`, created from `development`.
- One test script: `./scripts/test.ps1 -gselect=<script name>`; all: `./scripts/test.ps1`. GUT exits with 0
  even when a test script does not load: always check the number of tests, too.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). Lines up to 100 characters, at most 20 public methods per file.
- TDD; LF, tabs, UTF-8; commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge. Never stage
  `Tribal_Atlas_Monsters.png.import`.

## Design decisions (made while planning)

- **An incomplete team may go into the wild**, e.g. one beast with an empty slot next to it: the number of wild
  beasts follows the number of own ones. The rule for full loadouts holds as in the team select.
- **Preselected area:** the one last picked or explored, else the strongest one whose range has begun at the team's average.
- **The debug key T** still switches the wild beasts' trainer profile; the status line names the area until then.
- **Binding follows in item 4.** Until then the result panel only shows the XP.

## File map

| File | Change |
|---|---|
| `core/wild/wild_area_data.gd`, `wild_area_catalog.gd`, `data/wild_areas/*.tres` | **new**: the five areas |
| `core/wild/wild_config.gd`, `data/wild_config.tres` | **new**: numbers for encounters |
| `core/wild/wild_encounter.gd` | **new**: rolls the beasts, builds the battle |
| `data/trainers/wild.tres` | **new**: the profile "Instinct" |
| `core/combat/data_validator.gd` | `validate_wild_area`, `validate_wild_config` |
| `core/battle/battle_setup.gd`, `core/collection/collection_team.gd`, `core/combat/beast_species_data.gd` | wild area, average level, loadout size |
| `battle/session/game_session.gd`, `battle/battle_scene.gd`, `ui/hud/*` | wild battles |
| `ui/wild/wild_area_card.gd`, `wild_screen.gd`, `wild_screen.tscn` | **new**: the screen |
| `ui/team_select/team_select_screen.gd` | button "Wild areas" |

---

### Task 1: Areas and encounters

- [ ] **Step 1: Failing tests**

`tests/unit/wild/test_wild_areas.gd`:

```gdscript
extends GutTest
## Tests for WildAreaData, WildConfig and their data (Obtaining beasts spec §3).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _area(level_min: int, level_max: int, species: Array) -> WildAreaData:
	var area := WildAreaData.new()
	area.id = &"test"
	area.display_name = "Test"
	area.level_min = level_min
	area.level_max = level_max
	area.species.assign(species)
	return area


func _errors(area: WildAreaData) -> int:
	return DataValidator.validate_wild_area(area).size()


func test_the_five_areas() -> void:
	var expected := {
		&"misty_forest": [3, 20, [&"dornranke", &"aschmotte"]],
		&"tidal_coast": [15, 50, [&"gezeitenschlund", &"dornranke"]],
		&"old_quarry": [40, 90, [&"felsbrecher", &"funkenwerk"]],
		&"ember_peak": [80, 150, [&"glutschwinge", &"felsbrecher"]],
		&"silent_ruins": [130, 256, [&"aschmotte", &"funkenwerk", &"gezeitenschlund"]],
	}
	var areas := WildAreaCatalog.load_areas()
	assert_eq(areas.map(func(area: WildAreaData) -> StringName: return area.id), expected.keys())
	for area in areas:
		assert_eq(DataValidator.validate_wild_area(area), [] as Array[String])
		assert_eq([area.level_min, area.level_max, Fx.ids(area.species)], expected[area.id])


func test_bad_areas_are_rejected() -> void:
	var species := Fx.species()
	assert_eq(_errors(_area(1, 256, [species])), 0)
	assert_gt(_errors(_area(1, 10, [])), 0, "no species")
	assert_gt(_errors(_area(1, 10, [species, species])), 0, "twice the same")
	assert_gt(_errors(_area(1, 10, [Fx.dummy_species()])), 0, "a training dummy")
	assert_gt(_errors(_area(1, 10, [null])), 0, "an empty entry")
	assert_gt(_errors(_area(0, 10, [species])), 0)
	assert_gt(_errors(_area(1, 257, [species])), 0)
	assert_gt(_errors(_area(20, 10, [species])), 0, "upside down")


func test_the_live_config_is_valid() -> void:
	var config: WildConfig = load(WildConfig.PATH)
	assert_eq(DataValidator.validate_wild_config(config), [] as Array[String])
	assert_almost_eq(config.single_chance, 0.4, 0.0001)
	assert_eq([config.level_offset_min, config.level_offset_max], [-2, 1])
	assert_almost_eq(config.outnumbered_bonus, 0.1, 0.0001)


func test_bad_configs_are_rejected() -> void:
	for bad: Array in [["single_chance", 1.5], ["level_offset_min", 2], ["outnumbered_bonus", -0.1]]:
		var config := WildConfig.new()
		config.set(bad[0], bad[1])
		assert_eq(DataValidator.validate_wild_config(config).size(), 1, str(bad))
```

`tests/unit/wild/test_wild_encounter.gd`:

```gdscript
extends GutTest
## Tests for WildEncounter: number, species and level of wild beasts (Obtaining beasts spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _area: WildAreaData
var _config: WildConfig
var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_area = WildAreaData.new()
	_area.level_min = 1
	_area.level_max = 256
	_area.species.assign(
		[Fx.species_with_pool(&"first", 6, 4), Fx.species_with_pool(&"second", 6, 4)]
	)
	_config = WildConfig.new()
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 3


func _own(levels: Array) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for level: int in levels:
		var beast := BeastInstance.new()
		beast.species = _area.species[0]
		beast.level = level
		beasts.append(beast)
	return beasts


func _roll(own: Array[BeastInstance]) -> Array[BeastInstance]:
	return WildEncounter.roll(
		_area, own, _rng, _config, StatConfig.new(), XpConfig.new(), _genetics
	)


## The numbers of wild beasts in 60 encounters, without repeats.
func _group_sizes(own: Array[BeastInstance]) -> Array:
	var sizes := {}
	for i in 60:
		sizes[_roll(own).size()] = true
	var result := sizes.keys()
	result.sort()
	return result


func test_one_or_as_many_as_the_own_team() -> void:
	assert_eq(_group_sizes(_own([10])), [1])
	assert_eq(_group_sizes(_own([10, 10])), [1, 2])
	assert_eq(_group_sizes(_own([10, 10, 10])), [1, 3])


func test_the_single_chance() -> void:
	_config.single_chance = 0.0
	assert_eq(_group_sizes(_own([10, 10])), [2])
	_config.single_chance = 1.0
	assert_eq(_group_sizes(_own([10, 10])), [1])


func test_levels_follow_the_own_average() -> void:
	_config.single_chance = 0.0
	var levels := {}
	for i in 80:
		for beast in _roll(_own([40, 61])):
			levels[beast.level] = true
	var seen := levels.keys()
	seen.sort()
	assert_eq(seen, [49, 50, 51, 52], "average 50.5, rounded 51, -2 to +1")


func test_a_lone_beast_is_stronger() -> void:
	_config.single_chance = 1.0
	_config.level_offset_min = 0
	_config.level_offset_max = 0
	assert_eq(_roll(_own([100, 100]))[0].level, 110)
	assert_eq(_roll(_own([3, 3]))[0].level, 4, "at least one level")
	assert_eq(_roll(_own([100]))[0].level, 100, "one against one is even")
	_config.outnumbered_bonus = 0.0
	assert_eq(_roll(_own([100, 100]))[0].level, 100)


func test_the_area_limits_the_level() -> void:
	_area.level_min = 15
	_area.level_max = 50
	for beast in _roll(_own([5, 5])):
		assert_eq(beast.level, 15)
	_config.single_chance = 1.0
	assert_eq(_roll(_own([49, 49]))[0].level, 50, "also with the bonus")


func test_every_species_of_the_area_appears_also_twice() -> void:
	_config.single_chance = 0.0
	var pairs := {}
	for i in 60:
		var beasts := _roll(_own([10, 10]))
		pairs["%s %s" % [beasts[0].species.id, beasts[1].species.id]] = true
	assert_eq(pairs.size(), 4)


func test_wild_beasts_can_have_ailments_and_are_complete() -> void:
	_genetics.wild_broken_chance = 0.6
	var beast := _roll(_own([30]))[0]
	assert_true(beast.get_defects().any(func(count: int) -> bool: return count > 0))
	assert_eq(beast.id, 0)
	assert_eq(beast.xp, XpRules.total_xp(beast.level, XpConfig.new()))
	assert_true(Sex.matches(beast.sex, beast.species))


func test_the_same_seed_gives_the_same_encounter() -> void:
	var first := _roll(_own([10, 10]))
	_rng.seed = 3
	var second := _roll(_own([10, 10]))
	assert_eq(first.size(), second.size())
	for index in first.size():
		assert_eq(first[index].species, second[index].species)
		assert_eq(first[index].level, second[index].level)
		assert_eq(first[index].get_ivs(), second[index].get_ivs())


func test_the_battle_setup() -> void:
	var own := _own([10, 12])
	var wild := _roll(own)
	var instinct: TrainerProfile = load(WildEncounter.INSTINCT_PATH)
	var setup := WildEncounter.to_battle_setup(_area, own, wild, instinct)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.get_player_team(), 0)
	assert_same(setup.teams[0].members[1].beast, own[1])
	assert_same(setup.teams[1].members[0].beast, wild[0])
	assert_same(setup.wild_area, _area)
	var resolved := setup.resolved()
	assert_same(resolved.wild_area, _area)
	assert_same(resolved.teams[1].members[0].beast, wild[0], "the rolled beast fights")


func test_why_a_team_cannot_go() -> void:
	assert_ne(WildEncounter.team_problem([] as Array[BeastInstance]), "")
	var own := _own([10])
	own[0].loadout.assign(own[0].species.specials)
	assert_eq(WildEncounter.team_problem(own), "")
	own[0].loadout.resize(2)
	assert_string_contains(WildEncounter.team_problem(own), "needs 4 abilities")
	own[0].loadout.clear()
	assert_eq(WildEncounter.team_problem(own), "", "the default loadout")
```

- [ ] **Step 2: Implement**

`core/wild/wild_area_data.gd`:

```gdscript
class_name WildAreaData
extends Resource
## An area with wild beasts (Obtaining beasts spec §3.1). Lives in data/wild_areas/. Checked by
## DataValidator.validate_wild_area.

@export var id: StringName
@export var display_name: String
## Wild beasts here are never below or above these levels.
@export_range(1, 256) var level_min: int = 1
@export_range(1, 256) var level_max: int = 256
## Who lives here; every species appears with the same chance.
@export var species: Array[BeastSpeciesData] = []
```

`core/wild/wild_area_catalog.gd`:

```gdscript
class_name WildAreaCatalog
extends RefCounted
## Every WildAreaData in data/wild_areas, from the lowest to the highest levels.

const AREAS_DIR := "res://data/wild_areas"


static func load_areas(dir: String = AREAS_DIR) -> Array[WildAreaData]:
	var areas: Array[WildAreaData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			areas.append(load(path) as WildAreaData)
	areas.sort_custom(
		func(a: WildAreaData, b: WildAreaData) -> bool: return a.level_min < b.level_min
	)
	return areas
```

`core/wild/wild_config.gd`:

```gdscript
class_name WildConfig
extends Resource
## Tunable values of wild encounters (Obtaining beasts spec §3.2). Live values:
## data/wild_config.tres.

## The live values.
const PATH := "res://data/wild_config.tres"

## Chance for one wild beast instead of as many as the own team has.
@export_range(0.0, 1.0, 0.01) var single_chance: float = 0.4
## The level of a wild beast: the own average plus a random number from min to max.
@export_range(-50, 50) var level_offset_min: int = -2
@export_range(-50, 50) var level_offset_max: int = 1
## Share of its level that a wild beast gets on top (at least 1) when the own team has more beasts.
@export_range(0.0, 1.0, 0.01) var outnumbered_bonus: float = 0.1
```

`core/wild/wild_encounter.gd`:

```gdscript
class_name WildEncounter
extends RefCounted
## Rolls who appears in a wild area and builds the battle (Obtaining beasts spec §3.2, §3.3).

## How wild beasts play: a TrainerProfile that the team select does not offer.
const INSTINCT_PATH := "res://data/trainers/wild.tres"


## The wild beasts that the team [param own] (at least one beast) meets in [param area]. They are
## not in a collection yet and can have ailments.
static func roll(
	area: WildAreaData,
	own: Array[BeastInstance],
	rng: RandomNumberGenerator,
	config: WildConfig,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> Array[BeastInstance]:
	assert(not own.is_empty(), "A wild encounter needs an own team")
	var average := CollectionTeam.average_level_of(own)
	var count := 1 if rng.randf() < config.single_chance else own.size()
	var beasts: Array[BeastInstance] = []
	for i in count:
		var species := area.species[rng.randi_range(0, area.species.size() - 1)]
		var level := average + rng.randi_range(config.level_offset_min, config.level_offset_max)
		if count < own.size() and config.outnumbered_bonus > 0.0:
			level += maxi(1, roundi(level * config.outnumbered_bonus))
		level = clampi(level, area.level_min, area.level_max)
		beasts.append(
			BeastInstance.create(species, level, rng, stat_config, xp_config, genetics, true)
		)
	return beasts


## The battle of [param own] (commanded by the player) against [param wild], led by
## [param instinct].
static func to_battle_setup(
	area: WildAreaData,
	own: Array[BeastInstance],
	wild: Array[BeastInstance],
	instinct: TrainerProfile,
) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.individual_beasts = true
	setup.wild_area = area
	for beasts: Array[BeastInstance] in [own, wild]:
		var team := TeamSetup.new()
		for beast in beasts:
			team.members.append(TeamMember.of_beast(beast))
		setup.teams.append(team)
	setup.teams[1].trainer = instinct
	return setup


## Why the team [param own] cannot go into the wild; "" when it can.
static func team_problem(own: Array[BeastInstance]) -> String:
	if own.is_empty():
		return "Pick your team in the team select first"
	for beast in own:
		var needed := beast.species.get_loadout_size()
		if beast.get_loadout().size() != needed:
			return "%s needs %d abilities" % [beast.get_display_name(), needed]
	return ""
```

`data/wild_config.tres`:

```ini
[gd_resource type="Resource" script_class="WildConfig" format=3]

[ext_resource type="Script" path="res://core/wild/wild_config.gd" id="1_wild"]

[resource]
script = ExtResource("1_wild")
```

`data/trainers/wild.tres`:

```ini
[gd_resource type="Resource" script_class="TrainerProfile" format=3]

[ext_resource type="Script" path="res://core/ai/trainer_profile.gd" id="1_wild"]

[resource]
script = ExtResource("1_wild")
id = &"wild"
display_name = "Instinct"
decision_interval = 0.8
reaction_delay = 0.6
decision_quality = 0.4
special_chance = 0.45
dodge_chance = 0.25
focus_fire = false
manage_stances = false
```

The five areas in `data/wild_areas/<id>.tres` follow the table of spec §3.1 (`misty_forest`, `tidal_coast`,
`old_quarry`, `ember_peak`, `silent_ruins`).

`BattleSetup`: the area, also copied by `resolved`:

```gdscript
## The area of a wild battle (Obtaining beasts spec §3.3); null = a battle against a trainer. Not
## exported: wild battles are rolled, never stored in data/battles.
var wild_area: WildAreaData
```

`CollectionTeam.average_level` uses the new helper:

```gdscript
## The rounded average level of [param beasts]; 0 without beasts.
static func average_level_of(beasts: Array[BeastInstance]) -> int:
	var total := 0
	for beast in beasts:
		total += beast.level
	return roundi(float(total) / beasts.size()) if not beasts.is_empty() else 0
```

`BeastSpeciesData`, also used by `TeamSelection.get_fight_problem`:

```gdscript
## How many abilities a complete loadout has: MAX_SPECIALS, or the whole pool when it is smaller.
func get_loadout_size() -> int:
	return mini(MAX_SPECIALS, ability_pool.size())
```

`DataValidator`:

```gdscript
static func validate_wild_area(area: WildAreaData) -> Array[String]:
	var errors: Array[String] = []
	var label := "WildAreaData %s" % area.id
	if area.id == &"" or area.display_name.is_empty():
		errors.append("%s: needs an id and a display_name" % label)
	if area.level_min < StatFormula.MIN_LEVEL or area.level_max > StatFormula.MAX_LEVEL:
		errors.append("%s: levels must be 1-%d" % [label, StatFormula.MAX_LEVEL])
	if area.level_min > area.level_max:
		errors.append("%s: level_min must be at most level_max" % label)
	if area.species.is_empty():
		errors.append("%s: needs at least one species" % label)
	if area.species.has(null):
		errors.append("%s: has an empty species entry" % label)
	elif area.species.any(func(entry: BeastSpeciesData) -> bool: return entry.training_dummy):
		errors.append("%s: a training dummy is no wild beast" % label)
	if _has_duplicates(area.species):
		errors.append("%s: has the same species twice" % label)
	return errors


static func validate_wild_config(config: WildConfig) -> Array[String]:
	var errors: Array[String] = []
	if config.single_chance < 0.0 or config.single_chance > 1.0:
		errors.append("WildConfig: single_chance must be between 0 and 1")
	if config.level_offset_min > config.level_offset_max:
		errors.append("WildConfig: level_offset_min must be at most level_offset_max")
	if config.outnumbered_bonus < 0.0:
		errors.append("WildConfig: outnumbered_bonus must not be negative")
	return errors
```

- [ ] **Step 3: Tests pass; commit** `feat: roll wild encounters`

---

### Task 2: Wild battles

- [ ] **Step 1: Failing tests**

`tests/battle/test_wild_battle.gd`:

```gdscript
extends GutTest
## Tests for battles against wild beasts (Obtaining beasts spec §3.3): start, rewards, new
## encounter and the way back.

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://battle/battle_scene.tscn")
const FOREST := preload("res://data/wild_areas/misty_forest.tres")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("wild_battle")
	_targets = []
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke"], [1, 2], 10)
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.wild_area = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn() -> BattleScene:
	var scene: BattleScene = SCENE.instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


func _hud(scene: BattleScene) -> BattleHud:
	return scene.get_node("BattleHud")


func _win(scene: BattleScene) -> void:
	var manager: BattleManager = scene.get_node("BattleManager")
	for actor in manager.get_actors():
		if actor.state.team == 1:
			actor.state.apply_damage(999999)
	manager.battle_ended.emit(0)


func _wild_beasts(setup: BattleSetup) -> Array:
	return setup.teams[1].members.map(func(member: TeamMember) -> BeastInstance: return member.beast)


func test_a_wild_battle_fights_the_rolled_beasts() -> void:
	assert_true(GameSession.start_wild_battle(FOREST))
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	assert_same(GameSession.wild_area, FOREST)
	var rolled := GameSession.replay_setup
	var scene := await _spawn()
	var manager: BattleManager = scene.get_node("BattleManager")
	var wild := manager.get_actors().filter(func(a: BeastActor) -> bool: return a.state.team == 1)
	assert_eq(wild.size(), rolled.teams[1].members.size())
	assert_eq(wild[0].state.species.id, _wild_beasts(rolled)[0].species.id)
	assert_eq(wild[0].state.stats.level, _wild_beasts(rolled)[0].level)
	await wait_process_frames(1)
	assert_string_contains(
		(scene.get_node("HelpOverlay/StatusLabel") as Label).text, "Misty Forest"
	)


func test_the_trainer_battle_setup_stays() -> void:
	var trainer_battle := BattleSetup.new()
	GameSession.battle_setup = trainer_battle
	GameSession.start_wild_battle(FOREST)
	assert_same(GameSession.battle_setup, trainer_battle)


func test_no_wild_battle_without_a_team_or_a_save() -> void:
	GameSession.save_data.team.assign([0, 0])
	assert_false(GameSession.start_wild_battle(FOREST))
	GameSession.save_data = null
	assert_false(GameSession.start_wild_battle(FOREST))
	assert_eq(_targets, [])


func test_a_win_gives_xp_but_no_coins() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var before := beast.xp
	GameSession.start_wild_battle(FOREST)
	var scene := await _spawn()
	_win(scene)
	assert_gt(beast.xp, before)
	assert_eq(GameSession.save_data.inventory.get_coins(), 0)
	assert_false(_hud(scene).get_result_panel().get_reward_text().contains("coins"))
	assert_eq(GameSession.save_data.collection.size(), 2, "nobody joins by itself")


func test_restart_meets_new_beasts() -> void:
	GameSession.start_wild_battle(FOREST)
	var first := _wild_beasts(GameSession.replay_setup)
	var scene := await _spawn()
	var button := _hud(scene).get_restart_button()
	assert_string_contains(button.text, "New encounter")
	button.pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.BATTLE_SCENE])
	for beast: BeastInstance in _wild_beasts(GameSession.replay_setup):
		assert_false(first.has(beast))


func test_leaving_returns_to_the_wild_areas() -> void:
	GameSession.start_wild_battle(FOREST)
	var scene := await _spawn()
	var button := _hud(scene).get_team_select_button()
	assert_string_contains(button.text, "Wild areas")
	button.pressed.emit()
	assert_eq(_targets.back(), GameSession.WILD_SCENE)
	assert_same(GameSession.wild_area, FOREST, "the area stays picked")


func test_closing_the_save_forgets_the_area() -> void:
	GameSession.wild_area = FOREST
	GameSession.go_to_save_select()
	assert_null(GameSession.wild_area)
```

- [ ] **Step 2: Implement**

`GameSession`:

```gdscript
## Leaves the current scene for the wild areas (Obtaining beasts spec §6.1).
func go_to_wild() -> void:
	replay_setup = null
	_change_scene(WILD_SCENE)


## Starts a battle against newly rolled wild beasts of [param area]. [member battle_setup] stays, so
## the team select keeps its enemies. False when the save's own team cannot fight.
func start_wild_battle(area: WildAreaData) -> bool:
	if save_data == null:
		return false
	var own := CollectionTeam.present_beasts(save_data)
	if WildEncounter.team_problem(own) != "":
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var wild := WildEncounter.roll(
		area,
		own,
		rng,
		load(WildConfig.PATH) as WildConfig,
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
	wild_area = area
	var instinct := load(WildEncounter.INSTINCT_PATH) as TrainerProfile
	replay(WildEncounter.to_battle_setup(area, own, wild, instinct))
	return true
```

with `WILD_SCENE := "res://ui/wild/wild_screen.tscn"` and `var wild_area: WildAreaData` (the area picked last; null = none
yet; forgotten when the save is closed). `CollectionTeam`:

```gdscript
## The beasts of [param save]'s team without empty slots, in slot order.
static func present_beasts(save: SaveData) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for beast: BeastInstance in beasts_of(save, save.team.size()):
		if beast != null:
			beasts.append(beast)
	return beasts
```

`BattleScene`: with `_resolved.wild_area` set, `_restart` calls `start_wild_battle`, `_leave` calls `go_to_wild`, `_award` pays no
coins, the status line shows "Wild beasts: Misty Forest", and `BattleHud.show_wild_buttons()` renames the buttons of the
result panel to "New encounter" and "Wild areas". The help line names the keys accordingly.

- [ ] **Step 3: Tests pass; commit** `feat: battles against wild beasts`

---

### Task 3: The wild areas screen

- [ ] **Step 1: Failing tests**

`tests/ui/test_wild_screen.gd`:

```gdscript
extends GutTest
## Tests for WildScreen: areas, warning, team, seals, start and navigation (Obtaining beasts spec
## §6.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/wild/wild_screen.tscn")

var _targets := []
var _save: SaveData


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing.
	GameSession.active_slot = 0
	_targets = []
	_use_save(10)
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.wild_area = null
	GameSession.scene_changer = Callable()


func _use_save(level: int) -> void:
	_save = Fx.save_of(["glutschwinge", "dornranke", "felsbrecher"], [1, 2], level)
	GameSession.save_data = _save


func _spawn(window := Vector2(1152, 648)) -> WildScreen:
	var screen: WildScreen = SCENE.instantiate()
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func test_shows_every_area_with_levels() -> void:
	var screen := await _spawn()
	assert_string_contains(screen.get_card(&"misty_forest").get_text_shown(), "Misty Forest")
	assert_string_contains(screen.get_card(&"misty_forest").get_text_shown(), "Level 3–20")
	assert_string_contains(screen.get_card(&"silent_ruins").get_text_shown(), "Level 130–256")


func test_areas_above_the_team_warn_but_can_be_picked() -> void:
	var screen := await _spawn()
	assert_false(screen.get_card(&"misty_forest").is_warning_shown())
	assert_true(screen.get_card(&"tidal_coast").is_warning_shown(), "level 10 against 15")
	screen.get_card(&"tidal_coast").pressed.emit()
	assert_eq(screen.get_picked_area().id, &"tidal_coast")
	assert_false(screen.get_explore_button().disabled)


func test_the_fitting_area_is_picked_first() -> void:
	assert_eq((await _spawn()).get_picked_area().id, &"misty_forest")
	_use_save(60)
	assert_eq((await _spawn()).get_picked_area().id, &"old_quarry")
	_use_save(1)
	assert_eq((await _spawn()).get_picked_area().id, &"misty_forest", "below every area")


func test_the_last_picked_area_comes_back() -> void:
	(await _spawn()).get_card(&"ember_peak").pressed.emit()
	assert_eq((await _spawn()).get_picked_area().id, &"ember_peak")


func test_shows_team_seals_and_coins() -> void:
	_save.collection.find(1).nickname = "Glut"
	_save.inventory = Inventory.new(250, {&"cracked": 3})
	var screen := await _spawn()
	assert_eq(screen.get_team_names(), ["Glut", "Dornranke"])
	assert_string_contains(screen.get_goods_text(), "Coins: 250")
	assert_string_contains(screen.get_goods_text(), "Cracked Seal: 3")
	assert_string_contains(screen.get_goods_text(), "Royal Seal: 0")


func test_explore_starts_a_battle_in_the_picked_area() -> void:
	var screen := await _spawn()
	screen.get_card(&"tidal_coast").pressed.emit()
	screen.get_explore_button().pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	assert_eq(GameSession.replay_setup.wild_area.id, &"tidal_coast")


func test_without_a_team_nobody_can_explore() -> void:
	_save.team.assign([0, 0])
	var screen := await _spawn()
	assert_true(screen.get_explore_button().disabled)
	assert_string_contains(screen.get_problem_text(), "team select")


func test_the_mage_leads_back_here() -> void:
	(await _spawn()).get_mage_button().pressed.emit()
	GameSession.leave_mage()
	assert_eq(_targets, [GameSession.MAGE_SCENE, GameSession.WILD_SCENE])


func test_back_leads_to_the_team_select() -> void:
	(await _spawn()).get_back_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_everything_fits_into_the_window() -> void:
	_save.collection.find(1).nickname = "WWWWWWWWWWWWWWWW"
	for window: Vector2 in [Vector2(1152, 648), Vector2(1000, 600)]:
		var screen := await _spawn(window)
		var controls: Array[Control] = [
			screen.get_card(&"misty_forest"),
			screen.get_card(&"silent_ruins"),
			screen.get_mage_button(),
			screen.get_back_button(),
			screen.get_explore_button(),
		]
		for control in controls:
			var rect := control.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, window).encloses(rect), "%s %s" % [window, rect])
```

`tests/ui/test_team_select_flow.gd`: append

```gdscript
func test_the_wild_areas_keep_the_enemy_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_enemy_level_picker().value = 40
	screen.get_wild_button().pressed.emit()
	assert_eq(_targets, [GameSession.WILD_SCENE])
	screen.queue_free()
	GameSession.start_wild_battle(load("res://data/wild_areas/misty_forest.tres"))
	GameSession.wild_area = null
	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(int(again.get_enemy_level_picker().value), 40)
```

- [ ] **Step 2: Implement**

`ui/wild/wild_area_card.gd`:

```gdscript
class_name WildAreaCard
extends Button
## A wild area to pick (Obtaining beasts spec §6.1): name, levels, the portraits of its species and
## a warning when it is above the team. Pressed in while it is picked.

const SIZE := Vector2(200, 160)
const PORTRAIT_SIZE := 52
const WARNING_COLOR := Color(1.0, 0.6, 0.35)
const WARNING := "Stronger than your team"

var area: WildAreaData

var _labels: Array[Label] = []
var _warning: Label


## [param team_level]: the own average level; 0 (no team) never warns.
func setup(shown_area: WildAreaData, team_level: int) -> void:
	area = shown_area
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.add_child(_make_label(area.display_name, 18))
	box.add_child(_make_label("Level %d–%d" % [area.level_min, area.level_max], 14))
	var portraits := HBoxContainer.new()
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	portraits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for species in area.species:
		var portrait := PortraitFrame.new()
		portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
		portrait.show_species(species, true)
		portraits.add_child(portrait)
	box.add_child(portraits)
	_warning = _make_label(WARNING, 13)
	_warning.add_theme_color_override("font_color", WARNING_COLOR)
	# Transparent rather than hidden, so every card has the same layout.
	_warning.modulate.a = 1.0 if team_level > 0 and team_level < area.level_min else 0.0
	box.add_child(_warning)


func is_warning_shown() -> bool:
	return _warning.modulate.a > 0.0


## The texts of the card, one line each, without the warning.
func get_text_shown() -> String:
	return "%s\n%s" % [_labels[0].text, _labels[1].text]


func _make_label(text_shown: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_shown
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.append(label)
	return label
```

`ui/wild/wild_screen.gd`:

```gdscript
class_name WildScreen
extends Control
## The wild areas (Obtaining beasts spec §6.1): pick an area on the left; the own team, the seal
## stones and the coins on the right. "Explore" starts a battle against wild beasts, "Mage" sells
## seals, "Back (Esc)" returns to the team select, where the team is changed.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16
const AREA_COLUMNS := 3
const TEAM_COLUMNS := 2
const SIDE_WIDTH := 290

var _save: SaveData
var _areas: Array[WildAreaData] = []
var _own: Array[BeastInstance] = []
var _picked: WildAreaData
## WildAreaData id -> WildAreaCard.
var _cards := {}
var _team := GridContainer.new()
var _goods := Label.new()
var _problem := Label.new()
var _mage := Button.new()
var _back := Button.new()
var _explore := Button.new()


func _ready() -> void:
	_save = ActiveSave.of(
		self,
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
	_areas = WildAreaCatalog.load_areas()
	_own = CollectionTeam.present_beasts(_save)
	_build()
	_show_picked(_first_area())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func get_card(area_id: StringName) -> WildAreaCard:
	return _cards[area_id]


func get_picked_area() -> WildAreaData:
	return _picked


func get_team_names() -> Array:
	return _team.get_children().map(func(tile: RosterTile) -> String: return tile.get_title())


## The coins and seals, one line each.
func get_goods_text() -> String:
	return _goods.text


func get_problem_text() -> String:
	return _problem.text


func get_mage_button() -> Button:
	return _mage


func get_back_button() -> Button:
	return _back


func get_explore_button() -> Button:
	return _explore


## The area picked last, else the strongest one whose range has begun at the team's level.
func _first_area() -> WildAreaData:
	var session := _session()
	if session != null and session.wild_area != null:
		return session.wild_area
	var level := CollectionTeam.average_level_of(_own)
	var first := _areas[0]
	for area in _areas:
		if area.level_min <= level:
			first = area
	return first


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	columns.add_child(_build_areas())
	columns.add_child(_build_side())
	page.add_child(columns)
	var buttons := HBoxContainer.new()
	_back.text = "Back (Esc)"
	_back.pressed.connect(_on_back)
	_explore.text = "Explore"
	_explore.pressed.connect(_on_explore)
	for button: Button in [_back, _explore]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	page.add_child(buttons)


func _build_areas() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	column.add_child(_make_title("Wild areas"))
	var grid := GridContainer.new()
	grid.columns = AREA_COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var level := CollectionTeam.average_level_of(_own)
	for area in _areas:
		var card := WildAreaCard.new()
		card.setup(area, level)
		card.pressed.connect(_on_card_pressed.bind(area))
		grid.add_child(card)
		_cards[area.id] = card
	column.add_child(grid)
	return column


func _build_side() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = SIDE_WIDTH
	column.add_theme_constant_override("separation", 12)
	column.add_child(_make_title("Your team"))
	_team.columns = TEAM_COLUMNS
	for beast in _own:
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		# Only shows the beast: the team is changed in the team select.
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_team.add_child(tile)
	column.add_child(_team)
	_problem.text = WildEncounter.team_problem(_own)
	_problem.visible = not _problem.text.is_empty()
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.add_theme_color_override("font_color", WildAreaCard.WARNING_COLOR)
	column.add_child(_problem)
	_explore.disabled = _problem.visible
	column.add_child(_make_title("Seal stones"))
	var lines := PackedStringArray()
	for seal in SealCatalog.load_seals():
		lines.append("%s: %d" % [seal.display_name, _save.inventory.count_of(seal.id)])
	lines.append("Coins: %d" % _save.inventory.get_coins())
	_goods.text = "\n".join(lines)
	column.add_child(_goods)
	_mage.text = "Mage"
	_mage.focus_mode = Control.FOCUS_NONE
	_mage.pressed.connect(_on_mage)
	column.add_child(_mage)
	return column


func _make_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	return label


func _show_picked(area: WildAreaData) -> void:
	_picked = area
	for id: StringName in _cards:
		(_cards[id] as WildAreaCard).set_pressed_no_signal(id == area.id)


## Remembers the area for the next visit, as exploring does. Until then the area picked at first
## follows the team's level.
func _on_card_pressed(area: WildAreaData) -> void:
	_show_picked(area)
	var session := _session()
	if session != null:
		session.wild_area = area


func _session() -> Node:
	return get_node_or_null(ActiveSave.SESSION_PATH)


func _on_explore() -> void:
	var session := _session()
	if session != null:
		session.start_wild_battle(_picked)


func _on_mage() -> void:
	var session := _session()
	if session != null:
		session.go_to_mage(session.WILD_SCENE)


func _on_back() -> void:
	var session := _session()
	if session != null:
		session.go_to_team_select()
```

`ui/wild/wild_screen.tscn`:

```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://ui/wild/wild_screen.gd" id="1_screen"]

[node name="WildScreen" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_screen")
```

`TeamSelectScreen`: button "Wild areas" in one row with "Collection"; both save the team and keep the selection.

- [ ] **Step 3: Tests pass; commit** `feat: pick a wild area`

---

### Task 4: Final checks

- [ ] **Step 1:** Lint clean; full suite passes and grew by the new tests.
- [ ] **Step 2:** On a copy of a real save with real clicks: team select → wild areas → mage → back → explore → win → new
  encounter → leave → team select. Screenshots at 1152×648 and 1000×600. Never touch the real save.
- [ ] **Step 3:** A fresh subagent reviews the branch against the spec; fix what is confirmed.
- [ ] **Step 4:** Summarize, ask the user to test, and wait for approval before merging and ticking "Wild encounters"
  in `ROADMAP.md`.
