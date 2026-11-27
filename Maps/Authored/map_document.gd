extends RefCounted

const DIRECTORY := "user://custom_maps"
const SCENE := "res://Maps/Authored/AuthoredArena.tscn"
const TYPES := ["wall", "breakable", "spawn", "platform", "flag"]
const RULES := ["elimination", "flag", "either"]
const SURFACES := ["solid", "stone", "wood", "metal", "tiles", "grass"]
const MAX_OBJECTS := 256
const MAX_BYTES := 360000
const MAX_TEXTURES := 12
const MAX_TEXTURE_BYTES := 16000

static func vector(value: Array) -> Vector3:
    return Vector3(value[0], value[1], value[2])

static func coords(value: Vector3) -> Array:
    return [snappedf(value.x, .01), snappedf(value.y, .01), snappedf(value.z, .01)]

static func object(kind: String, position: Vector3) -> Dictionary:
    var sizes := {"wall":[4,3,.5], "breakable":[4,3,.5], "spawn":[.9,.2,.9],
        "platform":[4,.5,4], "flag":[1.5,1,.15]}
    var colors := {"wall":"#91a6b7", "breakable":"#c9a273", "spawn":"#73e5b4",
        "platform":"#69ccb5", "flag":"#ffd56c"}
    return {"type":kind, "position":coords(position), "size":sizes[kind], "angle":0,
        "color":colors[kind], "texture":"solid", "health":60, "travel":[6,0,0], "period":6}

static func new_map() -> Dictionary:
    var floor := object("wall", Vector3(0,10,0))
    floor["size"] = [24,1,24]
    floor["texture"] = "stone"
    return {"format":1, "name":"Новая арена", "win":"elimination", "textures":{},
        "objects":[floor,object("spawn",Vector3(-5,10.5,0)),object("spawn",Vector3(5,10.5,0))]}

static func valid_id(id: String) -> bool:
    return id.begins_with("Custom_") and id.length() <= 63 and id.is_valid_ascii_identifier()

static func new_id() -> String:
    return "Custom_" + Crypto.new().generate_random_bytes(8).hex_encode()

static func files(directory: String = DIRECTORY) -> Array:
    var result: Array = []
    if not DirAccess.dir_exists_absolute(directory):
        return result
    for filename in DirAccess.get_files_at(directory):
        var id := filename.get_basename()
        if filename.ends_with(".json") and valid_id(id):
            var data := read(directory.path_join(filename))
            if not data.is_empty() and problem(data).is_empty():
                result.append({"id":id,"name":data["name"]})
    return result

static func read(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    if not file or file.get_length() > MAX_BYTES:
        return {}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or parser.data is not Dictionary:
        return {}
    return parser.data

static func write(path: String, data: Dictionary) -> Error:
    var raw := JSON.stringify(data)
    if raw.to_utf8_buffer().size() > MAX_BYTES:
        return ERR_OUT_OF_MEMORY
    var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
    if err != OK:
        return err
    var temporary := path + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if not file:
        return FileAccess.get_open_error()
    file.store_string(raw)
    file.flush()
    err = file.get_error()
    file.close()
    if err == OK:
        err = DirAccess.rename_absolute(temporary, path)
    if err != OK:
        DirAccess.remove_absolute(temporary)
    return err

static func definition(id: String, data: Dictionary) -> Dictionary:
    if not valid_id(id) or not problem(data).is_empty():
        return {}
    var result := {"id":id, "name":data["name"], "kind":"authored", "scene":SCENE,
        "surface_y":10.5, "outer_radius":160, "win":data["win"], "document":data}
    if data["win"] != "elimination":
        for item in data["objects"]:
            if item["type"] == "flag":
                result["goal"] = item["position"]
                result["goal_radius"] = 1.7
                break
    return result

static func problem(data: Dictionary, draft: bool = false) -> String:
    if data.get("format") != 1 or data.get("name") is not String or data["name"].strip_edges().is_empty() or data["name"].length() > 64:
        return "У карты должно быть название (до 64 символов) и поддерживаемый формат."
    if data.get("win") not in RULES:
        return "Неизвестное условие победы."
    var textures: Variant = data.get("textures")
    var objects: Variant = data.get("objects")
    if textures is not Dictionary or textures.size() > MAX_TEXTURES:
        return "Слишком много пользовательских текстур."
    for key in textures:
        if key is not String or not key.begins_with("img_") or key.length() != 20 or not key.is_valid_ascii_identifier() or not _valid_image(textures[key]):
            return "Не удалось прочитать текстуру %s." % key
    if objects is not Array or objects.size() > MAX_OBJECTS:
        return "Карта вмещает до %d объектов." % MAX_OBJECTS
    var spawn_count := 0
    var flag_count := 0
    var spawn_positions: Array[Vector3] = []
    for n in range(objects.size()):
        var item: Variant = objects[n]
        if not _valid_object(item, textures):
            return "Проверь параметры объекта %d." % (n + 1)
        if item["type"] == "spawn":
            var at := vector(item["position"])
            for other in spawn_positions:
                if absf(at.y - other.y) < 1.6 and Vector2(at.x - other.x, at.z - other.z).length() < 1:
                    if not draft:
                        return "Разнеси спавны минимум на метр."
            spawn_positions.append(at)
            spawn_count += 1
        if item["type"] == "flag":
            flag_count += 1
    if not draft:
        if spawn_count < 2:
            return "Поставь хотя бы два спавна."
        if data["win"] != "elimination" and flag_count != 1:
            return "Для победы по флагу поставь один флаг."
        if flag_count > 1:
            return "На карте может быть только один флаг."
    return ""

static func image_bytes(value: Variant) -> PackedByteArray:
    if value is not String or value.length() > ceili(MAX_TEXTURE_BYTES * 4.0 / 3.0) + 4:
        return PackedByteArray()
    var bytes := Marshalls.base64_to_raw(value)
    if bytes.size() < 26 or bytes.size() > MAX_TEXTURE_BYTES or bytes.slice(0,8).hex_encode() != "89504e470d0a1a0a":
        return PackedByteArray()
    var width := bytes[16]*16777216 + bytes[17]*65536 + bytes[18]*256 + bytes[19]
    var height := bytes[20]*16777216 + bytes[21]*65536 + bytes[22]*256 + bytes[23]
    return bytes if width in range(1,129) and height in range(1,129) else PackedByteArray()

static func _valid_image(value: Variant) -> bool:
    var bytes := image_bytes(value)
    return not bytes.is_empty() and Image.new().load_png_from_buffer(bytes) == OK

static func _valid_object(item: Variant, textures: Dictionary) -> bool:
    if item is not Dictionary or item.get("type") not in TYPES:
        return false
    if not _triplet(item.get("position"), -160, 160) or float(item["position"][1]) < -4 or not _triplet(item.get("size"), .1, 120):
        return false
    if not _number(item.get("angle"), -360, 360) or not _number(item.get("health"), 1, 10000):
        return false
    if not _triplet(item.get("travel"), -70, 70) or not _number(item.get("period"), 1, 60):
        return false
    var color: Variant = item.get("color")
    var texture: Variant = item.get("texture")
    return color is String and Color.html_is_valid(color) and texture is String and (texture in SURFACES or textures.has(texture))

static func _triplet(value: Variant, minimum: float, maximum: float) -> bool:
    if value is not Array or value.size() != 3:
        return false
    return value.all(func(n): return _number(n, minimum, maximum))

static func _number(value: Variant, minimum: float, maximum: float) -> bool:
    return (value is float or value is int) and is_finite(value) and value >= minimum and value <= maximum
