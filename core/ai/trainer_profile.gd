class_name TrainerProfile
extends Resource
## How an AI trainer (EnemyCommander) plays: speed, accuracy and tactics. One file per
## difficulty in data/trainers/. Read by TrainerBrain (decisions) and EnemyCommander (timing).

@export var id: StringName = &"normal"
@export var display_name: String = "Normal"

@export_group("Timing")
## Seconds between two decisions.
@export var decision_interval: float = 0.5
## Seconds between deciding and the order taking effect (human-like reaction time).
@export var reaction_delay: float = 0.4

@export_group("Decisions")
## Chance to pick the best-scored special instead of a random useful one.
@export_range(0.0, 1.0) var decision_quality: float = 0.7
## Chance per decision that an idle beast uses a special at all (sets the pace).
@export_range(0.0, 1.0) var special_chance: float = 0.6
## Chance to order "Dodge now!" when a beast stands in an enemy telegraph (rolled once
## per telegraph and beast).
@export_range(0.0, 1.0) var dodge_chance: float = 0.5

@export_group("Tactics")
## Both beasts attack the enemy with the best type matchup / lowest HP.
@export var focus_fire: bool = true
## Picks stances by role (melee / ranged) and switches to a defensive one at low HP.
@export var manage_stances: bool = true
## HP fraction at or below which a beast counts as badly hurt.
@export_range(0.0, 1.0) var low_hp_fraction: float = 0.3
## Stance ids (data/stances/*.tres) used when managing stances.
@export var melee_stance: StringName = &"balanced"
@export var ranged_stance: StringName = &"keep_distance"
@export var low_hp_stance: StringName = &"evasive"
