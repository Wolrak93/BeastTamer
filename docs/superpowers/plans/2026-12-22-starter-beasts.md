# Starter Beasts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Five starter beasts (Wirrauge, Zweihornwespe, Knisterklotz, Zeterling, Irrwisch) as finished
game data with models, tests for their type pentagon, and a first balancing pass.

**Architecture:** Almost entirely data. Species go to `data/starters/`, which the roster does not load,
so teams, saves and existing balance runs do not change. The balance tool gets a switch to play the
starters and a table of 1v1 results per pairing. A small tool script starts a playable starter battle.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit, PowerShell 7.

**Spec:** `docs/superpowers/specs/2026-12-22-starter-beasts-design.md`

---

## Conventions for every task

- Work only in the worktree `BeastTamer-starters`, branch `feature/starter-beasts`. Another session works
  in the main folder `BeastTamer`: never edit files or switch branches there.
- Commands run in PowerShell 7 from the worktree root.
- One test script: `./scripts/test.ps1 -gselect=<name>`. All tests: `./scripts/test.ps1`. It imports
  first; commit the `.uid` and `.import` files that Godot creates.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). Line length 100.
- LF line endings, UTF-8, tabs in GDScript.
- Commit messages end with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge.
- Stop only Godot processes that you started.

Numbers in `.tres` files: damage types 0 Slashing, 1 Piercing, 2 Bludgeoning, 3 Fire, 4 Cold, 5 Lightning,
6 Acid, 7 Poison, 8 Sonic, 9 Necrotic, 10 Radiant, 11 Psychic, 12 Water. Categories 1 melee, 2 ranged,
3 mental. Shapes 0 single, 1 projectile, 2 cone, 3 circle, 4 dash, 5 self. Effects 1 immobilize, 2 taunt,
3 shield, 4 buff, 5 heal, 6 slow, 7 knockback, 8 weaken.

## Files

| File | Purpose |
|---|---|
| `assets/models/quaternius_ultimate_monsters/{Alien,Armabee,Alpaking,Pigeon,Ghost}.gltf` | new models |
| `assets/LICENSES.md` | model list |
| `data/abilities/*.tres` | nine new abilities |
| `data/starters/*.tres` | five species |
| `core/battle/roster.gd` | constant `STARTER_DIR` |
| `core/balance/pair_stats.gd` | 1v1 results per pairing |
| `core/balance/balance_stats.gd`, `tools/balance_sim.gd`, `scripts/balance.ps1` | use it, `-Roster starters` |
| `tools/starter_battle.gd`, `scripts/starter_battle.ps1` | playable battle with starters |
| `tests/unit/data/test_starter_data.gd`, `tests/unit/balance/test_pair_stats.gd` | tests |
| `tests/unit/data/test_game_data.gd` | categories of the new abilities |
| `docs/balance.md` | balance log |

---

### Task 1: Models

**Files:**
- Create: five `.gltf` files in `assets/models/quaternius_ultimate_monsters/`
- Modify: `assets/LICENSES.md`

- [ ] **Step 1: Copy the models from the downloaded pack**

`Alien` and `Pigeon` exist in two versions; the small ones from `Blob` are the right ones.

```powershell
$zip = (Get-ChildItem "$HOME/Downloads/Ultimate Monsters-*.zip" | Select-Object -First 1).FullName
$dest = "assets/models/quaternius_ultimate_monsters"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($zip)
foreach ($m in "Blob/glTF/Alien", "Flying/glTF/Armabee", "Flying/glTF/Alpaking", "Blob/glTF/Pigeon", "Flying/glTF/Ghost") {
    $entry = $archive.GetEntry("Ultimate Monsters/$m.gltf")
    $target = Join-Path (Get-Location) "$dest/$(Split-Path $m -Leaf).gltf"
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $target, $false)
}
$archive.Dispose()
```

- [ ] **Step 2: Import and check**

Run: `./scripts/test.ps1 -gselect=test_beast_model; git status --short`
Expected: PASS, and for each model a new `.gltf`, `.gltf.import`, `_Atlas_Monsters.png` and
`_Atlas_Monsters.png.import`.

- [ ] **Step 3: Record the models**

In `assets/LICENSES.md` replace `Ultimate Monsters (6 of 50 models, glTF): Dragon_Evolved, Tribal, Cactoro,
Ghost_Skull, Fish, Alpaking_Evolved` (one line in the file) with `Ultimate Monsters (11 of 50 models, glTF):
Dragon_Evolved, Tribal, Cactoro, Ghost_Skull, Fish, Alpaking_Evolved, Alien (Blob), Armabee, Alpaking,
Pigeon (Blob), Ghost` (also one line), and append at the end of the file:

```markdown

Model → starter mapping: Wirrauge = Alien (Blob), Zweihornwespe = Armabee, Knisterklotz = Alpaking,
Zeterling = Pigeon (Blob), Irrwisch = Ghost.
```

- [ ] **Step 4: Commit**

```powershell
git add assets
git commit -m "chore: models of the five starter beasts" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 2: New abilities

**Files:**
- Create: nine files in `data/abilities/`
- Modify: `tests/unit/data/test_game_data.gd` (`CATEGORIES`)
- Test: `tests/unit/data/test_starter_data.gd`

- [ ] **Step 1: Write the failing test**

Create `tests/unit/data/test_starter_data.gd`:

```gdscript
extends GutTest
## The five starters (Starter beasts spec): their abilities, values and the type pentagon.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect

## Spec §5.3: [damage types, category, shape, power, cooldown, effect].
const NEW_ABILITIES := {
	&"acid_drop": [[D.ACID], C.RANGED, S.PROJECTILE, 14.0, 7.0, E.NONE],
	&"twin_horn_jab": [[D.PIERCING], C.MELEE, S.SINGLE, 14.0, 6.0, E.NONE],
	&"talon_scratch": [[D.SLASHING], C.MELEE, S.SINGLE, 15.0, 5.0, E.NONE],
	&"shrill_peep": [[D.SONIC], C.RANGED, S.PROJECTILE, 12.0, 6.0, E.NONE],
	&"fixating_stare": [[], C.NONE, S.SINGLE, 0.0, 12.0, E.IMMOBILIZE],
	&"buzzing_frenzy": [[], C.NONE, S.SELF, 0.0, 14.0, E.BUFF],
	&"flicker": [[], C.NONE, S.SELF, 0.0, 14.0, E.SHIELD],
	&"soothing_glow": [[], C.NONE, S.CIRCLE, 0.0, 16.0, E.HEAL],
	&"rest": [[], C.NONE, S.SELF, 0.0, 18.0, E.HEAL],
}


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var path := "res://data/abilities/%s.tres" % id
		assert_true(ResourceLoader.exists(path), path)
		if not ResourceLoader.exists(path):
			continue
		var ability := load(path) as AbilityData
		var actual := [
			Array(ability.damage_types),
			ability.category,
			ability.shape,
			ability.power,
			ability.cooldown,
			ability.effect,
		]
		var expected: Array = NEW_ABILITIES[id]
		for i in expected.size():
			assert_eq(actual[i], expected[i], "%s field %d" % [id, i])
```

- [ ] **Step 2: Run it and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_starter_data`
Expected: FAIL, nine missing paths.

- [ ] **Step 3: Create the abilities**

`data/abilities/acid_drop.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"acid_drop"
display_name = "Acid Drop"
damage_types = Array[int]([6])
category = 2
power = 14.0
cooldown = 7.0
wind_up = 0.3
shape = 1
reach = 9.0
projectile_speed = 14.0
```

`data/abilities/twin_horn_jab.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"twin_horn_jab"
display_name = "Twin Horn Jab"
damage_types = Array[int]([1])
category = 1
power = 14.0
cooldown = 6.0
wind_up = 0.3
reach = 2.2
```

`data/abilities/talon_scratch.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"talon_scratch"
display_name = "Talon Scratch"
damage_types = Array[int]([0])
category = 1
power = 15.0
cooldown = 5.0
wind_up = 0.2
reach = 2.2
```

`data/abilities/shrill_peep.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"shrill_peep"
display_name = "Shrill Peep"
damage_types = Array[int]([8])
category = 2
power = 12.0
cooldown = 6.0
wind_up = 0.3
shape = 1
reach = 9.0
projectile_speed = 18.0
```

`data/abilities/fixating_stare.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"fixating_stare"
display_name = "Fixating Stare"
cooldown = 12.0
wind_up = 0.4
reach = 7.0
effect = 1
effect_duration = 2.0
```

`data/abilities/buzzing_frenzy.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"buzzing_frenzy"
display_name = "Buzzing Frenzy"
cooldown = 14.0
shape = 5
reach = 0.0
effect = 4
effect_duration = 5.0
effect_magnitude = 0.3
```

`data/abilities/flicker.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"flicker"
display_name = "Flicker"
cooldown = 14.0
shape = 5
reach = 0.0
effect = 3
effect_duration = 3.0
effect_magnitude = 0.4
```

`data/abilities/soothing_glow.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"soothing_glow"
display_name = "Soothing Glow"
cooldown = 16.0
wind_up = 0.5
shape = 3
reach = 0.0
area_size = 5.0
effect = 5
effect_magnitude = 0.15
```

`data/abilities/rest.tres`:

```ini
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"rest"
display_name = "Rest"
cooldown = 18.0
wind_up = 0.5
shape = 5
reach = 0.0
effect = 5
effect_magnitude = 0.2
```

- [ ] **Step 4: List the categories of the damaging ones**

In `tests/unit/data/test_game_data.gd`, add to `CATEGORIES` after the line `&"withering_curse": 3,`:

```gdscript
	&"acid_drop": 2,
	&"shrill_peep": 2,
	&"talon_scratch": 1,
	&"twin_horn_jab": 1,
```

- [ ] **Step 5: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_starter_data; ./scripts/test.ps1 -gselect=test_game_data`
Expected: both PASS.

- [ ] **Step 6: Lint and commit**

```powershell
./scripts/lint.ps1
git add data/abilities tests/unit/data
git commit -m "feat: nine abilities for the starter beasts" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 3: The five species

**Files:**
- Modify: `core/battle/roster.gd`
- Create: five files in `data/starters/`
- Test: `tests/unit/data/test_starter_data.gd`

- [ ] **Step 1: Write the failing tests**

In `core/battle/roster.gd`, add below `const SPECIES_DIR := "res://data/species"`:

```gdscript
## The starters (Starter beasts spec §7). Not part of the roster.
const STARTER_DIR := "res://data/starters"
```

In `tests/unit/data/test_starter_data.gd`, add below `NEW_ABILITIES`:

```gdscript
## Spec §2: each starter beats the next two in this circle.
const CIRCLE: Array[StringName] = [
	&"wirrauge", &"zweihornwespe", &"knisterklotz", &"zeterling", &"irrwisch"
]
## Spec §2: least multiplier against a victim, most against a beast that beats the starter.
const ADVANTAGE := 1.8
const NO_ADVANTAGE := 1.25
## Spec §6: a starter is at most this tall compared with the smallest roster beast.
const MAX_RELATIVE_HEIGHT := 0.75

var _starters := {}
var _chart: TypeChart


func before_all() -> void:
	_chart = TypeChart.new(load("res://data/type_config.tres") as TypeConfig)
	for species in Roster.load_species(Roster.STARTER_DIR):
		_starters[species.id] = species
```

and at the end of the file:

```gdscript
func test_the_five_starters_exist_and_are_complete() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id in CIRCLE:
		assert_true(_starters.has(id), "%s exists" % id)
	for species: BeastSpeciesData in _starters.values():
		assert_eq(DataValidator.validate_species(species), [] as Array[String], str(species.id))
		assert_not_null(species.model_scene, "%s has a model" % species.id)
		assert_eq(species.ability_pool.size(), BeastSpeciesData.MAX_POOL, str(species.id))
		assert_eq(species.specials.size(), BeastSpeciesData.MAX_SPECIALS, str(species.id))
		assert_eq(species.genderless, species.id == &"knisterklotz", str(species.id))


func test_starters_are_not_in_the_roster() -> void:
	for species in Roster.load_species():
		assert_false(CIRCLE.has(species.id), str(species.id))


func test_starters_have_low_base_values() -> void:
	for species: BeastSpeciesData in _starters.values():
		var total := 0
		for stat in Stat.all():
			total += species.get_base(stat)
		assert_between(total, 250, 320, "%s base values" % species.id)


func test_each_starter_beats_the_next_two() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id: StringName in _starters:
		var species: BeastSpeciesData = _starters[id]
		for step: int in [1, 2]:
			var victim := _neighbour(id, step)
			var best := _best(species, species.specials, victim)
			assert_gt(best, ADVANTAGE, "%s against %s" % [id, victim.id])


func test_no_pool_attack_counters_the_two_that_beat_the_starter() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for id: StringName in _starters:
		var species: BeastSpeciesData = _starters[id]
		for step: int in [3, 4]:
			var counter := _neighbour(id, step)
			var best := _best(species, species.ability_pool, counter)
			assert_lt(best, NO_ADVANTAGE + 0.001, "%s against %s" % [id, counter.id])


func test_every_starter_can_damage_every_starter() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	for attacker: BeastSpeciesData in _starters.values():
		for defender: BeastSpeciesData in _starters.values():
			var best := _best(attacker, attacker.specials, defender)
			assert_gt(best, 0.0, "%s against %s" % [attacker.id, defender.id])


func test_starters_are_clearly_smaller_than_the_roster() -> void:
	assert_eq(_starters.size(), CIRCLE.size())
	var smallest := INF
	for species in Roster.load_species():
		smallest = minf(smallest, _height(species))
	for species: BeastSpeciesData in _starters.values():
		assert_lt(_height(species), smallest * MAX_RELATIVE_HEIGHT, str(species.id))


## The starter [param step] places after [param id] in the circle.
func _neighbour(id: StringName, step: int) -> BeastSpeciesData:
	return _starters[CIRCLE[(CIRCLE.find(id) + step) % CIRCLE.size()]]


## Highest type multiplier of the basic attack and [param abilities] against [param defender].
func _best(attacker: BeastSpeciesData, abilities: Array, defender: BeastSpeciesData) -> float:
	var best := 0.0
	for ability: AbilityData in [attacker.basic_attack] + abilities:
		if ability.is_damaging():
			var multiplier := _chart.get_multiplier(
				ability.damage_types, attacker.creature_types, defender.creature_types
			)
			best = maxf(best, multiplier)
	return best


func _height(species: BeastSpeciesData) -> float:
	var model := species.model_scene.instantiate() as Node3D
	var height := MeshBounds.of(model).size.y * species.model_scale
	model.free()
	return height
```

- [ ] **Step 2: Run them and watch them fail**

Run: `./scripts/test.ps1 -gselect=test_starter_data`
Expected: FAIL, 0 instead of 5 starters.

- [ ] **Step 3: Create the species**

`data/starters/wirrauge.tres`:

```ini
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="type"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="species"]
[ext_resource type="Resource" path="res://data/creature_types/aberration.tres" id="aberration"]
[ext_resource type="PackedScene" path="res://assets/models/quaternius_ultimate_monsters/Alien.gltf" id="model"]
[ext_resource type="Resource" path="res://data/abilities/acid_drop.tres" id="acid_drop"]
[ext_resource type="Resource" path="res://data/abilities/abyssal_gaze.tres" id="abyssal_gaze"]
[ext_resource type="Resource" path="res://data/abilities/dread_whisper.tres" id="dread_whisper"]
[ext_resource type="Resource" path="res://data/abilities/fixating_stare.tres" id="fixating_stare"]
[ext_resource type="Resource" path="res://data/abilities/water_jet.tres" id="water_jet"]
[ext_resource type="Resource" path="res://data/abilities/chilling_mist.tres" id="chilling_mist"]
[ext_resource type="Resource" path="res://data/abilities/rest.tres" id="rest"]

[sub_resource type="Resource" id="basic"]
script = ExtResource("ability")
id = &"wirrauge_basic"
display_name = "Basic attack"
damage_types = Array[int]([11])
category = 3
power = 8.0
cooldown = 1.5
reach = 7.0

[resource]
script = ExtResource("species")
id = &"wirrauge"
display_name = "Wirrauge"
creature_types = Array[ExtResource("type")]([ExtResource("aberration")])
base_hp = 28
base_strength = 15
base_toughness = 31
base_precision = 37
base_agility = 30
base_willpower = 55
base_resolve = 43
base_speed = 35
base_reflex = 31
basic_attack = SubResource("basic")
ability_pool = Array[ExtResource("ability")]([ExtResource("acid_drop"), ExtResource("abyssal_gaze"), ExtResource("dread_whisper"), ExtResource("fixating_stare"), ExtResource("water_jet"), ExtResource("chilling_mist"), ExtResource("rest")])
specials = Array[ExtResource("ability")]([ExtResource("acid_drop"), ExtResource("abyssal_gaze"), ExtResource("dread_whisper"), ExtResource("fixating_stare")])
model_scene = ExtResource("model")
model_scale = 0.33
special_hue_shift = 0.5
```

`data/starters/zweihornwespe.tres`:

```ini
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="type"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="species"]
[ext_resource type="Resource" path="res://data/creature_types/insect.tres" id="insect"]
[ext_resource type="PackedScene" path="res://assets/models/quaternius_ultimate_monsters/Armabee.gltf" id="model"]
[ext_resource type="Resource" path="res://data/abilities/acid_bite.tres" id="acid_bite"]
[ext_resource type="Resource" path="res://data/abilities/dash.tres" id="dash"]
[ext_resource type="Resource" path="res://data/abilities/twin_horn_jab.tres" id="twin_horn_jab"]
[ext_resource type="Resource" path="res://data/abilities/numbing_sting.tres" id="numbing_sting"]
[ext_resource type="Resource" path="res://data/abilities/acid_drop.tres" id="acid_drop"]
[ext_resource type="Resource" path="res://data/abilities/buzzing_frenzy.tres" id="buzzing_frenzy"]
[ext_resource type="Resource" path="res://data/abilities/rest.tres" id="rest"]

[sub_resource type="Resource" id="basic"]
script = ExtResource("ability")
id = &"zweihornwespe_basic"
display_name = "Basic attack"
damage_types = Array[int]([1])
category = 1
power = 4.5
cooldown = 1.0

[resource]
script = ExtResource("species")
id = &"zweihornwespe"
display_name = "Zweihornwespe"
creature_types = Array[ExtResource("type")]([ExtResource("insect")])
base_hp = 30
base_strength = 45
base_toughness = 27
base_precision = 25
base_agility = 38
base_willpower = 15
base_resolve = 25
base_speed = 50
base_reflex = 48
basic_attack = SubResource("basic")
ability_pool = Array[ExtResource("ability")]([ExtResource("acid_bite"), ExtResource("dash"), ExtResource("twin_horn_jab"), ExtResource("numbing_sting"), ExtResource("acid_drop"), ExtResource("buzzing_frenzy"), ExtResource("rest")])
specials = Array[ExtResource("ability")]([ExtResource("acid_bite"), ExtResource("dash"), ExtResource("twin_horn_jab"), ExtResource("numbing_sting")])
model_scene = ExtResource("model")
model_scale = 0.5
special_hue_shift = 0.5
```

`data/starters/knisterklotz.tres`:

```ini
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="type"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="species"]
[ext_resource type="Resource" path="res://data/creature_types/construct.tres" id="construct"]
[ext_resource type="PackedScene" path="res://assets/models/quaternius_ultimate_monsters/Alpaking.gltf" id="model"]
[ext_resource type="Resource" path="res://data/abilities/arc_bolt.tres" id="arc_bolt"]
[ext_resource type="Resource" path="res://data/abilities/shoulder_charge.tres" id="shoulder_charge"]
[ext_resource type="Resource" path="res://data/abilities/shell_guard.tres" id="shell_guard"]
[ext_resource type="Resource" path="res://data/abilities/shock_field.tres" id="shock_field"]
[ext_resource type="Resource" path="res://data/abilities/taunt.tres" id="taunt"]
[ext_resource type="Resource" path="res://data/abilities/repulsor_pulse.tres" id="repulsor_pulse"]
[ext_resource type="Resource" path="res://data/abilities/self_repair.tres" id="self_repair"]

[sub_resource type="Resource" id="basic"]
script = ExtResource("ability")
id = &"knisterklotz_basic"
display_name = "Basic attack"
damage_types = Array[int]([5])
category = 1
power = 4.5
cooldown = 1.5
reach = 2.2

[resource]
script = ExtResource("species")
id = &"knisterklotz"
display_name = "Knisterklotz"
creature_types = Array[ExtResource("type")]([ExtResource("construct")])
genderless = true
base_hp = 46
base_strength = 36
base_toughness = 34
base_precision = 36
base_agility = 18
base_willpower = 20
base_resolve = 18
base_speed = 22
base_reflex = 30
basic_attack = SubResource("basic")
ability_pool = Array[ExtResource("ability")]([ExtResource("arc_bolt"), ExtResource("shoulder_charge"), ExtResource("shell_guard"), ExtResource("shock_field"), ExtResource("taunt"), ExtResource("repulsor_pulse"), ExtResource("self_repair")])
specials = Array[ExtResource("ability")]([ExtResource("arc_bolt"), ExtResource("shoulder_charge"), ExtResource("shell_guard"), ExtResource("shock_field")])
model_scene = ExtResource("model")
model_scale = 0.45
special_hue_shift = 0.5
```

`data/starters/zeterling.tres`:

```ini
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="type"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="species"]
[ext_resource type="Resource" path="res://data/creature_types/avian.tres" id="avian"]
[ext_resource type="PackedScene" path="res://assets/models/quaternius_ultimate_monsters/Pigeon.gltf" id="model"]
[ext_resource type="Resource" path="res://data/abilities/talon_scratch.tres" id="talon_scratch"]
[ext_resource type="Resource" path="res://data/abilities/sonic_screech.tres" id="sonic_screech"]
[ext_resource type="Resource" path="res://data/abilities/wing_gust.tres" id="wing_gust"]
[ext_resource type="Resource" path="res://data/abilities/shrill_peep.tres" id="shrill_peep"]
[ext_resource type="Resource" path="res://data/abilities/dash.tres" id="dash"]
[ext_resource type="Resource" path="res://data/abilities/taunt.tres" id="taunt"]
[ext_resource type="Resource" path="res://data/abilities/rest.tres" id="rest"]

[sub_resource type="Resource" id="basic"]
script = ExtResource("ability")
id = &"zeterling_basic"
display_name = "Basic attack"
damage_types = Array[int]([0])
category = 1
power = 7.0
cooldown = 1.2

[resource]
script = ExtResource("species")
id = &"zeterling"
display_name = "Zeterling"
creature_types = Array[ExtResource("type")]([ExtResource("avian")])
base_hp = 34
base_strength = 40
base_toughness = 32
base_precision = 40
base_agility = 34
base_willpower = 16
base_resolve = 30
base_speed = 40
base_reflex = 36
basic_attack = SubResource("basic")
ability_pool = Array[ExtResource("ability")]([ExtResource("talon_scratch"), ExtResource("sonic_screech"), ExtResource("wing_gust"), ExtResource("shrill_peep"), ExtResource("dash"), ExtResource("taunt"), ExtResource("rest")])
specials = Array[ExtResource("ability")]([ExtResource("talon_scratch"), ExtResource("sonic_screech"), ExtResource("wing_gust"), ExtResource("shrill_peep")])
model_scene = ExtResource("model")
model_scale = 0.5
special_hue_shift = 0.5
```

`data/starters/irrwisch.tres`:

```ini
[gd_resource type="Resource" script_class="BeastSpeciesData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="ability"]
[ext_resource type="Script" path="res://core/types/creature_type_data.gd" id="type"]
[ext_resource type="Script" path="res://core/combat/beast_species_data.gd" id="species"]
[ext_resource type="Resource" path="res://data/creature_types/fey.tres" id="fey"]
[ext_resource type="Resource" path="res://data/creature_types/undead.tres" id="undead"]
[ext_resource type="PackedScene" path="res://assets/models/quaternius_ultimate_monsters/Ghost.gltf" id="model"]
[ext_resource type="Resource" path="res://data/abilities/prism_beam.tres" id="prism_beam"]
[ext_resource type="Resource" path="res://data/abilities/dread_whisper.tres" id="dread_whisper"]
[ext_resource type="Resource" path="res://data/abilities/withering_curse.tres" id="withering_curse"]
[ext_resource type="Resource" path="res://data/abilities/soothing_glow.tres" id="soothing_glow"]
[ext_resource type="Resource" path="res://data/abilities/chill_touch.tres" id="chill_touch"]
[ext_resource type="Resource" path="res://data/abilities/necrotic_dust.tres" id="necrotic_dust"]
[ext_resource type="Resource" path="res://data/abilities/flicker.tres" id="flicker"]

[sub_resource type="Resource" id="basic"]
script = ExtResource("ability")
id = &"irrwisch_basic"
display_name = "Basic attack"
damage_types = Array[int]([11])
category = 3
power = 7.0
cooldown = 1.5
reach = 7.0

[resource]
script = ExtResource("species")
id = &"irrwisch"
display_name = "Irrwisch"
creature_types = Array[ExtResource("type")]([ExtResource("fey"), ExtResource("undead")])
base_hp = 35
base_strength = 15
base_toughness = 28
base_precision = 40
base_agility = 34
base_willpower = 44
base_resolve = 44
base_speed = 30
base_reflex = 32
basic_attack = SubResource("basic")
ability_pool = Array[ExtResource("ability")]([ExtResource("prism_beam"), ExtResource("dread_whisper"), ExtResource("withering_curse"), ExtResource("soothing_glow"), ExtResource("chill_touch"), ExtResource("necrotic_dust"), ExtResource("flicker")])
specials = Array[ExtResource("ability")]([ExtResource("prism_beam"), ExtResource("dread_whisper"), ExtResource("withering_curse"), ExtResource("soothing_glow")])
model_scene = ExtResource("model")
model_scale = 0.35
special_hue_shift = 0.5
special_saturation = 1.5
special_brightness = 2.5
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_starter_data; ./scripts/test.ps1 -gselect=test_roster`
Expected: both PASS.

- [ ] **Step 5: Lint and commit**

```powershell
./scripts/lint.ps1
git add core/battle/roster.gd data/starters tests/unit/data
git commit -m "feat: five starter beasts with a type pentagon" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 4: Balance runs with starters

**Files:**
- Create: `core/balance/pair_stats.gd`
- Modify: `core/balance/balance_stats.gd`, `tools/balance_sim.gd`, `scripts/balance.ps1`
- Test: `tests/unit/balance/test_pair_stats.gd`

- [ ] **Step 1: Write the failing test**

Create `tests/unit/balance/test_pair_stats.gd`:

```gdscript
extends GutTest
## Tests for PairStats: win rates per pairing in battles of one beast against one.


func test_win_rate_counts_both_sides() -> void:
	var pairs := PairStats.new()
	pairs.record([[&"a"], [&"b"]], 0)
	pairs.record([[&"b"], [&"a"]], 1)
	pairs.record([[&"a"], [&"b"]], 1)
	pairs.record([[&"b"], [&"a"]], BattleRules.DRAW)
	assert_almost_eq(pairs.get_win_rate(&"a", &"b"), 0.5, 0.001)
	assert_almost_eq(pairs.get_win_rate(&"b", &"a"), 0.25, 0.001)


func test_bigger_teams_are_ignored() -> void:
	var pairs := PairStats.new()
	pairs.record([[&"a", &"b"], [&"c", &"d"]], 0)
	assert_eq(pairs.report(), "")


func test_unknown_pairs_have_no_win_rate() -> void:
	assert_eq(PairStats.new().get_win_rate(&"a", &"b"), 0.0)


func test_the_balance_report_contains_the_pairings() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_string_contains(stats.report(), "Win % of the row against the column")
	assert_string_contains(stats.report(), "100.0")
```

- [ ] **Step 2: Run it and watch it fail**

Run: `./scripts/test.ps1 -gselect=test_pair_stats`
Expected: FAIL, `PairStats` is unknown.

- [ ] **Step 3: Implement**

Create `core/balance/pair_stats.gd`:

```gdscript
class_name PairStats
extends RefCounted
## Win rates per pairing of an AI-vs-AI balance run with one beast per team (Starter beasts
## spec §8). Bigger teams are ignored: a team's win says nothing about a single pairing.

var _games: Dictionary = {}  # [beast, opponent] -> int
var _wins: Dictionary = {}  # [beast, opponent] -> int


## [param winner]: team id; any other value (draw, timeout) is a game without a win.
func record(lineups: Array, winner: int) -> void:
	if lineups.size() != 2 or lineups[0].size() != 1 or lineups[1].size() != 1:
		return
	_add([lineups[0][0], lineups[1][0]], winner == 0)
	_add([lineups[1][0], lineups[0][0]], winner == 1)


## Share of the battles against [param opponent] that [param beast] won; 0 without battles.
func get_win_rate(beast: StringName, opponent: StringName) -> float:
	var key := [beast, opponent]
	return float(_wins.get(key, 0)) / _games[key] if _games.has(key) else 0.0


## A table with one row and one column per beast, or "" without 1v1 battles.
func report() -> String:
	if _games.is_empty():
		return ""
	var ids := []
	for key: Array in _games:
		if not ids.has(key[0]):
			ids.append(key[0])
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var header := "%-16s" % ""
	for id: StringName in ids:
		header += " %14s" % id
	var lines: Array[String] = ["Win % of the row against the column:", header]
	for row: StringName in ids:
		var line := "%-16s" % row
		for column: StringName in ids:
			var known := _games.has([row, column])
			line += " %14s" % ("%.1f" % (get_win_rate(row, column) * 100.0) if known else "-")
		lines.append(line)
	return "\n".join(lines)


func _add(key: Array, won: bool) -> void:
	_games[key] = _games.get(key, 0) + 1
	_wins[key] = _wins.get(key, 0) + int(won)
```

In `core/balance/balance_stats.gd`:

- above `var _battles := 0`, after the `first_team` line, add:

```gdscript
## Win rates per pairing of runs with one beast per team.
var pairs := PairStats.new()
```

- in `record_battle`, after `_durations.append(duration)`, add:

```gdscript
	pairs.record(lineups, winner)
```

- in `report`, replace the line `lines.append("")` before `lines.append(abilities.report())` with:

```gdscript
	lines.append("")
	var pair_table := pairs.report()
	if not pair_table.is_empty():
		lines.append_array([pair_table, ""])
```

In `tools/balance_sim.gd`:

- in the header comment, after the `--runs` line, add:

```gdscript
## - --roster=species|starters (default species): the beasts that play, data/species or the
##   five starters in data/starters
```

- below `const LOADOUT_MODES`, add:

```gdscript
const ROSTERS := {"species": Roster.SPECIES_DIR, "starters": Roster.STARTER_DIR}
```

- in `_init`, directly before `var config: StatConfig = ...`, add:

```gdscript
	if not ROSTERS.has(options.roster):
		push_error("Unknown --roster=%s (use species or starters)" % options.roster)
		quit(1)
		return
```

- replace `var roster := _load_roster()` with `var roster := _load_roster(ROSTERS[options.roster])`
- replace the first lines of `_load_roster` so that it reads:

```gdscript
func _load_roster(dir: String) -> Dictionary:
	var roster := {}
	for species in Roster.load_species(dir):
		roster[species.id] = species
	return roster
```

- in `_parse_args`, add `"roster": "species",` after `"runs": 1,` and this branch after the `"runs"` branch:

```gdscript
			"roster":
				options.roster = parts[1].to_lower()
```

In `scripts/balance.ps1`:

- in the usage comment, add the line `#                              [-Roster species|starters]`
- add the parameter after `[int]$Runs = 1,`:

```powershell
    [ValidateSet("species", "starters")][string]$Roster = "species",
```

- replace `"--trainer=$Trainer" "--runs=$Runs"` with `"--trainer=$Trainer" "--runs=$Runs" "--roster=$Roster"`.

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_pair_stats; ./scripts/test.ps1 -gselect=test_balance_stats`
Expected: both PASS.

- [ ] **Step 5: Try both rosters**

Run: `./scripts/balance.ps1 -Roster starters -TeamSize 1 -Level 5`
Expected: `Balance run: 5 beasts, 20 match-ups x 1 run(s)`, a table with five rows and columns, no errors.

Run: `./scripts/balance.ps1 -TeamSize 1 -Level 5`
Expected: `Balance run: 6 beasts, 30 match-ups x 1 run(s)`.

- [ ] **Step 6: Lint and commit**

```powershell
./scripts/lint.ps1
git add core/balance tools/balance_sim.gd scripts/balance.ps1 tests/unit/balance
git commit -m "feat: balance runs with the starters and win rates per pairing" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 5: Playable starter battle

**Files:**
- Create: `tools/starter_battle.gd`, `scripts/starter_battle.ps1`

The starters are not in team select yet. This script lets the user play them.

- [ ] **Step 1: Create the tool**

`tools/starter_battle.gd`:

```gdscript
extends SceneTree
## A playable battle between starters (Starter beasts spec), which team select does not offer yet.
## Run via ./scripts/starter_battle.ps1. Arguments after "--":
## --own=<ids>, --enemy=<ids> (comma-separated), --level=<1–256>, --trainer=<id>

const SCENE_PATH := "res://battle/battle_scene.tscn"


func _init() -> void:
	var options := {"own": "", "enemy": "", "level": "5", "trainer": "normal"}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() == 2 and options.has(parts[0]):
			options[parts[0]] = parts[1].to_lower()
	var setup := BattleSetup.new()
	for ids: String in [options.own, options.enemy]:
		var team := _team(ids, int(options.level))
		if team == null:
			quit(1)
			return
		setup.teams.append(team)
	setup.teams[1].trainer = load("res://data/trainers/%s.tres" % options.trainer)
	_start.call_deferred(setup)


func _start(setup: BattleSetup) -> void:
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	scene.setup = setup
	root.add_child(scene)
	current_scene = scene


## The team of the starters [param ids], or null (with an error) if one is unknown.
func _team(ids: String, level: int) -> TeamSetup:
	var starters := {}
	for species in Roster.load_species(Roster.STARTER_DIR):
		starters[String(species.id)] = species
	var team := TeamSetup.new()
	for id in ids.split(",", false):
		if not starters.has(id):
			push_error("Unknown starter '%s', use: %s" % [id, ", ".join(starters.keys())])
			return null
		var member := TeamMember.of(starters[id])
		member.level = level
		team.members.append(member)
	return team
```

`scripts/starter_battle.ps1` (CRLF, like the other scripts):

```powershell
# Opens a playable battle between starters, which team select does not offer yet.
# Usage: ./scripts/starter_battle.ps1 [-Own wirrauge] [-Enemy zweihornwespe] [-Level 5] [-Trainer normal]
# Several beasts per team: -Own wirrauge,irrwisch
param(
    [string[]]$Own = @("wirrauge"),
    [string[]]$Enemy = @("zweihornwespe"),
    [int]$Level = 5,
    [ValidateSet("easy", "normal", "hard")][string]$Trainer = "normal"
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --path . -s res://tools/starter_battle.gd -- `
        "--own=$($Own -join ',')" "--enemy=$($Enemy -join ',')" "--level=$Level" "--trainer=$Trainer"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
```

- [ ] **Step 2: Try it**

Run: `./scripts/starter_battle.ps1 -Own nobody`
Expected: error `Unknown starter 'nobody'`, exit code 1.

Start `./scripts/starter_battle.ps1 -Own wirrauge,irrwisch -Enemy zeterling,knisterklotz` in the background,
check the output for script errors after 20 seconds, then stop this process.
Expected: a window with four small beasts, no errors.

- [ ] **Step 3: Check the looks**

Repeat with each starter visible once. Size, ground contact and HP bar must look right. Adjust only
`model_scale` in `data/starters/*.tres`; `test_starters_are_clearly_smaller_than_the_roster` must stay green.

- [ ] **Step 4: Lint and commit**

```powershell
./scripts/lint.ps1
git add tools scripts data/starters
git commit -m "feat: playable battle between starters" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 6: Balancing

**Files:**
- Modify: `data/starters/*.tres`, the new abilities of Task 2, `docs/balance.md`

**Targets (spec §8), at levels 5 and 20 in 1v1:** every advantage wins at least 60 %, and no starter wins
less than 35 % or more than 65 % of all its battles.

- [ ] **Step 1: Baseline**

Import once, then run both levels at the same time (50 battles per pairing and level, about ±14 points):

```powershell
. ./scripts/tools.ps1
$godot = Get-GodotBin
& $godot --headless --path . --import 2>&1 | Out-Null
$jobs = foreach ($level in 5, 20) {
    Start-Process $godot -PassThru -NoNewWindow -RedirectStandardOutput "$env:TEMP/starters_$level.txt" -ArgumentList `
        "--headless --fixed-fps 60 --path . -s res://tools/balance_sim.gd -- --roster=starters --team-size=1 --runs=25 --level=$level"
}
$jobs | Wait-Process
Get-Content "$env:TEMP/starters_5.txt", "$env:TEMP/starters_20.txt"
```

Expected: two reports with 500 battles each. Note the pair tables for the log.

- [ ] **Step 2: Tune, at most four rounds**

After each round repeat Step 1. Change at most two beasts per round, in this order of preference:

1. power of the beast's basic attack, in steps of 0.5
2. power of a new ability, in steps of 1 (never an existing ability: other species use it)
3. base values, in steps of 2–4 points, sum between 250 and 320
4. default loadout, by swapping one ability from the pool

If an ability changes, change it in `NEW_ABILITIES` of `test_starter_data.gd` too. If the targets are not
met after four rounds, stop, keep the best round and report the open pairings to the user.

- [ ] **Step 3: Check teams of two and a high level**

Run: `./scripts/balance.ps1 -Roster starters -Runs 5 -Level 20` and
`./scripts/balance.ps1 -Roster starters -TeamSize 1 -Runs 10 -Level 100`
Expected: no timeouts. These results are only recorded, not tuned.

- [ ] **Step 4: Log and update the spec**

Append a section `## <date of the run> — Starters (feature/starter-beasts)` to `docs/balance.md` with the
baseline table, one line per change with its reason, the final tables for levels 5 and 20, and the results
of Step 3. In the measuring instructions at the top of that file, add before the `type_tally` paragraph:

```markdown
`-Roster starters` plays the five starters instead of the roster. With `-TeamSize 1` the report also has a
table with the win rate of every pairing.
```

Copy the final numbers into §4 and §5 of the spec.

- [ ] **Step 5: Commit**

```powershell
git add data docs tests
git commit -m "feat: first balancing pass of the starters" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
```

---

### Task 7: Final check and handover

- [ ] **Step 1: Full check**

Run: `./scripts/test.ps1` and `./scripts/lint.ps1`
Expected: all tests pass, no lint errors.

- [ ] **Step 2: Hand over to the user**

Summarize the result and ask the user to try `./scripts/starter_battle.ps1`. Do not merge without explicit
approval. After approval: merge `development` into the branch, rerun Step 1, merge into `development` (with
the other session's agreement, because `development` is checked out in the main folder), add
`* [x] Starter species — five first-stage beasts with a type pentagon` under 3.4 in `ROADMAP.md`, push
`development`, remove the worktree and delete the branch.
