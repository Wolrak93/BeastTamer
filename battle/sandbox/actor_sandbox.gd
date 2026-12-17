extends Node3D
## Manual check scene: 2 vs 2 beasts fighting autonomously (Cycle 1, items 3-4).
## Not part of the real battle flow; replaced by the battle scene in later items.
##
## Debug controls: left click = move order for the blue team, F1-F6 = blue team stance,
## T = beasts use their specials on their own (until the player commander exists),
## Enter = restart.

const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const MODEL_DIR := "res://assets/models/quaternius_ultimate_monsters/"
const STANCE_IDS: Array[StringName] = [
	&"balanced", &"keep_distance", &"seek_melee", &"evasive", &"reckless", &"protect_partner"
]
const D = DamageType.Type
## Beast names per team (index = team). Each team: one melee + one ranged beast.
## Team size follows from these lists; edit them to try other line-ups.
const TEAMS := [["Glutschwinge", "Dornranke"], ["Gezeitenschlund", "Funkenwerk"]]
## Special abilities per beast (ids of data/abilities/*.tres).
const SPECIALS := {
	"Glutschwinge": ["flame_blade", "fire_breath", "tail_slam"],
	"Felsbrecher": ["rock_smash", "quake", "taunt"],
	"Dornranke": ["thorn_volley", "spore_cloud", "root_grip"],
	"Aschmotte": ["acid_bite", "necrotic_dust", "dash"],
	"Gezeitenschlund": ["frost_wave", "tidal_slam", "shell_guard"],
	"Funkenwerk": ["arc_bolt", "shock_field", "overcharge"],
}
## Auto specials: every interval, each idle beast uses a random ready special with this chance.
const AUTO_SPECIAL_INTERVAL := 1.5
const AUTO_SPECIAL_CHANCE := 0.3
## Temporary roster until it exists as data (TODO item 10):
## [name, creature types, model, scale, hp, attack, defense, speed, reflex,
##  basic attack damage types, power, reach, cooldown]
const SANDBOX_BEASTS := [
	[
		"Glutschwinge",
		["dragon"],
		"Dragon_Evolved.gltf",
		0.6,
		110,
		12,
		10,
		4.5,
		0.5,
		[D.SLASHING],
		8.0,
		2.0,
		1.2
	],
	[
		"Felsbrecher",
		["rock"],
		"Tribal.gltf",
		0.55,
		160,
		10,
		15,
		3.2,
		0.3,
		[D.BLUDGEONING],
		9.0,
		2.2,
		1.6
	],
	["Dornranke", ["plant"], "Cactoro.gltf", 0.5, 90, 11, 9, 4.0, 0.5, [D.PIERCING], 6.0, 7.0, 1.4],
	[
		"Aschmotte",
		["insect", "undead"],
		"Ghost_Skull.gltf",
		0.55,
		90,
		10,
		9,
		5.0,
		0.7,
		[D.ACID],
		6.0,
		2.0,
		0.9
	],
	[
		"Gezeitenschlund",
		["aquatic"],
		"Fish.gltf",
		0.5,
		125,
		11,
		12,
		4.0,
		0.4,
		[D.BLUDGEONING],
		8.0,
		2.2,
		1.3
	],
	[
		"Funkenwerk",
		["construct"],
		"Alpaking_Evolved.gltf",
		0.55,
		85,
		12,
		9,
		4.2,
		0.5,
		[D.LIGHTNING],
		6.0,
		7.0,
		1.5
	],
]

var _controller: BeastAIController
var _blue_stance := 0
var _auto_specials := true
var _auto_special_timer := 0.0
var _rng := RandomNumberGenerator.new()

@onready var _arena: Arena = $Arena
@onready var _camera_rig: ArenaCamera = $ArenaCamera
@onready var _status_label: Label = $HelpOverlay/StatusLabel


func _ready() -> void:
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.set_physics_process(false)  # start fighting once navigation is ready
	_arena.add_child(_controller)
	_controller.hit.connect(_on_hit)
	_arena.navigation_ready.connect(func() -> void: _controller.set_physics_process(true))
	_spawn_teams()
	$BattleHud.setup(_controller.get_actors())


func _process(delta: float) -> void:
	if _auto_specials and _controller.is_physics_processing():
		_auto_special_timer -= delta
		if _auto_special_timer <= 0.0:
			_auto_special_timer = AUTO_SPECIAL_INTERVAL
			_use_random_specials()
	var alive := [0, 0]
	for actor in _controller.get_actors():
		if actor.state.is_alive():
			alive[actor.state.team] += 1
	var text := (
		"Blue stance: %s    ·    Auto specials: %s (T)"
		% [_stance_label(_blue_stance), "ON" if _auto_specials else "OFF"]
	)
	if alive[0] == 0 or alive[1] == 0:
		text += "    —    %s wins! (Enter: restart)" % ("Red" if alive[0] == 0 else "Blue")
	_status_label.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_restart"):
		get_tree().reload_current_scene()
		return
	if event.is_action_pressed("debug_auto_specials"):
		_auto_specials = not _auto_specials
		return
	for i in STANCE_IDS.size():
		if event.is_action_pressed("debug_stance_%d" % (i + 1)):
			_set_blue_stance(i)
			return
	if event.is_action_pressed("debug_move_order"):
		var point: Variant = _mouse_to_floor((event as InputEventMouse).position)
		if point == null:
			return
		var offset_index := 0
		for actor in _controller.get_actors():
			if actor.state.team == 0 and actor.state.is_alive():
				_controller.order_move(actor, point + Vector3(offset_index * 1.5, 0, 0))
				offset_index += 1


func _set_blue_stance(index: int) -> void:
	_blue_stance = index
	var stance := load("res://data/stances/%s.tres" % STANCE_IDS[index]) as StanceData
	for actor in _controller.get_actors():
		if actor.state.team == 0:
			actor.state.set_stance(stance)


func _stance_label(index: int) -> String:
	return "F%d %s" % [index + 1, String(STANCE_IDS[index]).capitalize()]


func _on_hit(
	_attacker: BeastActor,
	target: BeastActor,
	result: DamageCalculator.Result,
	_ability: AbilityData,
) -> void:
	DamageNumber.spawn(_arena, target.global_position, result)


func _spawn_teams() -> void:
	for team in TEAMS.size():
		var names: Array = TEAMS[team]
		for i in names.size():
			var actor: BeastActor = ACTOR_SCENE.instantiate()
			actor.setup(_make_species(_roster_entry(names[i])), team)
			_arena.add_child(actor)
			actor.global_position = _arena.get_spawn_position(team, i, names.size())
			actor.face_direction(_arena.get_spawn_facing(team))
			_controller.register(actor)


func _roster_entry(beast_name: String) -> Array:
	for entry: Array in SANDBOX_BEASTS:
		if entry[0] == beast_name:
			return entry
	assert(false, "Unknown sandbox beast: %s" % beast_name)
	return []


func _make_species(entry: Array) -> BeastSpeciesData:
	var species := BeastSpeciesData.new()
	species.display_name = entry[0]
	species.id = StringName(species.display_name.to_lower())
	for type_id: String in entry[1]:
		species.creature_types.append(
			load("res://data/creature_types/%s.tres" % type_id) as CreatureTypeData
		)
	species.model_scene = load(MODEL_DIR + entry[2])
	species.model_scale = entry[3]
	species.max_hp = entry[4]
	species.attack = entry[5]
	species.defense = entry[6]
	species.move_speed = entry[7]
	species.reflex = entry[8]
	var basic := AbilityData.new()
	basic.id = StringName("%s_basic" % species.id)
	basic.display_name = "Basic attack"
	basic.damage_types.assign(entry[9])
	basic.power = entry[10]
	basic.reach = entry[11]
	basic.cooldown = entry[12]
	species.basic_attack = basic
	for ability_id: String in SPECIALS[species.display_name]:
		species.specials.append(load("res://data/abilities/%s.tres" % ability_id) as AbilityData)
	return species


## Debug stand-in for the commanders: idle beasts randomly use a ready special on their
## current target (or the nearest enemy).
func _use_random_specials() -> void:
	for actor in _controller.get_actors():
		if not actor.state.is_alive() or _controller.has_ability_order(actor):
			continue
		if _rng.randf() > AUTO_SPECIAL_CHANCE:
			continue
		var target := _target_for(actor)
		var slots: Array = range(actor.state.species.specials.size())
		slots.shuffle()
		for slot: int in slots:
			if not _worth_using(actor, actor.state.species.specials[slot]):
				continue
			if _controller.order_ability(actor, slot, target):
				break


## Abilities centered on the caster only make sense with an enemy inside their area.
func _worth_using(actor: BeastActor, ability: AbilityData) -> bool:
	if AbilityRules.needs_target(ability) or ability.shape != AbilityData.Shape.CIRCLE:
		return true
	for other in _controller.get_actors():
		if other.state.team != actor.state.team and other.state.is_alive():
			var distance := Perception.flat_distance(actor.global_position, other.global_position)
			if distance <= ability.area_size:
				return true
	return false


func _target_for(actor: BeastActor) -> BeastActor:
	var best: BeastActor = null
	var best_distance := INF
	for other in _controller.get_actors():
		if other.state.team == actor.state.team or not other.state.is_alive():
			continue
		if other.state == actor.state.current_target:
			return other
		var distance := actor.global_position.distance_to(other.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


## Intersects the mouse ray with the floor plane (y = 0). Returns null if it misses.
func _mouse_to_floor(screen_position: Vector2) -> Variant:
	var camera := _camera_rig.get_camera()
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
