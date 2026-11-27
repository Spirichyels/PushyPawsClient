extends RefCounted

const Document = preload("res://Maps/Authored/map_document.gd")
const Textures = preload("res://Maps/Authored/surface_textures.gd")
const Block = preload("res://Maps/Common/MapBlock.tscn")
const Breakable = preload("res://Maps/Common/DestructibleWall.tscn")
const Platform = preload("res://Maps/Common/moving_platform.gd")

static func build(parent: Node3D, item: Dictionary, textures: Dictionary, preview: bool = false) -> Node3D:
    var kind: String = item["type"]
    var at := Document.vector(item["position"])
    var size := Document.vector(item["size"])
    var angle := deg_to_rad(float(item["angle"]))
    var tint := Color(item["color"])
    var id: String = item["texture"]
    var texture: Texture2D = textures.get(id)
    var node: Node3D
    match kind:
        "platform":
            node = Platform.create(at, size, tint, Document.vector(item["travel"]), float(item["period"]), angle)
            _texture_mesh(node.get_node("Mesh"), texture)
        "spawn":
            node = _box(at+Vector3.UP*.13,size,tint,angle,texture) if preview else Marker3D.new()
            if not preview:
                node.position = at + Vector3.UP*.06
                node.rotation.y = angle
                var pad := MeshInstance3D.new()
                var mesh := PlaneMesh.new()
                mesh.size = Vector2(size.x,size.z)
                pad.mesh = mesh
                pad.position.y = -.045
                var material := StandardMaterial3D.new()
                material.albedo_color = tint
                material.albedo_texture = texture
                pad.material_override = material
                node.add_child(pad)
        "flag":
            node = _flag(at,size,tint,angle,texture,preview)
        _:
            node = _box(at,size,tint,angle,texture,kind == "breakable")
            if kind == "breakable":
                node.max_health = float(item["health"])
                node.surface_kind = "floor" if size.y < minf(size.x,size.z) else "wall"
                node.authored_tint = tint
    parent.add_child(node)
    return node

static func texture_cache(document: Dictionary) -> Dictionary:
    var result := {}
    for item in document["objects"]:
        var id: String = item["texture"]
        if not result.has(id):
            result[id] = Textures.texture(id, document["textures"])
    return result

static func _box(at: Vector3, size: Vector3, tint: Color, angle: float, texture: Texture2D, breakable: bool = false) -> StaticBody3D:
    var block: StaticBody3D = (Breakable if breakable else Block).instantiate()
    block.position = at
    block.rotation.y = angle
    block.dimensions = size
    block.tint = tint
    block.albedo_texture = texture
    return block

static func _flag(at: Vector3, size: Vector3, tint: Color, angle: float, texture: Texture2D, preview: bool) -> Node3D:
    var group := Node3D.new()
    group.position = at
    group.rotation.y = angle
    var pole := _box(Vector3.UP*1.25,Vector3(.12,2.5,.12),Color("#dceaf0"),0,texture)
    var cloth := _box(Vector3(size.x*.5,2.5-size.y*.5,0),size,tint,0,texture)
    for part in [pole,cloth]:
        part.collision_layer = 1 if preview else 0
        group.add_child(part)
    return group

static func flag_winner(definition: Dictionary, bodies: Dictionary) -> int:
    if not definition.has("goal"):
        return -1
    var goal := Document.vector(definition["goal"])
    var radius := float(definition.get("goal_radius",1.7))
    for id in bodies:
        var at: Vector3 = bodies[id].position
        if Vector2(at.x-goal.x,at.z-goal.z).length() >= radius or absf(at.y-goal.y) >= 1.5:
            continue
        var actor: Node3D = bodies[id]
        var origin := at+Vector3.UP*.7
        var destination := goal+Vector3.UP*.7
        if origin.is_equal_approx(destination):
            return int(id)
        var ray := PhysicsRayQueryParameters3D.create(origin,destination,1)
        if actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
            return int(id)
    return -1

static func _texture_mesh(mesh: MeshInstance3D, texture: Texture2D) -> void:
    var material: StandardMaterial3D = mesh.material_override
    material.albedo_texture = texture
