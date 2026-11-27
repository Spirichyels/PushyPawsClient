extends RefCounted

static func build(definition: Dictionary, level: int, allocation: Dictionary = {}) -> Dictionary:
	var levels: Array = definition.get("levels", [])
	if levels.is_empty(): return {}
	var result: Dictionary = levels[0].duplicate(true)
	for branch in definition.get("upgrade_branches", []):
		var points := clampi(int(allocation.get(branch["id"],0)),0,maxi(0,level-1))
		var source: Dictionary = levels[mini(points,levels.size()-1)]
		for field in branch["fields"]:
			if source.has(field): result[field] = source[field]
	var multiplier := float(definition.get("damage_multiplier",1.0))
	for field in ["damage","burn_damage"]:
		if result.has(field):
			var raw := float(result[field])
			result[field] = raw*multiplier if raw>0 else 0.0
	return result

static func preview(definition: Dictionary, level: int, allocation: Dictionary, branch: String) -> Dictionary:
	var next := allocation.duplicate(true)
	next[branch] = int(next.get(branch,0))+1
	return build(definition,level+1,next)
