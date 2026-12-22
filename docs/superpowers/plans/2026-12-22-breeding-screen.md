# Breeding Screen Implementation Plan (Cycle 3.3, item 5)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player breeds in the game: pick a pair, see who fits and why not, lay an egg, watch the time, hatch
it and meet the new beast.

**Architecture:** `BreedingPair` (pure logic) holds the picks. Three panels only show data and emit signals:
`BeastListPanel` (reused from the collection), `PairPanel` and `EggPanel`; `HatchedDialog` presents the child.
`BreedingScreen` is the only place that changes the save, and saves after every change, like
`CollectionScreen`.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-22-breeding-design.md` §3.3, §3.4, §7, §9.1, §9.2, §10 item 5, §11.

---

## Conventions for every task

- Branch: `feature/breeding-screen`, created from `development`.
- One test script: `./scripts/test.ps1 -gselect=<script name>`; all: `./scripts/test.ps1`. GUT exits with 0
  even when a test script does not load: always check the number of tests, too.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). Lines up to 100 characters, at most 20 public methods per file.
- TDD; LF, tabs, UTF-8; commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge. Never stage
  `Tribal_Atlas_Monsters.png.import`.

## Design decisions (made while planning)

- **Picking:** a click picks a beast, a second click drops it. With two beasts picked, a click on a third one
  that fits the first replaces the second.
- **The list is the collection's list** with two columns, the sex and the reason why a beast is blocked. It
  keeps its tiles while picking, because every portrait renders its own 3D world.
- **An egg shows its species (the mother's) and its parents, never the child.** Sex, IVs and looks are a
  surprise until it hatches.
- **The time comes from `BreedingScreen.clock`**, a Callable that tests replace. A timer updates the eggs every
  second and also corrects a clock that was set back while the screen is open.
- **`ActiveSave`** holds "load the session's save, or roll an unsaved one" and "autosave", which
  `CollectionScreen` had and `BreedingScreen` needs, too.
- **The debug button "Finish eggs"** is in the collection's debug tools (spec §9.2) and sets `laid_at` to 0.

## File map

| File | Change |
|---|---|
| `core/breeding/breeding_pair.gd` | **new**: `BreedingPair` |
| `core/breeding/breeding_rules.gd`, `core/breeding/kinship.gd` | texts for reasons and parents |
| `ui/team_select/roster_tile.gd`, `ui/collection/beast_list_panel.gd` | notes, blocked beasts, several picks |
| `ui/breeding/beast_summary.gd`, `pair_panel.gd`, `egg_panel.gd`, `hatched_dialog.gd` | **new**: panels |
| `ui/active_save.gd` | **new**: `ActiveSave` |
| `ui/breeding/breeding_screen.gd`, `breeding_screen.tscn` | **new**: the screen |
| `battle/session/game_session.gd` | `go_to_breeding` |
| `ui/collection/*` | button "Breeding", parents, "Finish eggs" |

---

### Task 1: Picking a pair

- [ ] **Step 1: Failing tests**

`tests/unit/breeding/test_breeding_pair.gd`:

```gdscript
extends GutTest
## Tests for BreedingPair, the picks on the breeding screen (Breeding spec §3.3, §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const P = BreedingRules.Problem
const NOBODY: Array[int] = []

var _pair: BreedingPair
var _dragon: BeastInstance
var _fish: BeastInstance
var _robot: BeastInstance
var _rock: BeastInstance


func before_each() -> void:
	_pair = BreedingPair.new()
	var beasts := (
		Fx.save_of(["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher"], []).collection
	)
	_dragon = beasts.find(1)
	_fish = beasts.find(2)
	_robot = beasts.find(3)
	_rock = beasts.find(4)
	_dragon.sex = Sex.Type.MALE
	_fish.sex = Sex.Type.FEMALE


func test_a_click_picks_and_a_second_click_drops() -> void:
	_pair.toggle(_dragon)
	assert_same(_pair.first, _dragon)
	assert_false(_pair.is_complete())
	_pair.toggle(_fish)
	assert_true(_pair.is_complete())
	_pair.toggle(_fish)
	assert_null(_pair.second)
	_pair.toggle(_dragon)
	assert_null(_pair.first)


func test_dropping_the_first_moves_the_second_up() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.toggle(_dragon)
	assert_same(_pair.first, _fish)
	assert_null(_pair.second)


func test_a_third_beast_replaces_the_second() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.toggle(_robot)
	assert_same(_pair.first, _dragon)
	assert_same(_pair.second, _robot)


func test_only_bound_beasts_are_blocked_before_the_first_pick() -> void:
	assert_eq(_pair.problem_of(_dragon, NOBODY), P.NONE)
	assert_eq(_pair.problem_of(_dragon, [1]), P.BOUND)


func test_others_must_fit_the_first() -> void:
	_pair.toggle(_dragon)
	assert_eq(_pair.problem_of(_dragon, NOBODY), P.NONE, "a picked beast can be dropped")
	assert_eq(_pair.problem_of(_fish, NOBODY), P.NONE)
	assert_eq(_pair.problem_of(_rock, NOBODY), P.NO_COMMON_GROUP)
	_fish.sex = Sex.Type.MALE
	assert_eq(_pair.problem_of(_fish, NOBODY), P.SAME_SEX)


func test_roles() -> void:
	assert_null(_pair.get_mother())
	_pair.toggle(_dragon)
	assert_null(_pair.get_mother())
	_pair.toggle(_fish)
	assert_same(_pair.get_mother(), _fish)
	assert_same(_pair.get_father(), _dragon)
	assert_false(_pair.can_swap())


func test_two_genderless_beasts_can_swap_roles() -> void:
	_pair.toggle(_robot)
	_pair.toggle(_rock)
	assert_true(_pair.can_swap())
	assert_same(_pair.get_mother(), _robot)
	_pair.swap()
	assert_same(_pair.get_mother(), _rock)
	assert_same(_pair.get_father(), _robot)


func test_related() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	assert_false(_pair.is_related())
	_fish.mother_id = _dragon.id
	assert_true(_pair.is_related())


func test_clear() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.clear()
	assert_null(_pair.first)
	assert_null(_pair.second)
	assert_eq(_pair.get_ids(), NOBODY)
```

`tests/unit/breeding/test_breeding_rules.gd`, append:

```gdscript
func test_every_problem_has_a_text() -> void:
	assert_eq(BreedingRules.describe(P.NONE), "")
	assert_eq(BreedingRules.describe(P.BOUND), "Has an egg")
	for problem: int in [P.SAME_BEAST, P.NO_COMMON_GROUP, P.SAME_SEX]:
		assert_ne(BreedingRules.describe(problem), "")
```

`tests/unit/breeding/test_kinship.gd`, append:

```gdscript
func test_the_parents_are_named() -> void:
	var collection := Collection.new()
	var mother := BeastInstance.new()
	mother.nickname = "Glut"
	collection.add(mother)
	var child := BeastInstance.new()
	assert_eq(Kinship.describe_parents(child, collection), "Parents: unknown")
	child.mother_id = mother.id
	child.father_id = 77
	assert_eq(Kinship.describe_parents(child, collection), "Mother: Glut · Father: released")
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`core/breeding/breeding_pair.gd`:

```gdscript
class_name BreedingPair
extends RefCounted
## The beasts picked on the breeding screen (Breeding spec §3.3, §9.1): who can still be picked,
## who becomes the mother and whether the two are related.

## The beast picked first; null = none.
var first: BeastInstance
## Only set while [member first] is.
var second: BeastInstance


## Picks [param beast], or drops it when it is picked already. With two beasts picked, a third one
## replaces the second.
func toggle(beast: BeastInstance) -> void:
	if beast == first:
		first = second
		second = null
	elif beast == second:
		second = null
	elif first == null:
		first = beast
	else:
		second = beast


func clear() -> void:
	first = null
	second = null


func is_complete() -> bool:
	return first != null and second != null


## The ids of the picked beasts.
func get_ids() -> Array[int]:
	var ids: Array[int] = []
	for beast: BeastInstance in [first, second]:
		if beast != null:
			ids.append(beast.id)
	return ids


## Why [param beast] cannot be picked: it is bound or does not fit the first beast. NONE for a
## picked beast, so it can be dropped. [param bound_ids]: see SaveData.get_bound_ids.
func problem_of(beast: BeastInstance, bound_ids: Array[int]) -> BreedingRules.Problem:
	if beast == first or beast == second:
		return BreedingRules.Problem.NONE
	if first != null:
		return BreedingRules.check(first, beast, bound_ids)
	if bound_ids.has(beast.id):
		return BreedingRules.Problem.BOUND
	return BreedingRules.Problem.NONE


## Null while the pair is not complete.
func get_mother() -> BeastInstance:
	return BreedingRules.mother_of(first, second) if is_complete() else null


## Null while the pair is not complete.
func get_father() -> BeastInstance:
	if not is_complete():
		return null
	return second if get_mother() == first else first


## Whether the player can choose the mother: both beasts are genderless.
func can_swap() -> bool:
	return is_complete() and first.sex == Sex.Type.NONE and second.sex == Sex.Type.NONE


func swap() -> void:
	var old_first := first
	first = second
	second = old_first


func is_related() -> bool:
	return is_complete() and Kinship.are_related(first, second)
```

`core/breeding/breeding_rules.gd`, below the enum:

```gdscript
const _REASONS := {
	Problem.SAME_BEAST: "Same beast",
	Problem.BOUND: "Has an egg",
	Problem.NO_COMMON_GROUP: "No shared group",
	Problem.SAME_SEX: "Same sex",
}
```

and at the end:

```gdscript
## A short reason for the player; "" for NONE.
static func describe(problem: Problem) -> String:
	return _REASONS.get(problem, "")
```

`core/breeding/kinship.gd`, before `_family`:

```gdscript
## "Mother: Glut · Father: released", or "Parents: unknown" when neither is known (spec §9.2).
static func describe_parents(beast: BeastInstance, collection: Collection) -> String:
	if beast.mother_id == 0 and beast.father_id == 0:
		return "Parents: unknown"
	return (
		"Mother: %s · Father: %s"
		% [ancestor_name(beast.mother_id, collection), ancestor_name(beast.father_id, collection)]
	)


## The name of the beast with [param id]; "unknown" for 0, "released" when it is not in
## [param collection].
static func ancestor_name(id: int, collection: Collection) -> String:
	if id == 0:
		return "unknown"
	var beast := collection.find(id)
	return beast.get_display_name() if beast != null else "released"
```

- [ ] **Step 4: Tests pass; commit** `feat: pick a breeding pair`

---

### Task 2: The panels

- [ ] **Step 1: Failing tests**

`tests/ui/test_beast_list_panel.gd`, append:

```gdscript
func test_blocked_beasts_are_dimmed_and_say_why() -> void:
	_panel.set_blocked({3: "Same sex"})
	assert_true(_panel.get_tile(3).disabled)
	assert_string_ends_with(_panel.get_tile(3).get_detail(), "\nSame sex")
	assert_false(_panel.get_tile(2).disabled)
	_panel.get_sort_picker().select(CollectionSort.Order.SPECIES)
	_panel.get_sort_picker().item_selected.emit(CollectionSort.Order.SPECIES)
	assert_true(_panel.get_tile(3).disabled, "also after sorting")
	_panel.set_blocked({})
	assert_false(_panel.get_tile(3).disabled)
	assert_false(_panel.get_tile(3).get_detail().contains("Same sex"))


func test_several_beasts_can_be_pressed_in() -> void:
	_panel.select_all([1, 3])
	assert_true(_panel.get_tile(1).button_pressed)
	assert_true(_panel.get_tile(3).button_pressed)
	assert_false(_panel.get_tile(2).button_pressed)


func test_the_sex_is_shown_when_asked() -> void:
	assert_false(_panel.get_tile(2).get_detail().contains("Genderless"))
	_panel.show_sex = true
	_panel.show_beasts(_save.collection.get_beasts(), [])
	assert_string_contains(_panel.get_tile(2).get_detail(), "Genderless")
```

`tests/ui/test_breeding_panels.gd`:

```gdscript
extends GutTest
## Tests for BeastSummary, PairPanel, EggPanel and HatchedDialog (Breeding spec §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")

var _config: StatConfig
var _save: SaveData
var _dragon: BeastInstance
var _fish: BeastInstance


func before_each() -> void:
	_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_save = Fx.save_of(["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher"], [1, 0])
	_dragon = _save.collection.find(1)
	_fish = _save.collection.find(2)
	_dragon.sex = Sex.Type.MALE
	_fish.sex = Sex.Type.FEMALE


func _pair_panel() -> PairPanel:
	var panel := PairPanel.new()
	panel.setup(_config)
	add_child_autofree(panel)
	return panel


func _pair(first_id: int, second_id: int) -> BreedingPair:
	var pair := BreedingPair.new()
	for id: int in [first_id, second_id]:
		if id != 0:
			pair.toggle(_save.collection.find(id))
	return pair


func _egg(mother: BeastInstance, father: BeastInstance, laid_at: int) -> Egg:
	var child := BeastInstance.new()
	child.species = mother.species
	Kinship.set_parents(child, mother, father)
	return Egg.new(child, laid_at)


func test_a_summary_shows_the_beast() -> void:
	var summary := BeastSummary.new()
	summary.setup(_config)
	add_child_autofree(summary)
	_fish.nickname = "Flosse"
	Genes.make_defective(_fish, Stat.Type.SPEED, 1)
	summary.show_beast(_fish, "Mother")
	assert_eq(summary.get_role(), "Mother")
	assert_eq(summary.get_title(), "Flosse")
	for part: String in ["Gezeitenschlund", "Female", "Level 5", "Size"]:
		assert_string_contains(summary.get_info(), part)
	for stat in Stat.all():
		assert_eq(summary.get_iv_text(stat), str(_fish.get_ivs()[stat]))
	assert_eq(summary.get_ailment_text(), "Lame Leg: Speed −10 %")
	assert_not_null(summary.get_portrait())
	summary.show_hint("Pick a beast")
	assert_eq(summary.get_title(), "Pick a beast")
	assert_eq(summary.get_info(), "")
	assert_eq(summary.get_ailment_text(), "")
	assert_null(summary.get_portrait())


func test_an_incomplete_pair_cannot_breed() -> void:
	var panel := _pair_panel()
	for pair: BreedingPair in [_pair(0, 0), _pair(1, 0)]:
		panel.show_pair(pair)
		assert_true(panel.get_breed_button().disabled)
		assert_false(panel.get_swap_button().visible)
		assert_eq(panel.get_child_text(), "")
		assert_eq(panel.get_warning(), "")
	assert_eq(panel.get_summary(0).get_title(), "Glutschwinge")


func test_a_pair_shows_roles_and_child() -> void:
	var panel := _pair_panel()
	panel.show_pair(_pair(1, 2))
	assert_eq(panel.get_summary(0).get_role(), "Mother")
	assert_eq(panel.get_summary(0).get_title(), "Gezeitenschlund")
	assert_eq(panel.get_summary(1).get_role(), "Father")
	assert_eq(panel.get_child_text(), "Child: Gezeitenschlund")
	assert_eq(panel.get_warning(), "")
	assert_false(panel.get_breed_button().disabled)
	assert_false(panel.get_swap_button().visible)
	watch_signals(panel)
	panel.get_breed_button().pressed.emit()
	assert_signal_emitted(panel, "breed_requested")


func test_relatives_cause_a_warning() -> void:
	_fish.father_id = 1
	var panel := _pair_panel()
	panel.show_pair(_pair(1, 2))
	assert_eq(panel.get_warning(), "Closely related: higher risk of ailments")
	assert_false(panel.get_breed_button().disabled, "a warning only")


func test_two_genderless_beasts_offer_swap() -> void:
	var panel := _pair_panel()
	panel.show_pair(_pair(3, 4))
	assert_true(panel.get_swap_button().visible)
	watch_signals(panel)
	panel.get_swap_button().pressed.emit()
	assert_signal_emitted(panel, "swap_requested")


func test_time_format() -> void:
	assert_eq(EggPanel.format_time(3600), "1:00:00")
	assert_eq(EggPanel.format_time(3599), "59:59")
	assert_eq(EggPanel.format_time(61), "1:01")
	assert_eq(EggPanel.format_time(5), "0:05")


func test_eggs_count_down_and_hatch() -> void:
	var panel := EggPanel.new()
	panel.setup(GeneticsConfig.new())
	add_child_autofree(panel)
	var eggs: Array[Egg] = []
	panel.show_eggs(eggs, _save.collection, 0)
	assert_true(panel.is_empty_note_visible())
	eggs.append(_egg(_fish, _dragon, 1000))
	eggs.append(_egg(_save.collection.find(3), _save.collection.find(4), 2000))
	panel.show_eggs(eggs, _save.collection, 2000)
	assert_false(panel.is_empty_note_visible())
	assert_eq(panel.get_title(0), "Gezeitenschlund egg")
	assert_eq(panel.get_parents_text(0), "Gezeitenschlund × Glutschwinge")
	assert_eq(panel.get_time_text(0), "43:20")
	assert_false(panel.get_hatch_button(0).visible)
	panel.update_time(4600)
	assert_eq(panel.get_time_text(0), "Ready to hatch")
	assert_true(panel.get_hatch_button(0).visible)
	assert_false(panel.get_hatch_button(1).visible)
	watch_signals(panel)
	panel.get_hatch_button(0).pressed.emit()
	assert_signal_emitted_with_parameters(panel, "hatch_requested", [eggs[0]])


func test_the_dialog_presents_the_new_beast() -> void:
	var dialog := HatchedDialog.new()
	dialog.setup(_config)
	add_child_autofree(dialog)
	assert_false(dialog.visible)
	dialog.present(_fish)
	assert_true(dialog.visible)
	assert_eq(dialog.get_summary().get_title(), "Gezeitenschlund")
	dialog.get_close_button().pressed.emit()
	assert_false(dialog.visible)
	assert_null(dialog.get_summary().get_portrait(), "stops rendering")
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`ui/team_select/roster_tile.gd`: `var _note := ""` and, below `add_detail_line`:

```gdscript
## Shows [param note] as the last line, in place of the previous note; "" removes it.
func set_note(note: String) -> void:
	if not _note.is_empty():
		_detail.text = _detail.text.trim_suffix("\n" + _note)
	_note = note
	if not note.is_empty():
		_detail.text += "\n" + note
```

`ui/collection/beast_list_panel.gd`: options and state in place of the constants `COLUMNS` and
`TILE_EXTRA_HEIGHT` and of `_selected_id`:

```gdscript
## Tiles per row. Set the options before [method show_beasts].
var columns := 3
## Whether every tile names the sex of its beast.
var show_sex := false
## Added to the roster tile height: a tile can carry a wrapped detail line (species and level) plus
## marks below it, and a Button does not grow for its children.
var tile_extra_height := 28
```

```gdscript
var _selected_ids: Array[int] = []
## Beast id -> why it cannot be picked.
var _blocked := {}
```

```gdscript
## Presses in the tile of [param beast_id]; 0 = no tile.
func select(beast_id: int) -> void:
	select_all([beast_id])


## Presses in exactly the tiles of [param beast_ids].
func select_all(beast_ids: Array[int]) -> void:
	_selected_ids = beast_ids.duplicate()
	for id: int in _tiles:
		(_tiles[id] as RosterTile).set_pressed_no_signal(_selected_ids.has(id))


## Dims the beasts in [param reasons] (beast id -> reason) and shows their reason; all others can
## be picked.
func set_blocked(reasons: Dictionary) -> void:
	_blocked = reasons.duplicate()
	for id: int in _tiles:
		var reason: String = _blocked.get(id, "")
		(_tiles[id] as RosterTile).set_note(reason)
		(_tiles[id] as RosterTile).set_available(reason.is_empty())
```

In `_rebuild`: `_grid.columns = columns`, the tile height uses `tile_extra_height`, before the team mark

```gdscript
		if show_sex:
			tile.add_detail_line(Sex.display_name(beast.sex))
```

and the end is `select_all(_selected_ids)` and `set_blocked(_blocked)`.

`ui/breeding/beast_summary.gd`:

```gdscript
class_name BeastSummary
extends VBoxContainer
## One beast at a glance (Breeding spec §9.1): role, portrait, name, species, sex, level, size and
## colour, ailments and the nine IVs. Used for both parents and for a hatched beast.

const PORTRAIT_SIZE := 112

var _stat_config: StatConfig
var _role := Label.new()
var _portrait := PortraitFrame.new()
var _title := Label.new()
var _info := Label.new()
var _ailments := Label.new()
var _ivs := GridContainer.new()
## In Stat.Type order.
var _iv_labels: Array[Label] = []


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title.add_theme_font_size_override("font_size", 18)
	_info.add_theme_font_size_override("font_size", 14)
	_ailments.add_theme_font_size_override("font_size", 14)
	_ailments.add_theme_color_override("font_color", BeastDetailPanel.AILMENT_COLOR)
	add_child(_role)
	add_child(_portrait)
	for label: Label in [_role, _title, _info, _ailments]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if label != _role:
			add_child(label)
	_ivs.columns = 2
	_ivs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ivs.add_theme_constant_override("h_separation", 16)
	for stat in Stat.all():
		var stat_name := Label.new()
		stat_name.text = "%s IV" % Stat.display_name(stat)
		_ivs.add_child(stat_name)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ivs.add_child(value)
		_iv_labels.append(value)
	add_child(_ivs)


## [param stat_config]: the penalty in the ailment texts. Call before show_beast.
func setup(stat_config: StatConfig) -> void:
	_stat_config = stat_config


## [param role]: a line above the portrait, e.g. "Mother".
func show_beast(beast: BeastInstance, role: String = "", look_right: bool = true) -> void:
	assert(_stat_config != null, "Call setup first")
	_role.text = role
	_portrait.show_beast(beast, look_right)
	_title.text = beast.get_display_name()
	_info.text = (
		"%s · %s · Level %d\n%s"
		% [
			beast.species.display_name,
			Sex.display_name(beast.sex),
			beast.level,
			BeastModel.appearance_of(beast.genome).describe(),
		]
	)
	_ailments.text = "\n".join(Ailments.describe(beast.get_defects(), _stat_config))
	_ailments.visible = not _ailments.text.is_empty()
	var ivs := beast.get_ivs()
	for stat in Stat.all():
		_iv_labels[stat].text = str(ivs[stat])
	_ivs.visible = true


## Shows only [param hint], no beast.
func show_hint(hint: String) -> void:
	_role.text = ""
	_portrait.clear()
	_title.text = hint
	_info.text = ""
	_ailments.text = ""
	_ailments.visible = false
	_ivs.visible = false


func get_role() -> String:
	return _role.text


func get_title() -> String:
	return _title.text


func get_info() -> String:
	return _info.text


func get_ailment_text() -> String:
	return _ailments.text


func get_iv_text(stat: int) -> String:
	return _iv_labels[stat].text


## Null while only a hint is shown.
func get_portrait() -> BeastPortrait:
	return _portrait.get_portrait()
```

`ui/breeding/pair_panel.gd`:

```gdscript
class_name PairPanel
extends VBoxContainer
## The middle of the breeding screen (Breeding spec §9.1): the picked pair, the species of the
## child, the warning for relatives, "Swap" and "Breed". Shows data only.

signal breed_requested
## Two genderless parents exchange their roles.
signal swap_requested

const RELATED_WARNING := "Closely related: higher risk of ailments"
const WARNING_COLOR := Color(1.0, 0.75, 0.3)
const HINT_FIRST := "Pick two beasts"
const HINT_SECOND := "Pick a partner"

## Mother and father once the pair is complete.
var _summaries: Array[BeastSummary] = [BeastSummary.new(), BeastSummary.new()]
var _child := Label.new()
var _warning := Label.new()
var _swap := Button.new()
var _breed := Button.new()


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Breeding pair"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	# Scrolls when the window is low, so the buttons stay visible.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var parents := HBoxContainer.new()
	parents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parents.add_theme_constant_override("separation", 16)
	for summary in _summaries:
		parents.add_child(summary)
	scroll.add_child(parents)
	add_child(scroll)
	_warning.add_theme_color_override("font_color", WARNING_COLOR)
	for label: Label in [_child, _warning]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	var buttons := HBoxContainer.new()
	_swap.text = "Swap"
	_swap.tooltip_text = "Exchange mother and father"
	_swap.pressed.connect(func() -> void: swap_requested.emit())
	_breed.text = "Breed"
	_breed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_breed.pressed.connect(func() -> void: breed_requested.emit())
	for button: Button in [_swap, _breed]:
		button.focus_mode = Control.FOCUS_NONE
		buttons.add_child(button)
	add_child(buttons)


## Call before show_pair.
func setup(stat_config: StatConfig) -> void:
	for summary in _summaries:
		summary.setup(stat_config)


func show_pair(pair: BreedingPair) -> void:
	var complete := pair.is_complete()
	if complete:
		_summaries[0].show_beast(pair.get_mother(), "Mother")
		_summaries[1].show_beast(pair.get_father(), "Father", false)
	elif pair.first != null:
		_summaries[0].show_beast(pair.first)
		_summaries[1].show_hint(HINT_SECOND)
	else:
		_summaries[0].show_hint(HINT_FIRST)
		_summaries[1].show_hint("")
	_child.text = "Child: %s" % pair.get_mother().species.display_name if complete else ""
	_warning.text = RELATED_WARNING if pair.is_related() else ""
	_warning.visible = pair.is_related()
	_swap.visible = pair.can_swap()
	_breed.disabled = not complete


## 0 = left (the mother of a complete pair), 1 = right.
func get_summary(index: int) -> BeastSummary:
	return _summaries[index]


func get_child_text() -> String:
	return _child.text


func get_warning() -> String:
	return _warning.text


func get_swap_button() -> Button:
	return _swap


func get_breed_button() -> Button:
	return _breed
```

`ui/breeding/egg_panel.gd`:

```gdscript
class_name EggPanel
extends VBoxContainer
## The right side of the breeding screen (Breeding spec §9.1): every egg with its species, its
## parents and the remaining time, or "Hatch" once it is ready. It never tells anything else about
## the child. Shows data only.

signal hatch_requested(egg: Egg)

const READY_TEXT := "Ready to hatch"

var _genetics: GeneticsConfig
var _eggs: Array[Egg] = []
## Per egg: {title, parents, time: Label, hatch: Button}.
var _rows: Array[Dictionary] = []
var _list := VBoxContainer.new()
var _empty := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Eggs"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	_empty.text = "No eggs"
	add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	add_child(scroll)


## "1:00:00", "59:59" or "0:05" for [param seconds].
static func format_time(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := seconds / 60 % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds % 60]
	return "%d:%02d" % [minutes, seconds % 60]


## [param genetics]: the incubation time. Call before show_eggs.
func setup(genetics: GeneticsConfig) -> void:
	_genetics = genetics


## Lists [param eggs]; [param collection] names the parents, [param now] is the Unix time.
func show_eggs(eggs: Array[Egg], collection: Collection, now: int) -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_eggs = eggs.duplicate()
	for egg in _eggs:
		_add_row(egg, collection)
	_empty.visible = _eggs.is_empty()
	update_time(now)


## Updates the remaining times only.
func update_time(now: int) -> void:
	for index in _eggs.size():
		var left := _eggs[index].remaining_seconds(now, _genetics)
		(_rows[index]["time"] as Label).text = format_time(left) if left > 0 else READY_TEXT
		(_rows[index]["hatch"] as Button).visible = left == 0


func is_empty_note_visible() -> bool:
	return _empty.visible


func get_title(index: int) -> String:
	return (_rows[index]["title"] as Label).text


func get_parents_text(index: int) -> String:
	return (_rows[index]["parents"] as Label).text


func get_time_text(index: int) -> String:
	return (_rows[index]["time"] as Label).text


func get_hatch_button(index: int) -> Button:
	return _rows[index]["hatch"]


func _add_row(egg: Egg, collection: Collection) -> void:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	var row := {"title": Label.new(), "parents": Label.new(), "time": Label.new()}
	(row["title"] as Label).text = "%s egg" % egg.child.species.display_name
	(row["parents"] as Label).text = (
		"%s × %s"
		% [
			Kinship.ancestor_name(egg.child.mother_id, collection),
			Kinship.ancestor_name(egg.child.father_id, collection),
		]
	)
	(row["parents"] as Label).add_theme_font_size_override("font_size", 14)
	for label: Label in row.values():
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	var hatch := Button.new()
	hatch.text = "Hatch"
	hatch.focus_mode = Control.FOCUS_NONE
	hatch.pressed.connect(func() -> void: hatch_requested.emit(egg))
	box.add_child(hatch)
	row["hatch"] = hatch
	_rows.append(row)
	_list.add_child(panel)
```

`ui/breeding/hatched_dialog.gd`:

```gdscript
class_name HatchedDialog
extends Control
## Presents a newly hatched beast on top of the breeding screen (Breeding spec §9.1).

const DIM := Color(0.0, 0.0, 0.0, 0.7)
const WIDTH := 360
const INSET := 16

var _summary := BeastSummary.new()
var _close := Button.new()


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, INSET)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	var title := Label.new()
	title.text = "A beast has hatched!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	box.add_child(_summary)
	_close.text = "Continue (Esc)"
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(close)
	box.add_child(_close)


## Call before present.
func setup(stat_config: StatConfig) -> void:
	_summary.setup(stat_config)


func present(beast: BeastInstance) -> void:
	_summary.show_beast(beast)
	visible = true


func close() -> void:
	visible = false
	_summary.show_hint("")


func get_summary() -> BeastSummary:
	return _summary


func get_close_button() -> Button:
	return _close
```

- [ ] **Step 4: Tests pass** (also `test_collection_*`, `test_beast_tiles`, `test_slot_card`); commit
  `feat: panels for pairs, eggs and hatched beasts`

---

### Task 3: The screen

- [ ] **Step 1: Failing tests**

`tests/ui/test_breeding_screen.gd`:

```gdscript
extends GutTest
## Tests for BreedingScreen: pick, breed, wait, hatch, autosave, navigation (Breeding spec §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/breeding/breeding_screen.tscn")
const START := 100000

var _dir := ""
var _original_slots: SaveSlots
var _save: SaveData
var _targets := []
var _now := START


func before_each() -> void:
	_dir = Fx.temp_dir("breeding")
	_now = START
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
	_save = Fx.save_of(
		["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher", "dornranke"], [1, 0]
	)
	_save.collection.find(1).sex = Sex.Type.MALE
	_save.collection.find(2).sex = Sex.Type.FEMALE
	_save.collection.find(5).sex = Sex.Type.FEMALE
	GameSession.save_data = _save
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn(window := Vector2(1152, 648)) -> BreedingScreen:
	var screen: BreedingScreen = SCENE.instantiate()
	screen.clock = func() -> int: return _now
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func _click(screen: BreedingScreen, id: int) -> void:
	screen.get_list().get_tile(id).pressed.emit()


func _breed(screen: BreedingScreen, first: int, second: int) -> void:
	_click(screen, first)
	_click(screen, second)
	screen.get_pair_panel().get_breed_button().pressed.emit()


func _saved() -> SaveData:
	return GameSession.slots.load_save(1)


func _press_esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	Input.action_release("ui_cancel")


func test_opens_with_all_beasts_and_no_pair() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), 5)
	assert_string_contains(screen.get_list().get_tile(1).get_detail(), "Male")
	assert_false(screen.get_list().get_tile(1).disabled, "team members can breed")
	assert_true(screen.get_pair_panel().get_breed_button().disabled)
	assert_true(screen.get_egg_panel().is_empty_note_visible())


func test_after_the_first_pick_beasts_that_do_not_fit_are_blocked() -> void:
	_save.collection.find(5).species = _save.collection.find(2).species
	var screen := await _spawn()
	_click(screen, 2)
	var list := screen.get_list()
	assert_true(list.get_tile(2).button_pressed)
	assert_false(list.get_tile(1).disabled)
	assert_true(list.get_tile(4).disabled)
	assert_string_ends_with(list.get_tile(4).get_detail(), "No shared group")
	assert_true(list.get_tile(5).disabled)
	assert_string_ends_with(list.get_tile(5).get_detail(), "Same sex")
	_click(screen, 2)
	assert_false(list.get_tile(4).disabled, "nothing is picked any more")
	assert_false(list.get_tile(2).button_pressed)


func test_breeding_lays_and_saves_an_egg() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	assert_eq(_save.eggs.size(), 1)
	assert_eq(_save.eggs[0].laid_at, START)
	assert_eq(_saved().get_bound_ids(), [2, 1] as Array[int])
	assert_eq(screen.get_egg_panel().get_title(0), "Gezeitenschlund egg")
	assert_eq(screen.get_egg_panel().get_time_text(0), "1:00:00")
	assert_true(screen.get_pair_panel().get_breed_button().disabled, "the picks are cleared")
	for id: int in [1, 2]:
		var tile := screen.get_list().get_tile(id)
		assert_true(tile.disabled)
		assert_false(tile.button_pressed)
		assert_string_ends_with(tile.get_detail(), "Has an egg")


func test_an_egg_hatches_after_its_time() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now += 3599
	screen.tick()
	assert_eq(screen.get_egg_panel().get_time_text(0), "0:01")
	_now += 1
	screen.tick()
	screen.get_egg_panel().get_hatch_button(0).pressed.emit()
	assert_eq(_save.eggs.size(), 0)
	assert_eq(_save.collection.size(), 6)
	assert_eq(_saved().collection.size(), 6)
	assert_not_null(screen.get_list().get_tile(6))
	assert_false(screen.get_list().get_tile(1).disabled, "the parents are free again")
	assert_true(screen.get_dialog().visible)
	assert_eq(screen.get_dialog().get_summary().get_title(), "Gezeitenschlund")
	assert_string_contains(screen.get_dialog().get_summary().get_info(), "Level 1")


func test_a_clock_set_back_restarts_the_egg() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now -= 5000
	screen.tick()
	assert_eq(_save.eggs[0].laid_at, _now)
	assert_eq(_saved().eggs[0].laid_at, _now)


func test_swap_makes_the_other_one_the_mother() -> void:
	var screen := await _spawn()
	_click(screen, 3)
	_click(screen, 4)
	assert_eq(screen.get_pair_panel().get_child_text(), "Child: Funkenwerk")
	screen.get_pair_panel().get_swap_button().pressed.emit()
	assert_eq(screen.get_pair_panel().get_child_text(), "Child: Felsbrecher")
	screen.get_pair_panel().get_breed_button().pressed.emit()
	assert_eq(_save.eggs[0].child.species.id, &"felsbrecher")


func test_back_and_esc_return_to_the_collection() -> void:
	var screen := await _spawn()
	screen.get_back_button().pressed.emit()
	await _press_esc()
	assert_eq(_targets, [GameSession.COLLECTION_SCENE, GameSession.COLLECTION_SCENE])


func test_esc_closes_the_dialog_first() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now += 3600
	screen.tick()
	screen.get_egg_panel().get_hatch_button(0).pressed.emit()
	await _press_esc()
	assert_false(screen.get_dialog().visible)
	assert_eq(_targets, [])


func test_without_a_session_save_it_rolls_a_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), Roster.load_species().size())


func test_everything_fits_small_windows() -> void:
	for window: Vector2 in [Vector2(1152, 648), Vector2(1000, 600)]:
		var screen := await _spawn(window)
		_click(screen, 3)
		_click(screen, 4)
		await wait_process_frames(2)
		for control: Control in [
			screen.get_back_button(),
			screen.get_pair_panel().get_breed_button(),
			screen.get_pair_panel(),
			screen.get_egg_panel(),
		]:
			var end := control.get_global_rect().end
			assert_lte(end.x, window.x, "%s at %s" % [control.name, window])
			assert_lte(end.y, window.y, "%s at %s" % [control.name, window])
```

`tests/battle/test_game_session.gd`, append:

```gdscript
func test_breeding_opens_its_scene() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_breeding()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.BREEDING_SCENE])
	assert_true(ResourceLoader.exists(GameSession.BREEDING_SCENE))
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`battle/session/game_session.gd`: `BREEDING_SCENE := "res://ui/breeding/breeding_screen.tscn"` and

```gdscript
## Leaves the current scene for the breeding screen (Breeding spec §9.1).
func go_to_breeding() -> void:
	replay_setup = null
	_change_scene(BREEDING_SCENE)
```

`ui/active_save.gd`:

```gdscript
class_name ActiveSave
extends RefCounted
## The save a screen works on: the GameSession's, or an unsaved starter collection when the scene
## was started without one, e.g. from the editor.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
## Its player team sets the team size of an unsaved starter collection.
const DEFAULT_SETUP := "res://data/battles/default.tres"


## [param screen] must be in the tree. The other parameters: see StarterCollection.create_save.
static func of(
	screen: Node,
	roster: Array[BeastSpeciesData],
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> SaveData:
	var session := screen.get_node_or_null(SESSION_PATH)
	if session != null and session.save_data != null:
		return session.save_data
	var setup := load(DEFAULT_SETUP) as BattleSetup
	var team_size := setup.teams[maxi(setup.get_player_team(), 0)].members.size()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return StarterCollection.create_save(
		roster, team_size, 0, rng, stat_config, xp_config, genetics
	)


## Autosave (Individual beasts spec §6.5) of [param save]; nothing for an unsaved starter
## collection.
static func persist(screen: Node, save: SaveData) -> void:
	var session := screen.get_node_or_null(SESSION_PATH)
	if session != null and session.save_data == save:
		session.save()
```

`ui/breeding/breeding_screen.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://ui/breeding/breeding_screen.gd" id="1_screen"]

[node name="BreedingScreen" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_screen")
```

`ui/breeding/breeding_screen.gd`:

```gdscript
class_name BreedingScreen
extends Control
## The breeding screen (Breeding spec §9.1): the own beasts on the left, the picked pair in the
## middle, the eggs on the right. The only place that changes the save here: laying and hatching
## are autosaved. "Back (Esc)" returns to the collection.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16
const LIST_COLUMNS := 2
const LIST_WIDTH := 300
## Room for the sex and the reason why a beast is blocked.
const TILE_EXTRA_HEIGHT := 60
const EGGS_WIDTH := 240

## Returns the Unix time. Test seam.
var clock := func() -> int: return int(Time.get_unix_time_from_system())

var _save: SaveData
var _stat_config: StatConfig
var _xp_config: XpConfig
var _genetics: GeneticsConfig
var _rng := RandomNumberGenerator.new()
var _pair := BreedingPair.new()
var _list := BeastListPanel.new()
var _pair_panel := PairPanel.new()
var _egg_panel := EggPanel.new()
var _dialog := HatchedDialog.new()
var _back := Button.new()


func _ready() -> void:
	_rng.randomize()
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_genetics = load(GeneticsConfig.PATH) as GeneticsConfig
	_save = ActiveSave.of(self, Roster.load_species(), _stat_config, _xp_config, _genetics)
	_build()
	_show_beasts()
	_show_eggs()
	_show_pair()
	var timer := Timer.new()
	timer.timeout.connect(tick)
	add_child(timer)
	timer.start(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _dialog.visible:
		_dialog.close()
	else:
		_on_back()


## Updates the remaining times; runs every second.
func tick() -> void:
	var now: int = clock.call()
	if _save.sync_egg_clocks(now):
		ActiveSave.persist(self, _save)
	_egg_panel.update_time(now)


func get_list() -> BeastListPanel:
	return _list


func get_pair_panel() -> PairPanel:
	return _pair_panel


func get_egg_panel() -> EggPanel:
	return _egg_panel


func get_dialog() -> HatchedDialog:
	return _dialog


func get_back_button() -> Button:
	return _back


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
	page.add_child(columns)
	_list.columns = LIST_COLUMNS
	_list.show_sex = true
	_list.tile_extra_height = TILE_EXTRA_HEIGHT
	_list.custom_minimum_size.x = LIST_WIDTH
	_list.beast_selected.connect(_on_beast_clicked)
	columns.add_child(_list)
	_pair_panel.setup(_stat_config)
	_pair_panel.breed_requested.connect(_on_breed)
	_pair_panel.swap_requested.connect(_on_swap)
	columns.add_child(_pair_panel)
	_egg_panel.setup(_genetics)
	_egg_panel.custom_minimum_size.x = EGGS_WIDTH
	_egg_panel.hatch_requested.connect(_on_hatch)
	columns.add_child(_egg_panel)
	_back.text = "Back (Esc)"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_on_back)
	page.add_child(_back)
	_dialog.setup(_stat_config)
	add_child(_dialog)


func _show_beasts() -> void:
	_list.show_beasts(_save.collection.get_beasts(), [])


func _show_eggs() -> void:
	_egg_panel.show_eggs(_save.eggs, _save.collection, clock.call())


## Shows the picks in the middle and, in the list, who is picked and who cannot be.
func _show_pair() -> void:
	_pair_panel.show_pair(_pair)
	var bound := _save.get_bound_ids()
	var reasons := {}
	for beast in _save.collection.get_beasts():
		var problem := _pair.problem_of(beast, bound)
		if problem != BreedingRules.Problem.NONE:
			reasons[beast.id] = BreedingRules.describe(problem)
	_list.set_blocked(reasons)
	_list.select_all(_pair.get_ids())


func _on_beast_clicked(beast: BeastInstance) -> void:
	_pair.toggle(beast)
	_show_pair()


func _on_swap() -> void:
	_pair.swap()
	_show_pair()


func _on_breed() -> void:
	if not _pair.is_complete():
		return
	var egg := Breeding.breed(
		_pair.first,
		_pair.second,
		_save.get_bound_ids(),
		clock.call(),
		_rng,
		_stat_config,
		_xp_config,
		_genetics
	)
	if egg == null:
		return
	_save.eggs.append(egg)
	ActiveSave.persist(self, _save)
	_pair.clear()
	_show_eggs()
	_show_pair()


func _on_hatch(egg: Egg) -> void:
	var beast := _save.hatch(egg, clock.call(), _genetics)
	if beast == null:
		return
	ActiveSave.persist(self, _save)
	_show_beasts()
	_show_eggs()
	_show_pair()
	_dialog.present(beast)


func _on_back() -> void:
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_collection()
```

`ui/collection/collection_screen.gd` uses `ActiveSave.of` and `ActiveSave.persist` in place of its own
`_load_save` and session code; its constants `SESSION_PATH` and `DEFAULT_SETUP` go.

- [ ] **Step 4: Tests pass** (also `test_collection_*`); commit `feat: breeding screen`

---

### Task 4: Collection — way in, parents, debug button

- [ ] **Step 1: Failing tests**

`tests/ui/test_collection_screen.gd`, append:

```gdscript
func test_breeding_opens_the_breeding_screen() -> void:
	var screen := await _spawn()
	screen.get_breeding_button().pressed.emit()
	assert_eq(_targets, [GameSession.BREEDING_SCENE])


func test_the_details_name_the_parents() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_detail().get_parents_text(), "Parents: unknown")
	GameSession.save_data.collection.find(3).mother_id = 1
	GameSession.save_data.collection.find(3).father_id = 99
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(
		screen.get_detail().get_parents_text(), "Mother: Glutschwinge · Father: released"
	)
```

`tests/ui/test_collection_changes.gd`, append:

```gdscript
func test_leaving_for_breeding_keeps_a_typed_name() -> void:
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_breeding_button().pressed.emit()
	assert_eq(_saved().collection.find(2).nickname, "Brocken")


func test_the_debug_button_finishes_all_eggs() -> void:
	var now := int(Time.get_unix_time_from_system())
	for mother_id: int in [1, 3]:
		var child := BeastInstance.new()
		child.species = _save.collection.find(mother_id).species
		child.mother_id = mother_id
		_save.eggs.append(Egg.new(child, now))
	var screen := await _spawn()
	screen.get_debug_panel().get_finish_eggs_button().pressed.emit()
	for egg in _save.eggs:
		assert_true(egg.is_ready(now, GeneticsConfig.new()))
	assert_eq(_saved().eggs[0].laid_at, 0)
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`ui/collection/debug_panel.gd`: signal `finish_eggs_requested`, a button below the generator and

```gdscript
func get_finish_eggs_button() -> Button:
	return _finish_eggs
```

```gdscript
	_finish_eggs.text = "Finish eggs"
	_finish_eggs.tooltip_text = "Every egg can hatch at once"
	_finish_eggs.focus_mode = Control.FOCUS_NONE
	_finish_eggs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_finish_eggs.pressed.connect(func() -> void: finish_eggs_requested.emit())
	add_child(_finish_eggs)
```

`ui/collection/beast_detail_panel.gd`: `show_beast(beast, in_team, has_egg = false, parents = "")`, a label
below size and colour, and

```gdscript
## The line with the parents, see Kinship.describe_parents.
func get_parents_text() -> String:
	return _parents.text
```

`ui/collection/collection_screen.gd`: "Breeding" next to "Back (Esc)", the parents for the details, and the
debug handler:

```gdscript
	_detail.show_beast(
		beast,
		_save.is_in_team(beast.id),
		_save.is_bound(beast.id),
		Kinship.describe_parents(beast, _save.collection)
	)
```

```gdscript
func _on_finish_eggs() -> void:
	for egg in _save.eggs:
		egg.laid_at = 0
	ActiveSave.persist(self, _save)


func _on_breeding() -> void:
	# See _on_back.
	_detail.get_name_edit().release_focus()
	var session := get_node_or_null(ActiveSave.SESSION_PATH)
	if session != null:
		session.go_to_breeding()
```

- [ ] **Step 4: Tests pass; commit** `feat: the collection leads to breeding and names the parents`

---

### Task 5: Final checks

- [ ] **Step 1:** Lint clean; full suite passes and grew by the new tests.
- [ ] **Step 2:** On a copy of a real save, play the whole way with real clicks: collection → breeding → pick →
  breed → finish eggs → hatch → collection. Screenshots at 1152×648 and 1000×600. Never touch the real save.
- [ ] **Step 3:** A fresh subagent reviews the branch against the spec; fix what is confirmed.
- [ ] **Step 4:** Summarize, ask the user to test, and wait for approval before merging and ticking
  "Breeding screen" in `ROADMAP.md`.
