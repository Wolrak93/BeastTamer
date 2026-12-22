# Beast Appearance Implementation Plan (Cycle 3.3, item 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The size and colour genes of a beast show: its model is 85–115 % of the species' size and has the
special colour of its species from a colour value of 26, in battle, in every portrait and in the collection.

**Architecture:** `Appearance` (pure logic) turns a genome into a scale and a colour flag. `BeastModel` is the
only place that builds a beast's model; `BeastActor` and `BeastPortrait` both use it. The genome reaches the
battle through `Combatant`; `BattleManager` turns it into the actor's `Appearance`.

**Tech Stack:** Godot 4.8 / GDScript, spatial shader, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-22-breeding-design.md` §2, §4.5, §6, §9.2, §10 item 3, §11.

---

## Conventions for every task

- Branch: `feature/beast-appearance`, created from `development`.
- One test script: `./scripts/test.ps1 -gselect=<script name>`; all: `./scripts/test.ps1`. GUT exits with 0
  even when a test script does not load: always check the number of tests, too.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). At most 20 public methods per file (`fixtures.gd` and
  `beast_actor.gd` are full).
- TDD; LF, tabs, UTF-8; commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge. Never stage
  `Tribal_Atlas_Monsters.png.import`.

## Design decisions (made while planning)

- **A special colour is a hue shift plus a saturation and a brightness factor.** The spec only had the hue
  shift. Test renders showed that Aschmotte, Funkenwerk and Glutschwinge are almost grey, so shifting their
  hue changes next to nothing. The spec is adjusted.
- **Beasts in the base colour keep their imported material.** Only special beasts get the shader.
- **Portraits show the size:** the camera frames the model at the species' standard size, so a large beast
  fills more of the picture.
- **The collection names both traits** ("Size 104 % · Special colour"), so the player can compare sizes.
- **`Combatant` carries the genome** instead of an `Appearance`: `BattleSetup.get_lineups` has no
  `GeneticsConfig`, and `BattleManager` already is the place that applies configs.
- **`PortraitFrame`** holds a portrait and rebuilds it only when the beast changes. `SlotCard` did this
  itself, by species; two beasts of one species can now look different, and the collection needs the same.

- **Changed after the user test:** `special_colour_min` is 29 (about 1 in 1,200 beasts), not 26 (1 in 76) as in
  the code below.

Special colours (start values, chosen from test renders):

| Species | `special_hue_shift` | `special_saturation` | `special_brightness` | Look |
|---|---|---|---|---|
| Aschmotte | 0.45 | 4 | 2 | green with a cyan skull |
| Dornranke | 0.5 | 1 | 1 | violet with a blue hat |
| Felsbrecher | 0.5 | 1 | 1 | blue |
| Funkenwerk | 0.1 | 4 | 2 | gold |
| Gezeitenschlund | 0.5 | 1 | 1 | orange |
| Glutschwinge | 0.0 | 4 | 2 | crimson with orange horns |

## File map

| File | Change |
|---|---|
| `core/genetics/appearance.gd` | **new**: `Appearance` |
| `core/genetics/genetics_config.gd`, `core/combat/beast_species_data.gd`, `core/combat/data_validator.gd`, `data/species/*.tres` | new values and their checks |
| `battle/util/beast_model.gd`, `battle/util/special_colour.gdshader` | **new**: the shared model builder |
| `battle/beast_actor/beast_actor.gd`, `ui/hud/beast_portrait.gd` | use the builder |
| `core/battle/combatant.gd`, `core/battle/battle_setup.gd`, `battle/battle_manager.gd`, `ui/hud/beast_card.gd` | the genome reaches the battle |
| `ui/hud/portrait_frame.gd` | **new**: `PortraitFrame` |
| `ui/team_select/slot_card.gd`, `ui/team_select/roster_tile.gd`, `ui/collection/beast_detail_panel.gd` | portraits of the individual beast |
| `tests/helpers/genes.gd` | sets the value of a gene group |

---

### Task 1: Appearance rules and data

- [ ] **Step 1: Failing tests**

`tests/helpers/genes.gd`, append:

```gdscript
## Gives gene group [param id] the value [param value] (0–31), with intact alleles.
static func set_value(genome: Genome, id: StringName, value: int) -> void:
	for gene in genome.get_group(id):
		gene.active = Allele.new(value / 4.0)
		gene.recessive = Allele.new()
```

`tests/unit/genetics/test_appearance.gd`:

```gdscript
extends GutTest
## Tests for Appearance (Breeding spec §6).

const Genes = preload("res://tests/helpers/genes.gd")


func _look(size: int, colour: int) -> Appearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var genome := Genome.random(rng)
	Genes.set_value(genome, GeneGroups.SIZE, size)
	Genes.set_value(genome, GeneGroups.COLOUR, colour)
	return Appearance.of(genome, GeneticsConfig.new())


func test_the_scale_is_linear_over_the_size_value() -> void:
	assert_almost_eq(_look(0, 0).size_scale, 0.85, 0.0001)
	assert_almost_eq(_look(31, 0).size_scale, 1.15, 0.0001)
	assert_almost_eq(_look(10, 0).size_scale, 0.85 + 0.3 * 10.0 / 31.0, 0.0001)


func test_the_special_colour_starts_at_the_threshold() -> void:
	assert_false(_look(0, 25).special_colour)
	assert_true(_look(0, 26).special_colour)
	assert_true(_look(0, 31).special_colour)


func test_defective_genes_count_nothing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var genome := Genome.random(rng)
	Genes.set_value(genome, GeneGroups.COLOUR, 31)
	var gene := genome.get_group(GeneGroups.COLOUR)[0]
	gene.active.broken = true
	gene.recessive.broken = true
	assert_false(Appearance.of(genome, GeneticsConfig.new()).special_colour)


func test_without_genes_a_beast_looks_like_its_species() -> void:
	for genome: Genome in [null, Genome.new()]:
		var look := Appearance.of(genome, GeneticsConfig.new())
		assert_eq(look.size_scale, 1.0)
		assert_false(look.special_colour)


func test_description() -> void:
	assert_eq(Appearance.new().describe(), "Size 100 %")
	assert_eq(_look(31, 26).describe(), "Size 115 % · Special colour")


func test_about_1_in_75_random_beasts_is_special() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var config := GeneticsConfig.new()
	var layout := {GeneGroups.COLOUR: GeneGroups.APPEARANCE_GENES}
	var special := 0
	for i in 20000:
		if Appearance.of(Genome.random(rng, layout), config).special_colour:
			special += 1
	assert_between(special / 20000.0, 1.0 / 95.0, 1.0 / 60.0)
```

`tests/unit/genetics/test_genetics_config.gd`, append:

```gdscript
func test_appearance_start_values() -> void:
	var config := GeneticsConfig.new()
	assert_almost_eq(config.size_scale_min, 0.85, 0.000001)
	assert_almost_eq(config.size_scale_max, 1.15, 0.000001)
	assert_eq(config.special_colour_min, 26)


func test_the_size_range_must_be_positive_and_ordered() -> void:
	var config := GeneticsConfig.new()
	config.size_scale_min = 0.0
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
	config.size_scale_min = 1.2
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1, "above the maximum")


func test_the_special_colour_must_be_reachable() -> void:
	var config := GeneticsConfig.new()
	config.special_colour_min = 32
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
	config.special_colour_min = 0
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1, "every beast is special")
```

`tests/unit/combat/test_validate_species.gd`, append:

```gdscript
func test_special_colour_values_must_be_in_range() -> void:
	for case: Array in [
		["special_hue_shift", 1.5], ["special_saturation", -0.1], ["special_brightness", 0.0]
	]:
		var s := Fx.species()
		s.set(case[0], case[1])
		_assert_error(DataValidator.validate_species(s), case[0])
```

`tests/unit/genetics/test_appearance.gd`, append (`test_game_data.gd` is full):

```gdscript
func test_every_roster_species_has_a_special_colour() -> void:
	for species in Roster.load_species():
		var unchanged := (
			fposmod(species.special_hue_shift, 1.0) == 0.0
			and species.special_saturation == 1.0
			and species.special_brightness == 1.0
		)
		assert_false(unchanged, "%s looks the same in its special colour" % species.id)
```

- [ ] **Step 2: Run them, expect failures** (`Appearance` is unknown, the values are missing)

- [ ] **Step 3: Implementation**

`core/genetics/appearance.gd`:

```gdscript
class_name Appearance
extends RefCounted
## How a beast looks (Breeding spec §6), from its size and colour genes. Outward only: hit areas,
## reach and stats never depend on it.

## Factor on the species' model scale.
var size_scale := 1.0
## Whether the beast has the special colour of its species.
var special_colour := false


## The look of a beast with [param genome]. Without a genome, or without the genes for a trait, the
## beast looks like its species.
static func of(genome: Genome, config: GeneticsConfig) -> Appearance:
	var look := Appearance.new()
	if genome == null:
		return look
	if genome.has_group(GeneGroups.SIZE):
		var share := genome.get_value(GeneGroups.SIZE) / float(StatFormula.MAX_IV)
		look.size_scale = lerpf(config.size_scale_min, config.size_scale_max, share)
	if genome.has_group(GeneGroups.COLOUR):
		look.special_colour = genome.get_value(GeneGroups.COLOUR) >= config.special_colour_min
	return look


## E.g. "Size 104 % · Special colour".
func describe() -> String:
	var text := "Size %d %%" % roundi(size_scale * 100.0)
	return text + " · Special colour" if special_colour else text
```

`core/genetics/genetics_config.gd`, append:

```gdscript
@export_group("Appearance")
## Model scale at size value 0 and 31 (spec §6).
@export_range(0.1, 3.0, 0.01) var size_scale_min: float = 0.85
@export_range(0.1, 3.0, 0.01) var size_scale_max: float = 1.15
## Lowest colour value (0–31) that shows the special colour (spec §6).
@export_range(1, 31) var special_colour_min: int = 26
```

`core/combat/beast_species_data.gd`, after `model_scale`:

```gdscript
## The special colour (Breeding spec §6) as a change of the model's texture: hue shift in turns
## (0–1), factor on the saturation and factor on the brightness. Almost grey models need more
## saturation, because a hue shift alone is invisible on them.
@export_range(0.0, 1.0, 0.01) var special_hue_shift: float = 0.0
@export_range(0.0, 10.0, 0.1) var special_saturation: float = 1.0
@export_range(0.1, 5.0, 0.1) var special_brightness: float = 1.0
```

`core/combat/data_validator.gd`, in `validate_genetics_config` before `return errors`:

```gdscript
	if config.size_scale_min <= 0.0 or config.size_scale_max < config.size_scale_min:
		errors.append("GeneticsConfig: size_scale_min must be > 0 and at most size_scale_max")
	if config.special_colour_min < 1 or config.special_colour_min > StatFormula.MAX_IV:
		errors.append("GeneticsConfig: special_colour_min must be 1-%d" % StatFormula.MAX_IV)
```

and in `validate_species` after the `model_scale` check:

```gdscript
	if species.special_hue_shift < 0.0 or species.special_hue_shift > 1.0:
		errors.append("%s: special_hue_shift must be between 0 and 1" % label)
	if species.special_saturation < 0.0:
		errors.append("%s: special_saturation must not be negative" % label)
	if species.special_brightness <= 0.0:
		errors.append("%s: special_brightness must be > 0" % label)
```

`data/species/*.tres`: append the values of the table above below `model_scale`; values equal to the default
(shift 0, saturation 1, brightness 1) are left out, as the editor does.

- [ ] **Step 4: Tests pass; commit** `feat: size and colour genes give a beast its look`

---

### Task 2: One model builder

- [ ] **Step 1: Failing tests**

`tests/battle/test_beast_model.gd`:

```gdscript
extends GutTest
## Tests for BeastModel and the looks of BeastActor and BeastPortrait (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const CACTORO := "res://assets/models/quaternius_ultimate_monsters/Cactoro.gltf"


func _species() -> BeastSpeciesData:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	species.model_scale = 0.5
	species.special_hue_shift = 0.3
	species.special_saturation = 2.0
	species.special_brightness = 1.5
	return species


func _look(size_scale: float, special: bool = false) -> Appearance:
	var look := Appearance.new()
	look.size_scale = size_scale
	look.special_colour = special
	return look


## The override materials of every surface below [param root].
func _overrides(root: Node) -> Array:
	var materials := []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			materials.append(mesh.get_surface_override_material(surface))
	return materials


func _actor(look: Appearance) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(_species(), 0, null, look)
	add_child_autofree(actor)
	return actor


func _portrait(look: Appearance) -> BeastPortrait:
	var portrait := BeastPortrait.new()
	portrait.setup(_species(), true, look)
	add_child_autofree(portrait)
	return portrait


func test_the_scale_is_species_times_beast() -> void:
	var model: Node3D = autofree(BeastModel.create(_species(), _look(1.1)))
	assert_almost_eq(model.scale, Vector3.ONE * 0.55, Vector3.ONE * 0.001)
	var plain: Node3D = autofree(BeastModel.create(_species()))
	assert_almost_eq(plain.scale, Vector3.ONE * 0.5, Vector3.ONE * 0.001)


func test_the_base_colour_keeps_the_imported_material() -> void:
	var overrides := _overrides(autofree(BeastModel.create(_species(), _look(1.0))))
	assert_gt(overrides.size(), 0)
	for material: Variant in overrides:
		assert_null(material)


func test_the_special_colour_recolours_every_surface() -> void:
	var overrides := _overrides(autofree(BeastModel.create(_species(), _look(1.0, true))))
	assert_gt(overrides.size(), 0)
	for material: ShaderMaterial in overrides:
		assert_not_null(material)
		assert_not_null(material.get_shader_parameter("albedo_texture"))
		assert_almost_eq(float(material.get_shader_parameter("hue_shift")), 0.3, 0.001)
		assert_almost_eq(float(material.get_shader_parameter("saturation")), 2.0, 0.001)
		assert_almost_eq(float(material.get_shader_parameter("brightness")), 1.5, 0.001)


## The imported mesh is shared by all beasts of a species.
func test_a_special_beast_does_not_recolour_the_others() -> void:
	autofree(BeastModel.create(_species(), _look(1.0, true)))
	for material: Variant in _overrides(autofree(BeastModel.create(_species()))):
		assert_null(material)


func test_the_look_of_a_genome_uses_the_live_config() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var genome := Genome.random(rng)
	var expected := Appearance.of(genome, load(GeneticsConfig.PATH) as GeneticsConfig)
	assert_eq(BeastModel.appearance_of(genome).size_scale, expected.size_scale)
	assert_eq(BeastModel.appearance_of(null).size_scale, 1.0)


func test_an_actor_shows_its_look() -> void:
	var actor := _actor(_look(1.15, true))
	var model := actor.get_node("Model").get_child(0) as Node3D
	assert_almost_eq(model.scale, Vector3.ONE * 0.575, Vector3.ONE * 0.001)
	assert_true(_overrides(model)[0] is ShaderMaterial)


func test_only_the_model_and_the_hp_bar_follow_the_size() -> void:
	var small := _actor(_look(0.85))
	var large := _actor(_look(1.15))
	assert_gt(
		(large.get_node("HpBar") as Node3D).position.y,
		(small.get_node("HpBar") as Node3D).position.y
	)
	for actor: BeastActor in [small, large]:
		assert_eq(actor.scale, Vector3.ONE)
		var capsule := (actor.get_node("CollisionShape3D") as CollisionShape3D).shape
		assert_almost_eq((capsule as CapsuleShape3D).height, 1.6, 0.0001)
		assert_eq((capsule as CapsuleShape3D).radius, 0.5)
		assert_eq((actor.get_node("TeamRing") as Node3D).scale, Vector3.ONE)


## Same camera, larger model: the size shows in the portrait.
func test_a_portrait_shows_size_and_colour() -> void:
	var small := _portrait(_look(0.85))
	var large := _portrait(_look(1.15, true))
	var cameras := []
	var scales := []
	for portrait: BeastPortrait in [small, large]:
		var camera: Camera3D = portrait.find_children("*", "Camera3D", true, false)[0]
		cameras.append(camera.transform)
		scales.append((portrait.get_child(0).get_child(0) as Node3D).scale.x)
	assert_eq(cameras[0], cameras[1])
	assert_almost_eq(float(scales[1]) / float(scales[0]), 1.15 / 0.85, 0.001)
	assert_null(_overrides(small)[0])
	assert_true(_overrides(large)[0] is ShaderMaterial)
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`battle/util/special_colour.gdshader`:

```glsl
shader_type spatial;
// The special colour of a beast (Breeding spec §6): the model's texture with a shifted hue and scaled
// saturation and brightness. Otherwise it looks like the imported material (rough, not metallic).

uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float hue_shift = 0.0;
uniform float saturation = 1.0;
uniform float brightness = 1.0;

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec3 hsv = rgb_to_hsv(texture(albedo_texture, UV).rgb * albedo_color.rgb);
	hsv.x = fract(hsv.x + hue_shift);
	hsv.y = min(hsv.y * saturation, 1.0);
	hsv.z = min(hsv.z * brightness, 1.0);
	ALBEDO = hsv_to_rgb(hsv);
	ROUGHNESS = 1.0;
}
```

`battle/util/beast_model.gd`:

```gdscript
class_name BeastModel
extends RefCounted
## Builds the 3D model of a beast (Breeding spec §6): the species' model in the beast's size and
## colour. The only place that does, so battle and portraits always look the same.

const SPECIAL_SHADER := preload("res://battle/util/special_colour.gdshader")


## The model of [param species] (it must have a model_scene) with the look [param appearance]
## (null = like the species). It faces +Z, as imported.
static func create(species: BeastSpeciesData, appearance: Appearance = null) -> Node3D:
	var look := appearance if appearance != null else Appearance.new()
	var model := species.model_scene.instantiate() as Node3D
	model.scale = Vector3.ONE * species.model_scale * look.size_scale
	if look.special_colour:
		_recolour(model, species)
	return model


## The look of a beast with [param genome] (null = like its species) under the live GeneticsConfig.
static func appearance_of(genome: Genome) -> Appearance:
	return Appearance.of(genome, load(GeneticsConfig.PATH) as GeneticsConfig)


## Overrides the materials on the mesh nodes; the mesh itself is shared by the whole species.
static func _recolour(model: Node3D, species: BeastSpeciesData) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = SPECIAL_SHADER
			material.set_shader_parameter("albedo_texture", source.albedo_texture)
			material.set_shader_parameter("albedo_color", source.albedo_color)
			material.set_shader_parameter("hue_shift", species.special_hue_shift)
			material.set_shader_parameter("saturation", species.special_saturation)
			material.set_shader_parameter("brightness", species.special_brightness)
			node.set_surface_override_material(surface, material)
```

`battle/beast_actor/beast_actor.gd`: a public `var appearance: Appearance` below `state`; `setup` and
`_build_model`:

```gdscript
## [param stats] null = computed from the species' base values at StatConfig.default_level.
## [param look] null = like the species.
func setup(
	species: BeastSpeciesData, team: int, stats: StatBlock = null, look: Appearance = null
) -> void:
	if stats == null:
		var config := load(STAT_CONFIG_PATH) as StatConfig
		stats = StatBlock.compute(species, config.default_level, config)
	state = BeastState.new(species, team, stats)
	appearance = look if look != null else Appearance.new()
```

```gdscript
func _build_model() -> void:
	if state.species.model_scene != null:
		var model := BeastModel.create(state.species, appearance)
		model.rotation.y = MODEL_YAW_OFFSET
		_model_root.add_child(model)
		_animation_player = _find_animation_player(model)
	else:
		_model_root.add_child(_make_placeholder())
```

`ui/hud/beast_portrait.gd`: `setup(species, look_right, appearance = null)` builds the model with
`BeastModel.create(species, appearance)` and frames it at the standard size:

```gdscript
	var model := BeastModel.create(species, appearance)
	viewport.add_child(model)
	_play_idle(model)
	# Framed at the species' standard size, so a large beast fills more of the picture.
	var bounds := MeshBounds.of(model)
	var standard := AABB(bounds.position * species.model_scale, bounds.size * species.model_scale)
	viewport.add_child(_make_camera(standard, look_right))
```

- [ ] **Step 4: Tests pass** (also `test_beast_actor*`, `test_slot_card`, `test_battle_hud`); commit
  `feat: one model builder for battle and portraits`

---

### Task 3: The look in battle

- [ ] **Step 1: Failing tests**

`tests/battle/test_appearance_in_battle.gd`:

```gdscript
extends GutTest
## Tests that the look of an individual beast reaches the battle and its HUD (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")


func _beast() -> BeastInstance:
	var beast := Fx.save_of(["glutschwinge"], [1]).collection.find(1)
	Genes.set_value(beast.genome, GeneGroups.SIZE, 31)
	Genes.set_value(beast.genome, GeneGroups.COLOUR, 30)
	return beast


func _setup(beast: BeastInstance) -> BattleSetup:
	var own := TeamSetup.new()
	own.members.append(TeamMember.of_beast(beast))
	return Fx.battle_setup([own, Fx.team_setup(1)])


func test_the_lineup_carries_the_genome() -> void:
	var beast := _beast()
	var lineups := _setup(beast).get_lineups()
	assert_eq((lineups[0][0] as Combatant).genome, beast.genome)
	assert_null((lineups[1][0] as Combatant).genome, "a placeholder beast")


func test_the_battle_and_the_hud_show_the_look() -> void:
	var arena: Arena = ARENA_SCENE.instantiate()
	add_child_autofree(arena)
	var controller := BeastAIController.new()
	controller.arena_half_size = arena.half_size
	controller.autonomous = false
	arena.add_child(controller)
	await wait_until(func() -> bool: return arena.is_navigation_ready, 3.0)
	var manager := BattleManager.new()
	add_child_autofree(manager)
	manager.setup(arena, controller, _setup(_beast()).get_lineups())
	var actors := manager.get_actors()
	assert_almost_eq(actors[0].appearance.size_scale, 1.15, 0.001)
	assert_true(actors[0].appearance.special_colour)
	assert_eq(actors[1].appearance.size_scale, 1.0)
	assert_false(actors[1].appearance.special_colour)
	var hud := BattleHud.new()
	add_child_autofree(hud)
	hud.setup(actors)
	var portrait := hud.get_cards(0)[0].portrait
	var mesh: MeshInstance3D = portrait.find_children("*", "MeshInstance3D", true, false)[0]
	assert_true(mesh.get_surface_override_material(0) is ShaderMaterial)
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`core/battle/combatant.gd`, below `defects`:

```gdscript
## The beast's own genome (read only) for its look (Breeding spec §6); null = like the species.
var genome: Genome
```

`core/battle/battle_setup.gd`, the branch for individual beasts in `_team_lineup`:

```gdscript
		if member.beast != null:
			var beast := member.beast
			var combatant := Combatant.new(
				copy, beast.level, beast.get_ivs(), beast.training, beast.get_defects()
			)
			combatant.genome = beast.genome
			lineup.append(combatant)
```

`battle/battle_manager.gd`, `_spawn`:

```gdscript
	actor.setup(combatant.species, team, stats, BeastModel.appearance_of(combatant.genome))
```

`ui/hud/beast_card.gd`:

```gdscript
	portrait.setup(actor.state.species, not mirrored, actor.appearance)
```

- [ ] **Step 4: Tests pass; commit** `feat: beasts fight in their own size and colour`

---

### Task 4: Portraits in team select and collection

- [ ] **Step 1: Failing tests**

`tests/ui/test_portrait_frame.gd`:

```gdscript
extends GutTest
## Tests for PortraitFrame and the portraits of individual beasts (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")

var _save: SaveData


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "glutschwinge"], [1, 2])
	Genes.set_value(_save.collection.find(1).genome, GeneGroups.COLOUR, 0)
	Genes.set_value(_save.collection.find(2).genome, GeneGroups.COLOUR, 31)


func _portraits(root: Node) -> Array:
	return root.find_children("*", "TextureRect", true, false).filter(
		func(node: Node) -> bool: return node is BeastPortrait
	)


func _is_special(portrait: BeastPortrait) -> bool:
	var mesh: MeshInstance3D = portrait.find_children("*", "MeshInstance3D", true, false)[0]
	return mesh.get_surface_override_material(0) is ShaderMaterial


func test_the_portrait_is_rebuilt_only_for_another_beast() -> void:
	var frame := PortraitFrame.new()
	add_child_autofree(frame)
	var first := _save.collection.find(1)
	frame.show_beast(first, true)
	var before := frame.get_portrait()
	assert_false(_is_special(before))
	frame.show_beast(first, true)
	assert_eq(frame.get_portrait(), before)
	frame.show_beast(_save.collection.find(2), true)
	assert_ne(frame.get_portrait(), before, "same species, another beast")
	assert_true(_is_special(frame.get_portrait()))
	assert_false(before.visible, "hidden until it is freed")
	frame.show_species(first.species, true)
	assert_false(_is_special(frame.get_portrait()), "the species in its base colour")
	frame.clear()
	assert_null(frame.get_portrait())
	await wait_process_frames(1)
	assert_eq(_portraits(frame), [])


func test_a_slot_card_shows_the_beast() -> void:
	var card := SlotCard.new()
	card.setup(Color.RED, true, [])
	add_child_autofree(card)
	card.show_member(TeamMember.of_beast(_save.collection.find(1)))
	card.show_member(TeamMember.of_beast(_save.collection.find(2)))
	await wait_process_frames(1)
	assert_eq(_portraits(card).size(), 1)
	assert_true(_is_special(_portraits(card)[0]))


func test_a_roster_tile_shows_the_beast() -> void:
	for id: int in [1, 2]:
		var tile := RosterTile.new()
		add_child_autofree(tile)
		tile.setup_beast(_save.collection.find(id))
		assert_eq(tile.species, _save.collection.find(id).species)
		assert_eq(_portraits(tile).size(), 1)
		assert_eq(_is_special(_portraits(tile)[0]), id == 2)


func test_the_collection_shows_portrait_and_traits() -> void:
	var panel := BeastDetailPanel.new()
	panel.setup(load(BeastActor.STAT_CONFIG_PATH) as StatConfig, load(XpConfig.PATH) as XpConfig)
	add_child_autofree(panel)
	var beast := _save.collection.find(2)
	Genes.set_value(beast.genome, GeneGroups.SIZE, 0)
	panel.show_beast(beast, false)
	assert_eq(panel.get_appearance_text(), "Size 85 % · Special colour")
	assert_eq(_portraits(panel).size(), 1)
	assert_true(_is_special(_portraits(panel)[0]))
	var before: BeastPortrait = _portraits(panel)[0]
	panel.show_beast(beast, false)
	assert_eq(_portraits(panel), [before], "a new name or focus keeps the portrait")
```

- [ ] **Step 2: Run them, expect failures**

- [ ] **Step 3: Implementation**

`ui/hud/portrait_frame.gd`:

```gdscript
class_name PortraitFrame
extends Control
## Holds the portrait of one beast or species and rebuilds it only when another one is shown: a
## portrait renders its own small 3D world. Give it a custom_minimum_size.

var _species: BeastSpeciesData
var _beast: BeastInstance
var _portrait: BeastPortrait


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param beast] in its own size and colour. [param look_right]: see BeastPortrait.setup.
func show_beast(beast: BeastInstance, look_right: bool) -> void:
	_show(beast.species, beast, look_right)


## Shows [param species] without individual traits.
func show_species(species: BeastSpeciesData, look_right: bool) -> void:
	_show(species, null, look_right)


func clear() -> void:
	_show(null, null, false)


## The shown portrait; null when the frame is empty.
func get_portrait() -> BeastPortrait:
	return _portrait


func _show(species: BeastSpeciesData, beast: BeastInstance, look_right: bool) -> void:
	if species == _species and beast == _beast:
		return
	_species = species
	_beast = beast
	if _portrait != null:
		# Hidden until the queued free: it may stay in the tree for the rest of the frame.
		_portrait.visible = false
		_portrait.queue_free()
		_portrait = null
	if species == null:
		return
	_portrait = BeastPortrait.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var genome := beast.genome if beast != null else null
	_portrait.setup(species, look_right, BeastModel.appearance_of(genome))
	add_child(_portrait)
```

`ui/team_select/slot_card.gd`: `_portrait_holder` becomes a `PortraitFrame` (without the `mouse_filter` line),
`_shown_species` goes, and `_show` takes the member whose portrait is shown (null = none):

```gdscript
func show_member(member: TeamMember) -> void:
	_type_picker.visible = false
	if member == null:
		_show(null, "Empty", "click, then pick")
	elif member.random:
		_show(null, "Random", "drawn at battle start")
	elif member.species.training_dummy:
		_show(null, member.species.display_name, "")
		_type_picker.visible = true
		_type_picker.select(_types.find(member.dummy_type))
	else:
		var detail := RosterTile.type_names(member.species.creature_types)
		if member.beast != null:
			detail = "Level %d · %s" % [member.get_level(), detail]
		_show(member, member.get_display_name(), detail)
```

```gdscript
## Shows [param title] / [param detail] and the portrait of [param member] (none for null).
func _show(member: TeamMember, title: String, detail: String) -> void:
	_title.text = title
	_detail.text = detail
	if member == null:
		_portrait_frame.clear()
	elif member.beast != null:
		_portrait_frame.show_beast(member.beast, _look_right)
	else:
		_portrait_frame.show_species(member.species, _look_right)
```

`ui/team_select/roster_tile.gd`: both setups share the portrait:

```gdscript
func setup_species(tile_species: BeastSpeciesData) -> void:
	_build_portrait_tile(tile_species, null)
	_title.text = tile_species.display_name
	_detail.text = type_names(tile_species.creature_types)


## A tile of the collection beast [param instance]: portrait, name, species and level.
func setup_beast(instance: BeastInstance) -> void:
	beast = instance
	_build_portrait_tile(instance.species, instance.genome)
	_title.text = instance.get_display_name()
	_detail.text = "%s · Level %d" % [instance.species.display_name, instance.level]
```

```gdscript
## [param genome] gives the portrait its size and colour (null = like the species).
func _build_portrait_tile(tile_species: BeastSpeciesData, genome: Genome) -> void:
	species = tile_species
	var box := _build()
	var portrait := BeastPortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(tile_species, true, BeastModel.appearance_of(genome))
	box.add_child(portrait)
	box.move_child(portrait, 0)
```

`ui/collection/beast_detail_panel.gd`: the portrait stands left of name, species, traits and level.

```gdscript
const PORTRAIT_SIZE := 128
```

```gdscript
var _portrait := PortraitFrame.new()
var _appearance := Label.new()
```

```gdscript
	_details.add_child(_build_header())
```

```gdscript
## Portrait on the left; name, species, size and colour, and level on the right.
func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	header.add_child(_portrait)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_child(_name)
	lines.add_child(_species)
	lines.add_child(_appearance)
	lines.add_child(_level)
	header.add_child(lines)
	return header
```

In `show_beast`:

```gdscript
	_portrait.show_beast(beast, true)
	_appearance.text = BeastModel.appearance_of(beast.genome).describe()
```

```gdscript
## The size and colour line, e.g. "Size 104 % · Special colour".
func get_appearance_text() -> String:
	return _appearance.text
```

- [ ] **Step 4: Tests pass** (also `test_slot_card`, `test_beast_tiles`, `test_beast_detail_panel`,
  `test_collection_screen`, `test_team_select_*`); commit `feat: portraits show the individual beast`

---

### Task 5: Spec and final checks

- [ ] **Step 1:** Spec §6: `special_hue_shift`, `special_saturation` and `special_brightness` set the special
  colour, with the reason; portraits are framed at the standard size. §9.2: the details name size and special
  colour. Commit `docs: special colours need saturation and brightness`.
- [ ] **Step 2:** Lint clean; full suite passes and grew by the new tests.
- [ ] **Step 3:** Look at screenshots: all six species in base and special colour, small and large; the
  collection at a small and a normal window size; a battle with special beasts of different sizes.
- [ ] **Step 4:** Summarize, ask the user to test, and wait for approval before merging and ticking
  "Beast appearance" in `ROADMAP.md`.
