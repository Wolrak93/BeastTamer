# BeastTamer — Breeding Design (Cycle 3, sub-project 3)

Date: 2026-12-22 · Status: approved by user in brainstorming, written spec awaiting review ·
Builds on: `2026-12-20-individual-beasts-design.md` (Cycle 3.2)

## 1. Goal

The player breeds beasts. A child inherits its genes from both parents, including hidden gene defects.
Breeding within one family makes defects meet and turn into visible ailments, so a line needs fresh
blood from time to time. Two new outward traits, size and colour, give breeding a second goal besides
the stats.

Out of scope for this sub-project:
- catching beasts and wild encounters (sub-project 4)
- hybrids with mixed types, base stats or abilities
- effects of size or colour on combat
- a gene analysis that reveals hidden alleles to the player (possible later, Cycle 4)

## 2. Decisions

| Topic | Decision |
|---|---|
| Who can breed | Same species, or species that share a breeding group; one female and one male |
| Breeding groups | Each creature type belongs to one of 5 groups; a species is in the groups of its types |
| Child's species | The mother's |
| Sex | Fixed per beast, 50/50; some species are genderless and take the missing role |
| Genderless species | Funkenwerk and Felsbrecher; if both parents are genderless, the player picks the mother |
| Inheritance | One random allele per gene from each parent, active or recessive at random (Cycle 3.2 spec §2) |
| Origin of defects | Random mutation: every inherited allele breaks with a 1 % chance, related parents or not |
| Defects of new beasts | 5 % of the alleles of every newly generated beast are broken; starters and enemies carry at most one broken allele per gene, so only bred and wild beasts can have ailments |
| Effect of a defect | Only when both alleles of a gene are broken: the gene counts 0, and a stat gene also causes an ailment of −10 % on that stat |
| Size | 4 genes, model scale 85–115 %, looks only |
| Colour | 4 genes; every species has a base and a special colour, which shows from a value of 29; looks only |
| Limit | An egg needs 1 hour of real time, also while the game is closed; both parents are bound until it hatches |
| Child | Hatches at level 1 (starters keep level 5); its genes are fixed when the egg is laid |
| Visibility | Ailments, parents and a warning for related pairs are visible; hidden broken alleles stay secret |

## 3. Pairing

### 3.1 Breeding groups

`CreatureTypeData` gets a `breeding_group`. `DataValidator` rejects a creature type without one.

| Group | Creature types |
|---|---|
| Nature | Plant, Insect, Beast, Fey |
| Scaled | Dragon, Aquatic, Avian |
| Mineral | Rock, Construct |
| Elemental | Blaze, Charged, Frost |
| Dark | Undead, Fiend, Aberration, Ooze |

A species with two types can be in two groups and then links them. Today this gives four pairs of
different species: Dornranke–Aschmotte (Nature), Gezeitenschlund–Glutschwinge (Scaled),
Glutschwinge–Funkenwerk (Elemental) and Funkenwerk–Felsbrecher (Mineral).

### 3.2 Sex

> The two guaranteed pairs no longer hold: a new game has one starter (New game spec §5.6).

- `BeastInstance.sex`: `FEMALE`, `MALE` or `NONE`. It is `NONE` exactly for species with the new flag
  `BeastSpeciesData.genderless`. All others are female or male with equal chance.
- Starters draw their sex like every other beast. Two pairs work in every new game, because one side is
  genderless: Glutschwinge–Funkenwerk and Funkenwerk–Felsbrecher. Dornranke–Aschmotte and
  Gezeitenschlund–Glutschwinge each need opposite sexes (50 %).

### 3.3 Pair rules (`BreedingRules`, `core/breeding/`, pure logic)

A pair is valid when all of these hold; otherwise the check returns the first reason that fails:

1. The two are different beasts.
2. Neither is the parent of an egg that has not hatched.
3. They have the same species or share a breeding group.
4. They are not both female and not both male.

Roles: a female is the mother and a male the father. A genderless beast takes the role that is left. If
both are genderless, the first one selected is the mother, and the player can swap the two.

### 3.4 Kinship

Each beast stores the ids of its parents (`mother_id`, `father_id`) and its four grandparents
(`grandparent_ids`); 0 means unknown. Ids are never reused, so this also works after a release. Two beasts
are related when their sets of own id, parents and grandparents (without 0) overlap. This covers siblings,
half-siblings, parent and child, grandparent and grandchild, aunts and uncles, and first cousins.

Kinship only triggers the warning. It does not change any chance: related beasts carry the same broken
alleles, and that alone makes defects meet more often.

## 4. Genetics

### 4.1 New gene groups

`GeneGroups` gets `size` and `colour` with 4 genes each. Their value is computed like an IV: the floored
sum of the four expressed values, 0–31. A full genome then has 11 groups with 44 genes.

### 4.2 Expression

A gene is **defective** when both of its alleles are broken. A defective gene has the expressed value 0;
every other gene has the value of its active allele. This applies to all groups. A broken allele keeps
its stored value, but the value never counts.

### 4.3 Inheritance

For every gene of the child:

1. Take one of the two alleles of the mother's gene and one of the father's, each with a 50 % chance.
2. Copy both; a child never shares allele objects with its parents.
3. Each intact copy breaks with `mutation_chance`. A broken allele never heals.
4. One of the two becomes active with a 50 % chance. If exactly one is broken, it is the recessive one
   (`Gene` already enforces this).

If a parent lacks a group, that parent's alleles for it are drawn at random.

### 4.4 New beasts

`BeastInstance.create` draws random genomes in which each allele is broken with `wild_broken_chance`.
This replaces the Cycle 3.2 rule that random alleles are never broken.

Only wild beasts (sub-project 4, and the debug generator until then) keep genes with two broken alleles:
about 9 % of them have at least one ailment (36 stat genes, each defective with 0.25 %). For starters and
enemies `Genome.mend_defective_genes` makes the active allele of such a gene intact; the other one stays
broken. They pass defects on, but never have an ailment themselves.

A simulation in the brainstorming showed why these hidden defects are needed. Average number of defective
stat genes (of 36) with `mutation_chance` 1 %:

| Generation | Siblings only, no defects at the start | Siblings only, 5 % at the start | A new unrelated mate every time, 5 % |
|---|---|---|---|
| 3 | 0.1 | 0.9 | 0.2 |
| 5 | 0.5 | 1.6 | 0.2 |
| 8 | 1.3 | 2.7 | 0.2 |
| 12 | 2.4 | 4.0 | 0.2 |

### 4.5 `GeneticsConfig` (`data/genetics_config.tres`)

| Field | Start value |
|---|---|
| `mutation_chance` | 0.01 |
| `wild_broken_chance` | 0.05 |
| `size_scale_min`, `size_scale_max` | 0.85, 1.15 |
| `special_colour_min` | 29 |
| `incubation_seconds` | 3600 |
| `child_level` | 1 |

The `ailment_penalty` (0.10) is in `StatConfig`, because it belongs to the stat formula and `StatConfig`
reaches every place that computes stats. The ailment names (§5) are constants in `Ailments`.

## 5. Ailments

A stat with at least one defective gene has the ailment of that stat. Every defective gene costs
`ailment_penalty` of the finished stat, so 10–40 %:

```
stat = max(1, round(stat_formula(...) · (1 − ailment_penalty · defective_genes)))
```

| Stat | Ailment | Stat | Ailment | Stat | Ailment |
|---|---|---|---|---|---|
| HP | Weak Heart | Precision | Clouded Eyes | Resolve | Frail Spirit |
| Strength | Brittle Muscles | Agility | Stiff Joints | Speed | Lame Leg |
| Toughness | Thin Hide | Willpower | Faint Mind | Reflex | Dull Nerves |

- `StatBlock.compute` and `Combatant` take the number of defective genes per stat (nine values; empty =
  none). Move speed and cooldown factor follow from the reduced Speed.
- Placeholder beasts (`data/battles/`, balance runs without `-RandomGenomes`) and training dummies have no
  ailments.
- At level 1 all stats are 5 or 6 (HP 11 or 12), so one ailment changes almost nothing there. It grows with
  the level, like the IVs.

## 6. Appearance

- `Appearance` (`core/genetics/`): `size_scale` and `special_colour`, computed from the genome and
  `GeneticsConfig`. The scale is linear between minimum and maximum over the size value 0–31. Beasts
  without a genome have scale 1.0 and the base colour.
- With random genes about 1 in 1,200 beasts shows the special colour (slightly fewer with defects).
- `BeastSpeciesData.special_hue_shift` (0–1), `special_saturation` and `special_brightness` (factors) set the
  special colour of a species. All six models have one material with one colour texture, so a small shader is
  enough. The hue shift alone is not: Aschmotte, Funkenwerk and Glutschwinge are almost grey and need more
  saturation and brightness.
- One shared model builder creates the model, its scale and its material for both `BeastActor` and
  `BeastPortrait`. Hit areas, reach, navigation and team ring do not change with the size.
- Portraits frame the model at the standard size of its species, so a large beast fills more of the picture.

## 7. Eggs

`Egg` (`core/breeding/`): `laid_at` (Unix time) and `child`, a finished `BeastInstance` with id 0. The parents
of an egg are the `mother_id` and `father_id` of its child.

- **Laying:** `Breeding.breed` checks the pair, builds the child (species of the mother, sex, genome,
  ancestry, `child_level`, default loadout, automatic training) and returns the egg. The egg goes into
  `SaveData.eggs`, and the game is saved. Loading again before it hatches therefore changes nothing.
- **Bound parents:** a beast is bound while it is a parent in `SaveData.eggs`. There is no separate flag.
  Bound beasts can fight and gain XP, but they cannot breed or be released.
- **Hatching:** once `incubation_seconds` have passed, the player can hatch the egg. The child joins the
  collection and gets its id, the egg is removed, the parents are free, and the game is saved.
- **Clock:** `core/` gets the current time as a parameter. If `laid_at` lies in the future (the system
  clock was set back), it is set to the current time, so an egg never takes longer than
  `incubation_seconds` from now. Setting the clock forward is possible and accepted in single-player.

## 8. Saving

### 8.1 Schema version 2

- Per beast: `sex` (`"female"`, `"male"`, `"none"`), `mother_id`, `father_id`, `grandparent_ids`. The
  genome gains the groups `size` and `colour`.
- Per save: `eggs`, a list of `laid_at` and `child` (a beast entry without id, with the ids of its parents).

### 8.2 Old saves (version 1)

On load every beast gets a random sex (`NONE` for genderless species), random intact size and colour genes,
unknown parents and no broken alleles. IVs, level, XP, training and loadout stay as they are. `GameSession`
writes the save right after it opened a version 1 slot, so the random values are drawn only once. Reading a
slot for the save select screen never writes.

### 8.3 Error handling

| Case | Behaviour |
|---|---|
| Sex missing, unknown or not matching `genderless` | Drawn anew (or `NONE`), with a warning |
| Size or colour group missing or with a wrong gene count | Filled with random intact genes, with a warning |
| Ancestor id negative or not a number | 0, with a warning |
| Child of an egg cannot be loaded (e.g. unknown species) | The raw egg is kept and written back unchanged; it binds nobody |
| Parent of an egg not in the collection | The egg stays and can hatch |
| `laid_at` of an egg missing or invalid | The egg is ready at once, with a warning |

## 9. Screens

### 9.1 Breeding (`ui/breeding/`)

Reached from the collection with "Breeding"; "Back (Esc)" returns there.

- **Left:** the own beasts, sorted as in the collection, with sex. Once one parent is selected, beasts that
  do not fit are greyed out and show the reason (§3.3).
- **Middle:** the pair with portraits, IVs and ailments, the species of the child, the warning "Closely
  related: higher risk of ailments", "Swap" for two genderless parents, and "Breed".
- **Right:** the eggs with parents and remaining time, updated every second. A finished egg shows "Hatch",
  and the new beast is then presented with its portrait, sex, IVs and ailments.

### 9.2 Collection (changes)

- The details also show portrait, sex, size, special colour, ailments and parents. A parent that is no longer
  in the collection is shown as "released", an unknown one as "unknown".
- The stat table shows the reduced values and marks stats with an ailment.
- "Release" is disabled for bound parents, with the note "Has an egg".
- Debug builds: the allele view also shows size and colour, and a button finishes all eggs at once.

## 10. Delivery (feature branches)

1. `feature/inheritance`: `GeneticsConfig`, size and colour groups, expression, broken alleles in new
   beasts, sex, breeding groups, inheritance with mutation, `BreedingRules`, kinship, and schema version 2
   for beasts (sex, ancestry) with loading of old saves (§8.2)
2. `feature/ailments`: ailments in `StatBlock` and `Combatant`, shown in the collection
3. `feature/beast-appearance`: `Appearance`, hue shader, shared model builder, special colours, portrait in
   the collection
4. `feature/eggs`: `Egg`, `Breeding`, bound parents, saving of eggs
5. `feature/breeding-screen`: breeding screen, navigation, parents in the collection, debug button
6. `feature/breeding-balancing`: a headless simulation of breeding lines (siblings only, fresh mates,
   selection by IV) and balance runs with the random genomes of wild beasts, so that ailments occur;
   results in `docs/balance.md`

Sex and ancestry are saved from branch 1 on, so every merged state keeps saves intact. The list of eggs
comes with branch 4 under the same schema version; a save without it has no eggs.

## 11. Testing

GUT unit tests for every new `core/` unit, in particular:

- **Inheritance:** each child allele comes from the right parent; no shared objects; 50 % chances and
  mutation rate over many seeded draws; broken alleles never heal and are recessive next to an intact one.
- **Expression:** a defective gene counts 0 in all groups; one broken allele changes nothing.
- **New beasts:** starters and enemies never have a defective gene, wild beasts can.
- **Pairs:** every reason of §3.3, both genderless cases, all species pairs of §3.1, and that a
  starter collection has the two guaranteed pairs of §3.2 with every seed.
- **Kinship:** each relation of §3.4, unknown parents never count as related, released ancestors do.
- **Ailments:** 0–4 defective genes, rounding at level 1, minimum 1, placeholders unchanged.
- **Appearance:** limits of the scale, threshold of the special colour, beasts without a genome.
- **Eggs:** remaining time, clock set back, bound parents, hatching gives a new id.
- **Saving:** lossless round trip with eggs, a version 1 save (IVs unchanged, written once), every case of
  §8.3.
- **Screens:** select, grey out, breed, hatch, return to the collection, autosave.
- **Simulation:** the defect rates of §4.4 are reproduced with the real genome code, within a tolerance.
