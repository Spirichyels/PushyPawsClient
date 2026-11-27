extends Node3D

const Catalog = preload("res://Shared/catalog.gd")
var map_id := ""
var definition := {}

func _ready() -> void:
    load_map(Catalog.selected_map())

func load_map(id: String, authoritative_data: Dictionary = {}) -> void:
    var data := Catalog.map_data(id) if authoritative_data.is_empty() else authoritative_data.duplicate(true)
    if id == map_id and data == definition:
        return
    if id == "TowerClimb" and data.has("module_variants"):
        data = preload("res://Maps/TowerClimb/module_layout.gd").resolve(data)
    if data.is_empty() or (id == map_id and data == definition):
        return
    definition = data
    map_id = id
    var path: String = definition.get("scene", "")
    if get_child_count() != 1 or get_child(0).scene_file_path != path:
        for child in get_children():
            remove_child(child)
            child.queue_free()
        var packed := load(path) as PackedScene
        if not packed:
            push_error("Map scene missing: " + path)
            return
        add_child(packed.instantiate())
    if get_child(0).has_method("configure"):
        get_child(0).configure(definition)

func is_lava(pos: Vector3) -> bool:
    return get_child_count() > 0 and get_child(0).has_method("is_lava") and get_child(0).is_lava(pos)

func reset_round() -> void:
    if get_child_count() > 0 and get_child(0).has_method("reset_round"): get_child(0).reset_round()
func advance(delta: float) -> void:
    if get_child_count() > 0 and get_child(0).has_method("advance"): get_child(0).advance(delta)
func round_state() -> Dictionary:
    return get_child(0).round_state() if get_child_count() > 0 and get_child(0).has_method("round_state") else {}
func apply_state(state: Dictionary) -> void:
    if get_child_count() > 0 and get_child(0).has_method("apply_state"): get_child(0).apply_state(state)
func is_safe_position(pos: Vector3, avoid_warning: bool = true) -> bool:
    if get_child_count() > 0 and get_child(0).has_method("is_safe_position"): return get_child(0).is_safe_position(pos, avoid_warning)
    return Vector2(pos.x,pos.z).length() < float(definition.get("outer_radius",10))-1.0

func goal_winner(bodies: Dictionary) -> int:
    if get_child_count()>0 and get_child(0).has_method("goal_winner"):return get_child(0).goal_winner(bodies)
    return -1

func lava_surface_height(pos: Vector3) -> Variant:
    if get_child_count()>0 and get_child(0).has_method("lava_surface_height"):return get_child(0).lava_surface_height(pos)
    return float(definition.get("surface_y",10.5)) if is_lava(pos) else null
func spikes_at(pos: Vector3) -> bool:
    return get_child_count()>0 and get_child(0).has_method("spikes_at") and get_child(0).spikes_at(pos)
func damage_geometry(center: Vector3,radius: float,amount: float) -> void:
    if get_child_count()>0 and get_child(0).has_method("damage_geometry"):get_child(0).damage_geometry(center,radius,amount)

func begin_round() -> void:
    if map_id == "TowerClimb" and definition.has("module_variants"):
        var rng := RandomNumberGenerator.new()
        rng.randomize()
        load_map(map_id,preload("res://Maps/TowerClimb/module_layout.gd").randomize_selection(definition,rng))
    elif definition.get("randomize_each_round",false):
        var data: Dictionary=definition.duplicate(true)
        var random:=RandomNumberGenerator.new();random.randomize()
        var seed_value: int=int(data.get("seed",0))
        while seed_value==int(data.get("seed",0)):seed_value=random.randi_range(1,2147483646)
        data["seed"]=seed_value;load_map(map_id,data)
    else:reset_round()
