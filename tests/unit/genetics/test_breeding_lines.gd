extends GutTest
## Reproduces the defect rates of the Breeding spec §4.4 with the real genome code: defects meet in
## a line of siblings and stay hidden with fresh mates.

const LINES := 80
const GENERATIONS := 8


## Average number of defective stat genes after GENERATIONS.
func _average_defects(line: BreedingLine) -> float:
	var config := GeneticsConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var total := 0
	for i in LINES:
		for count in line.run(GENERATIONS, config, rng).back().get_stat_defects():
			total += count
	return float(total) / LINES


func test_siblings_collect_defects() -> void:
	assert_between(_average_defects(BreedingLine.new(2, 0)), 1.8, 3.6, "spec table: 2.7")


func test_fresh_mates_keep_defects_hidden() -> void:
	assert_lt(_average_defects(BreedingLine.new(1, 1)), 0.5, "spec table: 0.2")
