class_name TeamSetup
extends Resource
## One team of a battle: its members and who commands it.

## The line-up (any size). Spawn order = list order.
@export var members: Array[TeamMember] = []
## The AI trainer leading this team; empty = the player commands it.
@export var trainer: TrainerProfile


## A team of [param beasts] (BeastSpeciesData) with their default loadouts.
static func from_species(beasts: Array, leader: TrainerProfile = null) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastSpeciesData in beasts:
		team.members.append(TeamMember.of(beast))
	team.trainer = leader
	return team
