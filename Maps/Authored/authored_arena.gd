extends Node3D

const Objects = preload("res://Maps/Authored/map_objects.gd")
var definition := {}
var walls := {}
var platforms: Array[AnimatableBody3D] = []
var elapsed := 0.0

func configure(data: Dictionary) -> void:
    definition = data
    for child in get_children():
        remove_child(child)
        child.queue_free()
    walls.clear()
    platforms.clear()
    elapsed = 0
    var markers := Node3D.new()
    markers.name = "SpawnPoints"
    add_child(markers)
    var document: Dictionary = data["document"]
    var textures := Objects.texture_cache(document)
    for index in range(document["objects"].size()):
        var item: Dictionary = document["objects"][index]
        var object := Objects.build(markers if item["type"] == "spawn" else self, item, textures)
        match item["type"]:
            "breakable":
                object.set_meta("destructible_geometry",str(index))
                walls[str(index)] = object
            "platform": platforms.append(object)

func reset_round() -> void:
    for wall in walls.values():
        wall.restore()
    elapsed = 0
    for platform in platforms:
        platform.seek(0)

func advance(delta: float) -> void:
    elapsed += delta
    for platform in platforms:
        platform.seek(elapsed)

func round_state() -> Dictionary:
    var damage := {}
    for id in walls:
        if walls[id].health < walls[id].max_health:
            damage[id] = snappedf(walls[id].health,.001)
    return {"platform_time":elapsed, "wall_health":damage}

func apply_state(state: Dictionary) -> void:
    elapsed = float(state.get("platform_time",0))
    for platform in platforms:
        platform.seek(elapsed)
    var health: Dictionary = state.get("wall_health",{})
    for id in walls:
        walls[id].set_health(float(health.get(id,walls[id].max_health)))

func goal_winner(bodies: Dictionary) -> int:
    return Objects.flag_winner(definition,bodies)

func is_safe_position(at: Vector3, _avoid: bool = true) -> bool:
    return maxf(absf(at.x),absf(at.z)) < 230 and at.y > -6
