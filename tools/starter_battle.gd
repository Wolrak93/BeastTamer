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
