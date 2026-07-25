class_name BuffOfferLogic
extends RefCounted

## entries: Array of {id: StringName, rarity: int, weight: float}
## exclude: Array of StringName already taken (max_takes exhausted)
static func pick_three(entries: Array, exclude: Array = [], rng_seed: int = -1) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed as int
	else:
		rng.randomize()
	var candidates: Array = []
	for e in entries:
		var id: StringName = e["id"]
		if exclude.has(id):
			continue
		candidates.append(e)
	var out: Array[StringName] = []
	var has_epic := false
	for _slot in 3:
		var bag: Array = []
		for e in candidates:
			var id: StringName = e["id"]
			if out.has(id):
				continue
			var rarity: int = int(e.get("rarity", 0))
			if has_epic and rarity == 2:
				continue
			var w: float = float(e.get("weight", 1.0))
			if w <= 0.0:
				continue
			bag.append(e)
		if bag.is_empty():
			break
		var total := 0.0
		for e in bag:
			total += float(e["weight"])
		var roll := rng.randf() * total
		var acc := 0.0
		var chosen: Dictionary = bag[0]
		for e in bag:
			acc += float(e["weight"])
			if roll <= acc:
				chosen = e
				break
		var cid: StringName = chosen["id"]
		out.append(cid)
		if int(chosen.get("rarity", 0)) == 2:
			has_epic = true
	return out
