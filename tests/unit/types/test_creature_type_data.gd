extends GutTest
## Tests for CreatureTypeData relations (design spec §2.2).

const D = DamageType.Type


func _make_rock() -> CreatureTypeData:
	var rock := CreatureTypeData.new()
	rock.id = &"rock"
	rock.affinities = [D.BLUDGEONING]
	rock.resistances = [D.SLASHING, D.PIERCING, D.FIRE]
	rock.vulnerabilities = [D.BLUDGEONING, D.SONIC]
	rock.immunities = [D.POISON]
	return rock


func test_unlisted_damage_type_is_neutral() -> void:
	assert_eq(_make_rock().get_relation(D.COLD), CreatureTypeData.Relation.NEUTRAL)


func test_resisted_damage_type() -> void:
	assert_eq(_make_rock().get_relation(D.SLASHING), CreatureTypeData.Relation.RESIST)


func test_vulnerable_damage_type() -> void:
	assert_eq(_make_rock().get_relation(D.SONIC), CreatureTypeData.Relation.VULNERABLE)


func test_immune_damage_type() -> void:
	assert_eq(_make_rock().get_relation(D.POISON), CreatureTypeData.Relation.IMMUNE)


func test_affinity_is_independent_of_defense_relation() -> void:
	var rock := _make_rock()
	assert_true(rock.has_affinity(D.BLUDGEONING))
	assert_false(rock.has_affinity(D.FIRE))
	# Rock has affinity to Bludgeoning AND is vulnerable to it — both hold.
	assert_eq(rock.get_relation(D.BLUDGEONING), CreatureTypeData.Relation.VULNERABLE)
