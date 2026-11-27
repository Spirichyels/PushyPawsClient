extends Node3D
const SECTOR = preload("res://Maps/GrassLava/GrassSector.tscn")
var definition := {}
var pieces: Array[Node] = []
var elapsed := 0.0
var removed: Array[int] = []
var warning: Array[int] = []
var remaining := 0.0
var removed_set := {}
var warning_set := {}

func configure(data: Dictionary) -> void:
    definition = data
    var grass := float(data["grass_radius"])
    var minimum := float(data.get("minimum_radius", grass))
    var outer := float(data["outer_radius"])
    var y := float(data["surface_y"])
    $Ground/Collision.shape = $Ground/Collision.shape.duplicate()
    $Ground/Collision.shape.radius = outer
    $Ground.position.y = y - 0.5
    $Lava.mesh = $Lava.mesh.duplicate()
    $Lava.mesh.top_radius = outer
    $Lava.mesh.bottom_radius = outer
    $Lava.position.y = y - 0.5
    $Grass.mesh = $Grass.mesh.duplicate()
    $Grass.mesh.top_radius = minimum
    $Grass.mesh.bottom_radius = minimum
    $Grass.position.y = y - 0.005
    $Rim.mesh = $Rim.mesh.duplicate()
    $Rim.mesh.inner_radius = minimum - 0.12
    $Rim.mesh.outer_radius = minimum + 0.12
    $Rim.position.y = y + 0.04
    var sectors := int(data.get("sectors", 12))
    var width := float(data.get("ring_width", 10))
    var bands := ceili((grass - minimum) / width)
    pieces.clear()
    for child in $Sectors.get_children(): pieces.append(child)
    while pieces.size() > bands * sectors:
        var child: Node = pieces.pop_back()
        $Sectors.remove_child(child)
        child.queue_free()
    while pieces.size() < bands * sectors:
        var child := SECTOR.instantiate()
        $Sectors.add_child(child)
        pieces.append(child)
    for i in range(pieces.size()):
        var band := i / sectors
        pieces[i].configure(i, maxf(minimum, grass - (band + 1) * width), grass - band * width, TAU * (i % sectors) / sectors, TAU * ((i % sectors) + 1) / sectors, y)
    var radius := float(data.get("spawn_radius", 9))
    for index in range($SpawnPoints.get_child_count()):
        var angle := TAU * index / $SpawnPoints.get_child_count()
        $SpawnPoints.get_child(index).position = Vector3(sin(angle) * radius, y + 0.1, cos(angle) * radius)
    reset_round()

func reset_round() -> void:
    elapsed = 0.0
    apply_state({"elapsed":0.0,"removed":[],"warning":[],"remaining":float(definition.get("shrink_interval",15))})

func advance(delta: float) -> void:
    elapsed += delta
    var interval := float(definition.get("shrink_interval", 15))
    var batch := int(definition.get("sectors_per_step", 3))
    var count := mini(pieces.size(), int(floor((elapsed + 0.00001) / interval)) * batch)
    var gone: Array[int] = []
    for i in range(count): gone.append(i)
    var pending: Array[int] = []
    var time_left := interval - fmod(elapsed, interval)
    if time_left <= float(definition.get("warning_duration",4)) and count < pieces.size():
        for i in range(count, mini(count + batch, pieces.size())): pending.append(i)
    apply_state({"elapsed":elapsed,"removed":gone,"warning":pending,"remaining":time_left if count < pieces.size() else 0.0})

func apply_state(state: Dictionary) -> void:
    elapsed = float(state.get("elapsed", 0.0))
    remaining = float(state.get("remaining", 0.0))
    var gone: Array[int] = []
    var pending: Array[int] = []
    for id in state.get("removed", []): gone.append(int(id))
    for id in state.get("warning", []): pending.append(int(id))
    if removed == gone and warning == pending and not removed_set.is_empty(): return
    removed = gone
    warning = pending
    removed_set.clear()
    warning_set.clear()
    for id in removed: removed_set[id] = true
    for id in warning: warning_set[id] = true
    for i in range(pieces.size()): pieces[i].set_state(removed_set.has(i), warning_set.has(i))

func round_state() -> Dictionary:
    return {"elapsed":elapsed,"removed":removed,"warning":warning,"remaining":remaining,"total":pieces.size(),"minimum_radius":definition.get("minimum_radius",15)}

func sector_at(pos: Vector3) -> int:
    var radius := Vector2(pos.x,pos.z).length()
    var grass := float(definition.get("grass_radius",45))
    var minimum := float(definition.get("minimum_radius",15))
    if radius <= minimum or radius > grass: return -1
    var sectors := int(definition.get("sectors",12))
    var band := int(floor((grass-radius) / float(definition.get("ring_width",10))))
    var angle := wrapf(atan2(pos.x,pos.z),0.0,TAU)
    return band * sectors + mini(sectors-1,int(floor(angle/TAU*sectors)))

func is_lava(pos: Vector3) -> bool:
    var local := to_local(pos)
    var radius := Vector2(local.x,local.z).length()
    if local.y > float(definition.get("surface_y",10.5))+0.4 or radius > float(definition.get("outer_radius",70)): return false
    return radius > float(definition.get("grass_radius",45)) or removed_set.has(sector_at(local))

func is_safe_position(pos: Vector3, avoid_warning: bool = true) -> bool:
    var local := to_local(pos)
    if Vector2(local.x,local.z).length() > float(definition.get("grass_radius",45))-0.8: return false
    var sector := sector_at(local)
    return not removed_set.has(sector) and (not avoid_warning or not warning_set.has(sector))

func lava_surface_height(pos: Vector3) -> Variant:
    var local: Vector3=to_local(pos)
    var radius: float=Vector2(local.x,local.z).length()
    if radius>float(definition.get("outer_radius",70)):return null
    return float(definition.get("surface_y",10.5)) if radius>float(definition.get("grass_radius",45)) or removed_set.has(sector_at(local)) else null
