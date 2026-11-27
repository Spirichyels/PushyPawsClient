extends Node
var arena: Node
var settings: Dictionary={}
var elapsed:=0.0
var all_unlocked:=false
var next_soften:=0.0
var next_collapse:=0.0
var warnings: Dictionary={}
var rng:=RandomNumberGenerator.new()
func setup(map: Node) -> void:
    arena=map;settings=preload("res://Shared/catalog.gd").read_json("res://Data/Hazards/maze_collapse.json")
    rng.seed=int(arena.definition.get("seed",1))+9137
    reset()
func reset() -> void:
    elapsed=0;warnings.clear();all_unlocked=false
    next_soften=float(settings.get("soften_start_seconds",60))
    next_collapse=float(settings.get("collapse_start_seconds",300))
func tick(delta: float) -> void:
    if not settings.get("enabled",true):return
    elapsed+=delta
    var geometry: Dictionary=arena.damageable_geometry()
    for key in warnings.keys():
        if not geometry.has(key):warnings.erase(key);continue
        warnings[key]-=delta
        geometry[key].set_warning(maxf(0,float(warnings[key])))
        if float(warnings[key])<=0:
            geometry[key].fracture();geometry[key].set_warning(-1);warnings.erase(key)
    if not all_unlocked and elapsed>=float(settings.get("all_breakable_seconds",300)):
        all_unlocked=true
        for node in geometry.values():node.set_breakable(true)
    if elapsed>=next_soften:
        next_soften=elapsed+maxf(.5,float(settings.get("soften_interval_seconds",15)))
        var all_open: bool=elapsed>=float(settings.get("all_breakable_seconds",300))
        for key in geometry:
            var node: Node=geometry[key]
            if node.health<=0 or node.breakable:continue
            var edge: float=arena.edge_weight(node.position)
            var chance: float=clampf(float(settings.get("soften_base_chance",.08))+edge*float(settings.get("soften_edge_bonus",.45)),0,1)
            if all_open or rng.randf()<chance:node.set_breakable(true)
    if elapsed>=next_collapse:
        next_collapse=elapsed+maxf(.5,float(settings.get("collapse_interval_seconds",5)))
        var candidates: Array=[]
        for key in geometry:
            if geometry[key].health>0 and not warnings.has(key):candidates.append([key,arena.edge_weight(geometry[key].position)+rng.randf()*.4])
        candidates.sort_custom(func(a,b):return float(a[1])>float(b[1]))
        for candidate in candidates.slice(0,int(settings.get("collapse_batch",24))):
            var key: String=candidate[0];warnings[key]=maxf(.5,float(settings.get("warning_seconds",4)))
            geometry[key].set_warning(float(warnings[key]));arena.path_cache.clear()
