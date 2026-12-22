class_name GenomeSerializer
extends RefCounted
## Genome ↔ JSON-ready data (Individual beasts spec §6.3, §6.4): a Dictionary from group id to a
## list of genes, each gene [active value, active broken, recessive value, recessive broken].

const GENE_SIZE := 4


static func to_data(genome: Genome) -> Dictionary:
	var data := {}
	for id in genome.get_group_ids():
		data[String(id)] = genes_to_data(genome.get_group(id))
	return data


## The stored form of one group.
static func genes_to_data(genes: Array[Gene]) -> Array:
	var data := []
	for gene in genes:
		data.append(
			[gene.active.value, gene.active.broken, gene.recessive.value, gene.recessive.broken]
		)
	return data


## The genome stored in [param data]. Malformed genes are skipped, out-of-range allele values are
## clamped (by Allele), a stat group without exactly GeneGroups.STAT_GENES genes is reported, and an
## incomplete appearance group is replaced by random intact genes (Breeding spec §8.3); each problem
## adds a line to [param warnings]. Unknown groups are kept. [param rng]: null = a new one.
static func from_data(
	data: Variant, warnings: Array[String], rng: RandomNumberGenerator = null
) -> Genome:
	var genome := Genome.new()
	var groups: Dictionary = data if data is Dictionary else {}
	if not data is Dictionary:
		warnings.append("genome is not a dictionary")
	for key in groups:
		var group := String(key)
		var raw_genes: Variant = groups[key]
		var genes: Array[Gene] = []
		if raw_genes is Array:
			for raw in raw_genes:
				var gene := _gene(raw, group, warnings)
				if gene != null:
					genes.append(gene)
		else:
			warnings.append("genome group %s is not a list" % group)
		genome.set_group(StringName(group), genes)
	for stat in Stat.all():
		var id := GeneGroups.stat_group(stat)
		var count := genome.get_group(id).size()
		if count != GeneGroups.STAT_GENES:
			warnings.append(
				"genome group %s has %d genes, expected %d" % [id, count, GeneGroups.STAT_GENES]
			)
	_fill_appearance(genome, warnings, rng)
	return genome


static func _fill_appearance(
	genome: Genome, warnings: Array[String], rng: RandomNumberGenerator
) -> void:
	for id in GeneGroups.appearance_groups():
		var count := genome.get_group(id).size()
		if count == GeneGroups.APPEARANCE_GENES:
			continue
		warnings.append(
			(
				"genome group %s has %d genes, expected %d: drawn anew"
				% [id, count, GeneGroups.APPEARANCE_GENES]
			)
		)
		if rng == null:
			rng = RandomNumberGenerator.new()
			rng.randomize()
		genome.set_group(id, Genome.random_genes(rng, GeneGroups.APPEARANCE_GENES))


static func _gene(raw: Variant, group: String, warnings: Array[String]) -> Gene:
	if not raw is Array or raw.size() != GENE_SIZE or not _is_number(raw[0]):
		warnings.append("malformed gene in group %s" % group)
		return null
	if not _is_number(raw[2]):
		warnings.append("malformed gene in group %s" % group)
		return null
	var active := _allele(raw[0], raw[1], group, warnings)
	var recessive := _allele(raw[2], raw[3], group, warnings)
	return Gene.new(active, recessive)


static func _allele(
	value: Variant, broken: Variant, group: String, warnings: Array[String]
) -> Allele:
	var number := float(value)
	if not is_finite(number) or number < 0.0 or number > Allele.TOP_VALUE:
		warnings.append("allele value %s in group %s is out of range" % [value, group])
	return Allele.new(number, broken is bool and broken)


static func _is_number(value: Variant) -> bool:
	return value is int or value is float
