extends RefCounted
const Data = preload("res://Shared/catalog.gd")
static func config() -> Dictionary:
	return Data.read_json("res://Data/skins.json")
static func all() -> Dictionary:
	var result := {}
	for id in config().get("skin_files", []):
		var definition := Data.read_json("res://Data/Skins/%s.json" % id)
		if not definition.is_empty():
			result[str(id)] = definition
	return result
