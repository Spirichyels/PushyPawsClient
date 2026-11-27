extends Node3D
const Composer = preload("res://Maps/TowerClimb/route_composer.gd")
const Geometry=preload("res://Maps/Common/stage_geometry.gd")
var definition: Dictionary={}
var route: Array=[]
var route_kinds: Array[String]=[]
var helper:=Geometry.new()
var flag_time:=0.0
var module_platforms: Array[AnimatableBody3D] = []
var module_ferries: Dictionary = {}
var platform_time := 0.0
var flag: Node3D
var ground_navigation: RefCounted
func configure(data: Dictionary) -> void:
    definition=data
    for child in get_children():remove_child(child);child.queue_free()
    route.clear();route_kinds.clear();ground_navigation=null
    module_platforms.clear()
    module_ferries.clear()
    platform_time = 0
    var modular := data.has("module_variants")
    var floor_y: float=float(data.get("surface_y",10.5))
    var plan: Array = data.get("route_plan",[])
    var west := -55.0 if not plan.is_empty() else -47.0
    var east := 64.0 if not plan.is_empty() else 63.0
    var center := (west+east)*.5
    var length := east-west
    helper.block(self,Vector3(center,floor_y-.5,0),Vector3(length,1,84),Color("#344f55"),"Base")
    for x in [west,east]:helper.block(self,Vector3(x,floor_y+2,0),Vector3(1,4,84),Color("#34505b"))
    for z in [-42,42]:helper.block(self,Vector3(center,floor_y+2,z),Vector3(length,4,1),Color("#34505b"))
    var stages: Array = data["stages"]
    if modular:
        if plan.is_empty():
            _supports(floor_y)
        else:
            _route_supports(plan,floor_y,int(data["route_seed"]))
        stages = stages.slice(0,1)
    else:
        helper.block(self,Vector3(-4,(floor_y+26.5)*.5,-2),Vector3(10,26.5-floor_y,10),Color("#334355"),"TowerA")
        helper.block(self,Vector3(29,(floor_y+28.5)*.5,6),Vector3(8,28.5-floor_y,10),Color("#654b55"),"TowerB")
    for stage in stages:
        var group:=Node3D.new();group.name=stage["id"];add_child(group)
        var a: Vector3=_v(stage["from"]);var b: Vector3=_v(stage["to"])
        var width: float=float(stage.get("width",3));var color:=Color(stage.get("color","#739998"))
        var kind: String=stage["kind"]
        if kind=="parkour":
            var count: int=int(stage.get("jumps",4))
            for n in range(count+1):
                var p: Vector3=a.lerp(b,n/float(count))
                helper.block(group,p-Vector3.UP*.2,Vector3(width,.4,width),color,"Jump%d"%n)
                _waypoint(p,kind)
        else:
            var corners: Array[Vector3]=[a,b]
            var horizontal: Vector3=Vector3(b.x-a.x,0,b.z-a.z)
            if absf(b.y-a.y)>.01 and horizontal.length()>4:
                var knee: Vector3=b-horizontal.normalized()*minf(horizontal.length()*.3,maxf(2.2,width*.5+.6))
                knee.y=b.y;corners=[a,knee,b]
            var local_route: Array[Vector3]=[]
            for segment in range(corners.size()-1):
                var from: Vector3=corners[segment];var to: Vector3=corners[segment+1]
                helper.ramp(group,from,to,width,color,floor_y if kind in ["stairs","ramp"] else minf(from.y,to.y)-.45)
                var count: int=maxi(1,ceili(from.distance_to(to)/.55))
                for n in range(count+1):
                    var pos: Vector3=from.lerp(to,n/float(count));_waypoint(pos,kind);local_route.append(pos)
            if kind=="stairs":
                for n in range(0,local_route.size(),1):
                    var mesh:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(width,.07,.22)
                    mesh.mesh=box;mesh.position=local_route[n]+Vector3.UP*.02;mesh.rotation.y=atan2(b.x-a.x,b.z-a.z)
                    var mat:=StandardMaterial3D.new();mat.albedo_color=color.lightened(.1 if n%2==0 else 0);mesh.material_override=mat;group.add_child(mesh)
    if modular:
        preload("res://Maps/TowerClimb/module_geometry.gd").new().build(self,data["module_variants"],plan)
    var goal: Vector3=_v(data["goal"])
    if not modular:
        helper.block(self,goal-Vector3.UP*.25,Vector3(5,.5,5),Color("#c9ae5c"),"Summit")
    var pole: StaticBody3D=helper.block(self,goal+Vector3.UP*1.6,Vector3(.12,3.2,.12),Color("#d9e7ed"),"FlagPole")
    if not plan.is_empty():
        pole.collision_layer = 0
    flag=helper.block(self,goal+Vector3(.65,2.6,0),Vector3(1.3,.8,.06),Color("#ffd458"),"Flag")
    flag.collision_layer=0
    var spawns:=Node3D.new();spawns.name="SpawnPoints";add_child(spawns)
    for point in preload("res://Maps/TowerClimb/tower_spawns.gd").points(data):
        var marker:=Marker3D.new();marker.position=point;spawns.add_child(marker)
func _process(delta: float) -> void:
    flag_time+=delta
    if is_instance_valid(flag):flag.rotation.y=sin(flag_time*2)*.12
func is_safe_position(pos: Vector3,_avoid: bool=true) -> bool:
    var west: float = -54 if definition.has("route_plan") else -46
    return pos.x>west and pos.x<62 and absf(pos.z)<41
func goal_winner(bodies: Dictionary) -> int:
    var goal: Vector3=_v(definition["goal"])
    for id in bodies:
        var pos: Vector3=bodies[id].position
        if Vector2(pos.x-goal.x,pos.z-goal.z).length()<float(definition.get("goal_radius",1.7)) and absf(pos.y-goal.y)<1.5:return int(id)
    return -1
func route_points(_index: int=0) -> Array:return route
func _v(p: Array) -> Vector3:return Vector3(p[0],p[1],p[2])
func _a(p: Vector3) -> Array:return [p.x,p.y,p.z]

func _waypoint(point: Vector3,kind: String) -> void:
    if not route.is_empty() and _v(route[-1]).distance_to(point)<.02:return
    route.append(_a(point));route_kinds.append(kind)

func ground_path(start: Vector3,finish: Vector3) -> Array:
    if ground_navigation==null:ground_navigation=preload("res://Maps/TowerClimb/ground_navigation.gd").new()
    return ground_navigation.path(self,start,finish)


func _supports(floor_y: float) -> void:
    var supports: Array = [
        [Vector3(-16,0,8),Vector3(7.2,5.4,11),Color("#69798a"),"WestTower"],
        [Vector3(-7.75,0,16),Vector3(5.8,7.4,7.4),Color("#607083"),"WestButtress"],
        [Vector3(35,0,17),Vector3(8.4,19.8,8.2),Color("#637e87"),"EastTower"],
        [Vector3(43,0,10),Vector3(5.8,13.5,6.5),Color("#778398"),"HangingTurret"]]
    var stone: Texture2D = preload("res://Maps/Authored/surface_textures.gd").texture("stone",{})
    for entry in supports:
        var at: Vector3 = entry[0]
        var size: Vector3 = entry[1]
        var color: Color = entry[2]
        var floating: float = 8.0 if entry[3] == "HangingTurret" else 0.0
        at.y = floor_y + floating + size.y*.5
        var masonry: StaticBody3D = helper.block(self,at,size,color,entry[3])
        masonry.albedo_texture = stone
        for level in range(3):
            var band := at+Vector3.UP*((level-1)*size.y*.28)
            helper.block(self,band,Vector3(size.x+.55,.24,size.z+.55),color.lightened(.18),"StoneBand")
        for edge in [-1,1]:
            var rib := at+Vector3(float(edge)*size.x*.35,0,-size.z*.5)
            helper.block(self,rib,Vector3(.70,size.y,.50),color.darkened(.23),"Rib")

func reset_round() -> void:
    platform_time = 0
    for platform in module_platforms:
        platform.seek(0)

func advance(delta: float) -> void:
    platform_time += delta
    for platform in module_platforms:
        platform.seek(platform_time)

func round_state() -> Dictionary:
    return {"platform_time":platform_time} if not module_platforms.is_empty() else {}

func apply_state(state: Dictionary) -> void:
    platform_time = float(state.get("platform_time",0))
    for platform in module_platforms:
        platform.seek(platform_time)


func _route_supports(plan: Array, floor_y: float, seed_value: int) -> void:
    if plan.size()<4:return
    var count := 2+int(seed_value%2)
    var stone: Texture2D = preload("res://Maps/Authored/surface_textures.gd").texture("stone",{})
    for index in range(count):
        var section: Dictionary = plan[roundi(lerpf(2,plan.size()-2,index/float(count-1)))]
        var at := Composer.vector(section["entry"])
        var bottom := floor_y+8.0+float(index*5) if index>0 or absf(at.x+16)<8 else floor_y
        var top := at.y-.40
        var span := 4.0+float((seed_value>>(index*3))%4)*.6
        var color := Color("#627785").lerp(Color("#89839c"),index/float(count-1))
        var support: StaticBody3D = helper.block(self,Vector3(at.x,(top+bottom)*.5,at.z),Vector3(span,top-bottom,span),color,"TowerSupport")
        support.albedo_texture = stone
        for level in range(1,4):
            var y := lerpf(bottom,top,level*.23)
            helper.block(self,Vector3(at.x,y,at.z),Vector3(span+.44,.28,span+.44),color.lightened(.14),"Cornice")
        helper.block(self,Vector3(at.x,top-.22,at.z),Vector3(span+1.8,.38,span+1.8),color.lightened(.11),"Capital")
