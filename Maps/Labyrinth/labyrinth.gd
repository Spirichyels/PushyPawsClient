extends Node3D
const Geometry=preload("res://Maps/Common/stage_geometry.gd")
const TILE=preload("res://Maps/Common/DestructibleWall.tscn")
const PRESSURE=preload("res://Maps/Labyrinth/maze_pressure.gd")
var definition: Dictionary={}
var size:=21
var cell:=5.0
var floor_y:=10.5
var graph: Dictionary={}
var original_graph: Dictionary={}
var walls: Dictionary={}
var floors: Dictionary={}
var geometry: Dictionary={}
var wall_edges: Dictionary={}
var destroyed: Array=[]
var destroyed_floors: Array=[]
var initial_breakable: Array=[]
var spawn_cells: Array=[]
var hazards: Dictionary={}
var rng:=RandomNumberGenerator.new()
var helper:=Geometry.new()
var path_cache: Dictionary={}
var pressure: Node
var heard_warnings: Dictionary={}
func configure(data: Dictionary) -> void:
    definition=data;size=clampi(int(data.get("cells",21)),9,35);cell=maxf(4,float(data.get("cell_size",5)));floor_y=float(data.get("surface_y",10.5))
    rng.seed=int(data.get("seed",18024))
    for child in get_children():remove_child(child);child.queue_free()
    graph.clear();walls.clear();floors.clear();geometry.clear();wall_edges.clear();hazards.clear();destroyed.clear();destroyed_floors.clear();initial_breakable.clear();path_cache.clear();heard_warnings.clear()
    for i in range(size*size):graph[i]=[]
    var seen: Dictionary={0:true};var stack: Array=[0]
    while not stack.is_empty():
        var current: int=stack[-1];var choices: Array=[]
        for neighbor in _neighbors(current):
            if not seen.has(neighbor):choices.append(neighbor)
        if choices.is_empty():stack.pop_back();continue
        var next: int=choices[rng.randi_range(0,choices.size()-1)]
        _connect(current,next);seen[next]=true;stack.append(next)
    for i in range(size*size):
        for next in _neighbors(i):
            if next>i and next not in graph[i] and rng.randf()<float(data.get("loop_probability",.1)):_connect(i,next)
    original_graph=graph.duplicate(true)
    spawn_cells=[0,size-1,size*(size-1),size*size-1,int(size/2),size*int(size/2),size*int(size/2)+size-1,size*(size-1)+int(size/2)]
    for i in range(size*size):
        if graph[i].size()!=1 or i in spawn_cells:continue
        if rng.randf()<float(data.get("trap_probability",.55)):hazards[i]=["pit","spikes","lava"][rng.randi_range(0,2)]
    for index in range(0,size*size,7):
        if spawn_cells.size()>=32:break
        if index not in spawn_cells and not hazards.has(index):spawn_cells.append(index)
    for i in range(size*size):_floor(i)
    var height: float=float(data.get("wall_height",4.2));var thickness: float=float(data.get("wall_thickness",.65))
    for z in range(size):
        for x in range(size):
            var index: int=z*size+x;var p: Vector3=cell_center(index)
            if x<size-1 and index+1 not in graph[index]:_wall("E_%d_%d"%[x,z],p+Vector3(cell*.5,height*.5,0),Vector3(thickness,height,cell+thickness),index,index+1)
            if z<size-1 and index+size not in graph[index]:_wall("S_%d_%d"%[x,z],p+Vector3(0,height*.5,cell*.5),Vector3(cell+thickness,height,thickness),index,index+size)
    var span: float=size*cell
    # Boundaries also become breakable later, so every wall follows the same rules.
    for n in range(size):
        for sign_value in [-1,1]:
            _wall("B_X_%d_%d"%[n,sign_value],Vector3(sign_value*span*.5,floor_y+height*.5,cell_center(n*size).z),Vector3(thickness,height,cell+thickness),-1,-1,false)
            _wall("B_Z_%d_%d"%[n,sign_value],Vector3(cell_center(n).x,floor_y+height*.5,sign_value*span*.5),Vector3(cell+thickness,height,thickness),-1,-1,false)
    var spawns:=Node3D.new();spawns.name="SpawnPoints";add_child(spawns)
    for index in spawn_cells:
        var marker:=Marker3D.new();marker.position=cell_center(index)+Vector3.UP*.1;spawns.add_child(marker)
    pressure=PRESSURE.new();pressure.name="MazePressure";add_child(pressure);pressure.setup(self)
func _tile(key: String,pos: Vector3,dimensions: Vector3,kind: String,soft: bool) -> StaticBody3D:
    var tile: StaticBody3D=TILE.instantiate();tile.name=key;tile.position=pos;tile.dimensions=dimensions;tile.surface_kind=kind;tile.breakable=soft
    tile.max_health=float(definition.get("breakable_floor_health",60) if kind=="floor" else definition.get("breakable_health",60))
    tile.set_meta("destructible_geometry",key);tile.set_meta("destructible_"+kind,key);add_child(tile)
    geometry[key]=tile
    if soft:initial_breakable.append(key)
    return tile
func _floor(index: int) -> void:
    var center: Vector3=cell_center(index);var kind: String=str(hazards.get(index,""))
    if kind=="pit":return
    var soft: bool=index not in spawn_cells and kind.is_empty() and rng.randf()<float(definition.get("breakable_floor_probability",.12))*(.5+edge_weight(center))
    var tile: StaticBody3D=_tile("F_%d"%index,center-Vector3.UP*.5,Vector3(cell,1,cell),"floor",soft)
    floors[str(tile.name)]=tile;tile.broken.connect(_break_floor.bind(str(tile.name)))
    if kind=="lava":
        var glow: StaticBody3D=helper.block(tile,Vector3(0,.525,0),Vector3(cell-.2,.05,cell-.2),Color("#ff5a1b"));glow.glow=.7;glow.collision_layer=0
    elif kind=="spikes":
        for x in [-1,0,1]:
            for z in [-1,0,1]:
                var spike:=MeshInstance3D.new();var mesh:=CylinderMesh.new();mesh.top_radius=0;mesh.bottom_radius=.23;mesh.height=.65;mesh.radial_segments=6
                spike.mesh=mesh;spike.position=Vector3(x*.8,.825,z*.8)
                var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#e2bab2");spike.material_override=mat;tile.add_child(spike)
func _wall(key: String,pos: Vector3,dimensions: Vector3,a: int,b: int,random_soft: bool=true) -> void:
    var soft: bool=random_soft and rng.randf()<float(definition.get("breakable_probability",.2))*(.5+edge_weight(pos))
    var wall: StaticBody3D=_tile(key,pos,dimensions,"wall",soft)
    walls[key]=wall
    if a>=0:wall_edges[key]=[a,b]
    wall.broken.connect(_break_wall.bind(key))
func _break_wall(key: String) -> void:
    if key in destroyed:return
    destroyed.append(key)
    if wall_edges.has(key):
        var edge: Array=wall_edges[key];_connect(edge[0],edge[1])
    path_cache.clear()
func _break_floor(key: String) -> void:
    if key not in destroyed_floors:destroyed_floors.append(key);path_cache.clear()
func damageable_geometry() -> Dictionary:
    return geometry
func edge_weight(point: Vector3) -> float:return clampf(maxf(absf(point.x),absf(point.z))/(size*cell*.5),0,1)
func damage_geometry(center: Vector3,radius: float,amount: float) -> void:
    for node in damageable_geometry().values():
        if node.health<=0 or not node.breakable:continue
        var local: Vector3=center-node.position;var half: Vector3=node.dimensions*.5
        var nearest: Vector3=Vector3(clampf(local.x,-half.x,half.x),clampf(local.y,-half.y,half.y),clampf(local.z,-half.z,half.z))+node.position
        if nearest.distance_to(center)>radius:continue
        var ray:=PhysicsRayQueryParameters3D.create(center,nearest+(node.position-nearest).normalized()*.02,1)
        var obstruction: Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
        if obstruction.is_empty() or obstruction["collider"]==node:node.take_damage(amount)
func advance(delta: float) -> void:pressure.tick(delta)
func reset_round() -> void:
    destroyed.clear();destroyed_floors.clear();graph=original_graph.duplicate(true);path_cache.clear();heard_warnings.clear()
    var all: Dictionary=damageable_geometry()
    for key in all:
        var tile: Node=all[key];tile.set_breakable(key in initial_breakable);tile.restore()
    pressure.reset()
func round_state() -> Dictionary:
    var health: Dictionary={};var soft: Array=[]
    var all: Dictionary=damageable_geometry()
    for key in all:
        var tile: Node=all[key]
        if tile.health<tile.max_health:health[key]=tile.health
        if tile.breakable:soft.append(key)
    return {"destroyed_walls":destroyed,"destroyed_floors":destroyed_floors,"wall_health":health,"breakable_geometry":soft,"warning_geometry":pressure.warnings,"maze_elapsed":pressure.elapsed}
func apply_state(state: Dictionary) -> void:
    var gone: Array=state.get("destroyed_walls",[]);var floors_gone: Array=state.get("destroyed_floors",[])
    if gone!=destroyed or floors_gone!=destroyed_floors:
        graph=original_graph.duplicate(true);destroyed=gone.duplicate();destroyed_floors=floors_gone.duplicate();path_cache.clear()
        for key in destroyed:
            if wall_edges.has(key):_connect(wall_edges[key][0],wall_edges[key][1])
    var health: Dictionary=state.get("wall_health",{});var soft: Array=state.get("breakable_geometry",initial_breakable)
    var warnings: Dictionary=state.get("warning_geometry",{})
    var unlocked: Dictionary={}
    for key in soft:unlocked[key]=true
    var all: Dictionary=damageable_geometry()
    for key in all:
        all[key].set_breakable(unlocked.has(key))
        all[key].set_health(float(health.get(key,0 if key in gone or key in floors_gone else all[key].max_health)))
        all[key].set_warning(float(warnings.get(key,-1)))
        if warnings.has(key) and not heard_warnings.has(key):heard_warnings[key]=true;_play_crack(all[key].position)
    pressure.elapsed=float(state.get("maze_elapsed",0))
func _play_crack(at: Vector3) -> void:
    if DisplayServer.get_name()=="headless":return
    var sound: Node3D=load("res://Maps/Common/CrackSound.tscn").instantiate();add_child(sound);sound.position=at
func cell_center(index: int) -> Vector3:return Vector3((index%size-(size-1)*.5)*cell,floor_y,(int(index/float(size))-(size-1)*.5)*cell)
func cell_at(pos: Vector3) -> int:
    var x: int=clampi(roundi(pos.x/cell+(size-1)*.5),0,size-1);var z: int=clampi(roundi(pos.z/cell+(size-1)*.5),0,size-1)
    return z*size+x
func floor_missing(index: int) -> bool:return hazards.get(index,"")=="pit" or "F_%d"%index in destroyed_floors
func lava_surface_height(pos: Vector3) -> Variant:return floor_y if hazards.get(cell_at(pos),"")=="lava" and not floor_missing(cell_at(pos)) else null
func is_lava(pos: Vector3) -> bool:return lava_surface_height(pos)!=null and pos.y<floor_y+.4
func spikes_at(pos: Vector3) -> bool:
    var index: int=cell_at(pos);var center: Vector3=cell_center(index)
    return hazards.get(index,"")=="spikes" and not floor_missing(index) and absf(pos.y-floor_y)<.8 and Vector2(pos.x-center.x,pos.z-center.z).length()<1.7
func is_safe_position(pos: Vector3,_avoid: bool=true) -> bool:
    if _avoid and pressure and pressure.warnings.has("F_%d"%cell_at(pos)):return false
    return absf(pos.x)<size*cell*.5-.6 and absf(pos.z)<size*cell*.5-.6 and not hazards.has(cell_at(pos)) and not floor_missing(cell_at(pos))
func navigation_path(start: Vector3,finish: Vector3) -> Array:
    var first: int=cell_at(start);var last: int=cell_at(finish);var key: String="%d_%d"%[first,last]
    var ids: Array=[]
    if path_cache.has(key):ids=path_cache[key]
    else:
        var queue: Array=[first];var came: Dictionary={first:-1};var cursor:=0
        while cursor<queue.size() and not came.has(last):
            var current: int=queue[cursor];cursor+=1
            for next in graph[current]:
                if came.has(next) or floor_missing(next) or pressure.warnings.has("F_%d"%next) or (hazards.has(next) and next!=last):continue
                came[next]=current;queue.append(next)
        if came.has(last):
            var current: int=last
            while current>=0:ids.push_front(current);current=int(came[current])
        if path_cache.size()>512:path_cache.clear()
        path_cache[key]=ids
    var points: Array=[]
    for id in ids:points.append(cell_center(id))
    return points
func _connect(a: int,b: int) -> void:
    if b not in graph[a]:graph[a].append(b)
    if a not in graph[b]:graph[b].append(a)
func _neighbors(index: int) -> Array:
    var out: Array=[];var x: int=index%size;var z: int=int(index/float(size))
    if x>0:out.append(index-1)
    if x<size-1:out.append(index+1)
    if z>0:out.append(index-size)
    if z<size-1:out.append(index+size)
    return out
