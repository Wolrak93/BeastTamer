class_name StarterCircle
extends Resource
## The starters a new game offers (New game spec §3.2), in the order of their pentagon: each one
## beats the next two (Starter beasts spec §2). Lives in data/starter_circle.tres.

const PATH := "res://data/starter_circle.tres"
## How many of the following starters each one beats.
const BEATS := 2

@export var species: Array[BeastSpeciesData] = []


## The starters that [param starter] beats.
func beaten_by(starter: BeastSpeciesData) -> Array[BeastSpeciesData]:
	return _following(starter, 1)


## The starters that beat [param starter].
func winners_over(starter: BeastSpeciesData) -> Array[BeastSpeciesData]:
	return _following(starter, species.size() - BEATS)


func _following(starter: BeastSpeciesData, first_step: int) -> Array[BeastSpeciesData]:
	var found: Array[BeastSpeciesData] = []
	for step in range(first_step, first_step + BEATS):
		found.append(species[(species.find(starter) + step) % species.size()])
	return found
