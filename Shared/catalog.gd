extends RefCounted

const MapDocument = preload("res://Maps/Authored/map_document.gd")
const BUILTIN_MAPS = ["TestArena","GrassLava","TowerClimb","Labyrinth"]

static func map_directory() -> String:
    var args := OS.get_cmdline_user_args()
    var index := args.find("--map-dir")
    return args[index+1] if index >= 0 and index+1 < args.size() else MapDocument.DIRECTORY

static func authored_maps() -> Array:
    return MapDocument.files(map_directory())

const GAME_PATH := "res://Data/game.json"

static func read_json(path: String) -> Dictionary:
    if not OS.has_feature("editor") and path.begins_with("res://Data/") and not OS.has_feature("android") and not OS.has_feature("web"):
        var external: String=OS.get_executable_path().get_base_dir().path_join(path.trim_prefix("res://"))
        if FileAccess.file_exists(external):
            var override_data: Variant=JSON.parse_string(FileAccess.get_file_as_string(external))
            if override_data is Dictionary:return override_data
            push_warning("Invalid external data, using bundled resource: "+external)
    var file:=FileAccess.open(path,FileAccess.READ)
    if not file:
        push_error("Cannot open data: "+path)
        return {}
    var data: Variant=JSON.parse_string(file.get_as_text())
    if data is not Dictionary:
        push_error("Invalid JSON object: "+path)
        return {}
    return data

static func game() -> Dictionary:
    return read_json(GAME_PATH)

static func abilities() -> Dictionary:
    var result := {}
    for id in game().get("ability_files", []):
        var definition := read_json("res://Data/Abilities/%s.json" % id)
        if definition.get("levels", []).is_empty():
            push_error("Ability has no levels: " + str(id))
            continue
        if not preload("res://Shared/ability_input.gd").valid(definition):
            push_error("Invalid cast_input for ability: "+str(id));continue
        result[str(id)] = definition
    return result

static func selected_map() -> String:
    var result: String = game().get("default_map", "GrassLava")
    var args := OS.get_cmdline_user_args()
    var index := args.find("--map")
    if index >= 0 and index + 1 < args.size():
        result = args[index + 1]
    if not result in BUILTIN_MAPS and map_data(result).is_empty():
        push_error("Unknown map: " + result)
        return "GrassLava"
    return result

static func map_data(id: String) -> Dictionary:
    if id in BUILTIN_MAPS:
        return read_json("res://Data/Maps/%s.json" % id)
    if MapDocument.valid_id(id):
        return MapDocument.definition(id,MapDocument.read(map_directory().path_join(id+".json")))
    return {}

static func stats(definition: Dictionary, level: int) -> Dictionary:
    var levels: Array = definition.get("levels", [])
    if levels.is_empty():
        return {}
    return load("res://Shared/ability_upgrades.gd").build(definition,level,{})

static func upgraded_stats(definition: Dictionary, level: int, allocation: Dictionary = {}) -> Dictionary:
    return load("res://Shared/ability_upgrades.gd").build(definition,level,allocation)
