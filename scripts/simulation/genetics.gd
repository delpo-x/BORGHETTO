extends RefCounted
## Additive multi-gene inheritance (GDD §3.6 "Modello", D-024).
## A genome is a PackedByteArray of 2 × catalog.loci_count copies (0 or 1);
## copy 0 of each locus comes from the mother, copy 1 from the father.
## All randomness comes from an RNG the caller derives from the world seed,
## so the same seed and ids always give the same people.


## Seeded RNG for one stream and one entity, e.g. ("genetics", child_id).
static func make_rng(world_seed: int, stream: String, entity_id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, stream, entity_id])
	return rng


## Founder or newcomer: every copy is 1 with the catalog allele frequency.
static func random_genome(cat: RefCounted, rng: RandomNumberGenerator) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(cat.loci_count * 2)
	var p: float = cat.genetics["allele_frequency"]
	for i in g.size():
		g[i] = 1 if rng.randf() < p else 0
	return g


## Child genome: one random copy from each parent per locus, then mutation.
static func inherit(cat: RefCounted, mother: PackedByteArray, father: PackedByteArray,
		rng: RandomNumberGenerator) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(cat.loci_count * 2)
	var mutation: float = cat.genetics["mutation_rate"]
	for locus in cat.loci_count:
		g[locus * 2] = mother[locus * 2 + rng.randi_range(0, 1)]
		g[locus * 2 + 1] = father[locus * 2 + rng.randi_range(0, 1)]
	for i in g.size():
		if rng.randf() < mutation:
			g[i] = 1 - g[i]
	return g


## Non-inherited developmental luck for each ability, in ±luck_range.
static func random_luck(cat: RefCounted, rng: RandomNumberGenerator) -> Dictionary:
	var r: float = cat.genetics["luck_range"]
	var luck: Dictionary = {}
	for ability_id in cat.ids:
		luck[ability_id] = rng.randf_range(-r, r)
	return luck


## Genetic score: sum of both copies of every locus the ability reads.
static func score(cat: RefCounted, genome: PackedByteArray, ability: String) -> int:
	var s := 0
	for locus in cat.loci_of(ability):
		s += genome[locus * 2] + genome[locus * 2 + 1]
	return s


## Potential 0..100 = min + span × score / max_score + luck.
static func potential(cat: RefCounted, genome: PackedByteArray, ability: String, luck: float = 0.0) -> float:
	var max_score := float(cat.loci_of(ability).size() * 2)
	var base: float = cat.genetics["potential_min"] + cat.genetics["potential_span"] * score(cat, genome, ability) / max_score
	return clampf(base + luck, 0.0, 100.0)


## Current value = potential × age factor × development (0.6..1.0).
static func current_value(cat: RefCounted, potential_value: float, ability: String, age: float,
		development: float) -> float:
	var dev := clampf(development, cat.development["min"], cat.development["max"])
	return clampf(potential_value * cat.age_factor(ability, age) * dev, 0.0, 100.0)
