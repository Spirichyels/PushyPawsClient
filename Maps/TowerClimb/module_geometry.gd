extends RefCounted

const Composer = preload("res://Maps/TowerClimb/route_composer.gd")
const Layout = preload("res://Maps/TowerClimb/module_layout.gd")
const Moving = preload("res://Maps/Common/moving_platform.gd")

var map: Node3D
var helper: RefCounted
var index: int
var group: Node3D
var tint: Color
var yaw: float
var variant_index: int
var segment: Dictionary = {}
var from: Vector3
var to: Vector3

func build(tower: Node3D, selection: Dictionary, plan: Array = []) -> void:
    map = tower
    helper = tower.helper
    if not plan.is_empty():
        _assemble(plan)
        return
    var dock_group := Node3D.new()
    dock_group.name = "Landings"
    tower.add_child(dock_group)
    for port in [1,2,4,5,6]:
        var at: Vector3 = Layout.PORTS[port]
        helper.block(dock_group,at-Vector3.UP*.23,Vector3(3.8,.4,3.8),Color("#72858d"),"Landing")
    var catalog := Layout.definitions()
    for n in range(Layout.KINDS.size()):
        index = n
        var kind: String = Layout.KINDS[n]
        from = Layout.PORTS[index]
        to = Layout.PORTS[index+1]
        _build_module(kind,int(selection[kind]),catalog[kind],Color(Layout.COLORS[index]))

func _assemble(plan: Array) -> void:
    var catalog := Layout.definitions()
    var previous := Composer.vector(plan[0]["entry"])
    for stage in plan:
        segment = stage
        from = Composer.vector(stage["from"])
        to = Composer.vector(stage["to"])
        var entry := Composer.vector(stage["entry"])
        _connector(previous,entry,from)
        var kind: String = stage["kind"]
        _build_module(kind,int(stage["variant"]),catalog[kind],Color(Composer.PALETTE[kind]))
        previous = to

func _build_module(kind: String, variant: int, available: Array, color: Color) -> void:
    variant_index = variant
    tint = color
    var item: Dictionary = available[variant]
    group = Node3D.new()
    group.name = "Module_"+kind
    group.set_meta("variant_name",item["name"])
    group.set_meta("module_kind",kind)
    map.add_child(group)
    var along := _forward()
    yaw = atan2(along.x,along.z)
    if item.has("roof"):
        _room(item)
    elif item.has("steps"):
        _parkour(item)
    elif item.has("stations"):
        _moving(item)
    else:
        _track(item,kind)

func _connector(start: Vector3, corner: Vector3, finish: Vector3) -> void:
    var joint := Node3D.new()
    joint.name = "Connection"
    map.add_child(joint)
    var color := Color("#7b8996")
    helper.block(joint,corner-Vector3.UP*.20,Vector3(4.7,.4,4.7),color,"Landing")
    for pair in [[start,corner],[corner,finish]]:
        var a: Vector3 = pair[0]
        var b: Vector3 = pair[1]
        if a.distance_to(b)<.01:
            continue
        var bridge: StaticBody3D = helper.block(joint,a.lerp(b,.5)-Vector3.UP*.20,Vector3(3.8,.4,a.distance_to(b)+.10),color,"Connector")
        bridge.rotation.y = atan2(b.x-a.x,b.z-a.z)
        _waypoints(a,b,"connection")
    var heading := Composer.forward(corner,finish)
    var side := Vector3.UP.cross(heading)
    for offset in [-1.54,1.54]:
        var at: Vector3 = finish-heading*2.3+side*offset
        var lamp: StaticBody3D = helper.block(joint,at+Vector3.UP*.16,Vector3(.24,.36,.24),Color("#aad8dc"),"Guide")
        lamp.collision_layer = 0
        lamp.glow = .43

func _forward() -> Vector3:
    return Composer.forward(from,to)

func _point(local: Array) -> Vector3:
    return Composer.point(from,to,local)

func _box(at: Vector3, size: Vector3, color: Color, label: String = "") -> StaticBody3D:
    var block: StaticBody3D = helper.block(group,at,size,color,label)
    block.rotation.y = yaw
    return block

func _room(item: Dictionary) -> void:
    var start := _point([0,0,0])
    var finish := _point([0,1,1])
    var width := float(item["width"])
    var roof: String = item["roof"]
    if roof == "none":
        # Leave room for a ferry approaching diagonally under the edge of the courtyard.
        _strip([start,_room_point([0,0,.12]),_room_point([0,0,.19]),_room_point([0,0,.29]),_room_point([0,0,.88]),finish],
            width,Vector3.ZERO,[3.1,3.1,3.1,width,width,width])
    else:
        _strip([start,_point([0,0,.12]),_point([0,1,.88]),finish],width)
    var length := Vector2(finish.x-start.x,finish.z-start.z).length()
    for wall in item["walls"]:
        var h := float(wall[4])
        var bottom := _room_point([wall[0],0,wall[1]])
        _box(bottom+Vector3.UP*(h*.5-.4),Vector3(wall[2],h+1,wall[3]),tint.darkened(.32),"Partition")
    if roof != "none":
        var top := finish.y + (3.6 if roof=="low" else 4.5)
        for side in [-1,1]:
            var edge := _point([side*(width*.5-.2),.36,.36])
            var bottom := start.y-.35
            _box(Vector3(edge.x,(bottom+top)*.5,edge.z),Vector3(.4,top-bottom,length*.72),tint.darkened(.43),"Wall")
        if roof == "vault":
            for side in [-1,1]:
                var at := _point([side*(width*.25),.5,.5])
                var panel := _box(Vector3(at.x,top,at.z),Vector3(width*.56,.32,length),tint.darkened(.23),"Vault")
                panel.rotate_object_local(Vector3.BACK,float(side)*-.24)
        elif roof == "beams":
            for fraction in [.15,.38,.60,.84]:
                var beam := _point([0,fraction,fraction])
                for side in [-1,1]:
                    var roof_edge := _point([side*width*.25,fraction,fraction])
                    _box(roof_edge+Vector3.UP*3.8,Vector3(width*.5+.05,.55,3.85),tint.darkened(.29),"CeilingBeam")
                _box(beam+Vector3.UP*3.8,Vector3(width,.24,.38),tint.lightened(.1))
        else:
            var middle := _point([0,.5,.5])
            _box(Vector3(middle.x,top,middle.z),Vector3(width,.45,length),tint.darkened(.31),"Roof")
    else:
        var variant: int = variant_index
        for side in [-1,1]:
            for fraction in [.32,.48,.65,.83]:
                if (int(fraction*10)+side+variant)%3==0:
                    continue
                var edge := _point([side*(width*.5-.25),fraction,fraction])
                var length_m := 2.4 if variant in [0,1] else 1.2
                _box(edge+Vector3.UP*.22,Vector3(.45,1.35,length_m),tint.darkened(.35),"Parapet")
    var path: Array = item["path"].map(func(point):return _room_point(point))
    for n in range(path.size()-1):
        _room_waypoints(path[n],path[n+1])

func _room_point(local: Array) -> Vector3:
    return _point([local[0],clampf((float(local[2])-.12)/.76,0,1),local[2]])

func _room_waypoints(a: Vector3, b: Vector3) -> void:
    var start := _point([0,0,0])
    var finish := _point([0,1,1])
    var direction := _forward()
    var length := (finish-start).dot(direction)
    var count := maxi(1,ceili(a.distance_to(b)/.6))
    for n in range(count+1):
        var at := a.lerp(b,n/float(count))
        var fraction := (at-start).dot(direction)/length
        at.y = lerpf(start.y,finish.y,clampf((fraction-.12)/.76,0,1))
        map._waypoint(at,"room")

func _parkour(item: Dictionary) -> void:
    var total: int = item["steps"].size()
    for n in range(total):
        var raw: Array = item["steps"][n]
        var center := _point(raw)
        var width := float(raw[3])
        var depth := width if item["style"] != "beam" or n in [0,total-1] else minf(width,1.35)
        _box(center-Vector3.UP*.18,Vector3(width,.36,depth),tint.lightened(float(n%3)*.045),"Jump%d"%n)
        match item["style"]:
            "pillars","columns":
                var length := 4.5+float(n%3)*.8 if item["style"]=="pillars" else 2.4+float(n%4)*.9
                _box(center-Vector3.UP*(length*.5+.18),Vector3(width*.37,length,depth*.37),tint.darkened(.36))
            "tooth":
                _box(center-Vector3.UP*1.0,Vector3(width*.7,1.6,depth*.65),tint.darkened(.32))
            "hanging":
                var axis := Vector3.UP.cross(_forward())
                _box(center-Vector3.UP*1.75+axis*(width*.46),Vector3(.11,3.18,.11),tint.darkened(.37))
            "beam":
                _box(center-Vector3.UP*.63,Vector3(.36,1.1,depth),tint.darkened(.27))
        map._waypoint(center,"parkour")

func _track(item: Dictionary, kind: String) -> void:
    var local: Array = item["path"].duplicate(true)
    if kind == "stairs":
        for point in local:
            point[2] = .24+.64*float(point[2])
        local.push_front([0,0,0])
        local.append([0,1,1])
    elif kind == "flag":
        for point in local:
            point[2] = .18+.82*float(point[2])
        local.push_front([0,0,0])
    var path: Array = local.map(func(point):return _point(point))
    if kind == "bridge" and segment.is_empty():
        var last: Vector3 = path[-1]
        path.insert(path.size()-1,last-_forward()*2.6)
    var width := float(item["width"])
    _strip(path,width)
    for n in range(path.size()-1):
        var a: Vector3 = path[n]
        var b: Vector3 = path[n+1]
        if item["style"] == "steps" and b.y-a.y > .06:
            _stairs(a,b,width)
        _waypoints(a,b,kind)
        if item["rail"] != "none" and not (kind=="flag" and n==0):
            var padding := minf(.49,1.8/a.distance_to(b))
            var inset := minf(.49,1.35/a.distance_to(b))
            var first := a.lerp(b,padding if n==0 else inset if not segment.is_empty() else 0)
            var last := b.lerp(a,padding if n==path.size()-2 else inset if not segment.is_empty() else 0)
            if first.distance_to(last) > 1.4:
                _rail(first,last,width,str(item["rail"]))
    _decoration(item,path,width)
    if kind == "flag":
        var finish: Vector3 = path[-1]
        var deck_size := Vector3(6.4,.58,5.4) if item["decor"] in ["beacon","crown"] else Vector3(4.8,.5,4.4)
        var forward := _forward()
        var deck_center := finish+forward*(deck_size.z*.5-.36)
        _box(deck_center-Vector3.UP*(deck_size.y*.5+.02),deck_size,tint.lightened(.18),"Summit")
        var side := Vector3.UP.cross(_forward())
        for sign_value in [-1,1]:
            var post_at: Vector3 = deck_center+side*float(sign_value)*(deck_size.x*.5-.25)
            var height := 2.9 if item["decor"] in ["crown","gate"] else 1.25
            _box(post_at+Vector3.UP*(height*.5),Vector3(.44,height,deck_size.z*.78 if item["decor"]=="crown" else .42),tint.darkened(.3),"SummitPost")

func _stairs(a: Vector3, b: Vector3, width: float) -> void:
    var diff := b-a
    var horizontal := Vector3(diff.x,0,diff.z)
    var count := maxi(1,maxi(ceili(absf(diff.y)/.19),ceili(horizontal.length()/1.05)))
    var length := horizontal.length()/count
    var bearing := atan2(horizontal.x,horizontal.z)
    # Shallow tread lines show the slope without changing the character controller's floor.
    for n in range(count):
        var center := a.lerp(b,(n+.5)/float(count))
        var tread := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(width,.034,minf(length*.16,.1))
        tread.mesh = mesh
        tread.position = center+Vector3.UP*.02
        tread.rotation.y = bearing
        var material := StandardMaterial3D.new()
        material.albedo_color = tint.lightened(.10)
        tread.material_override = material
        group.add_child(tread)

func _rail(a: Vector3, b: Vector3, width: float, sides: String) -> void:
    var delta := b-a
    var side := Vector3.UP.cross(Vector3(delta.x,0,delta.z).normalized())
    for value in [-1,1]:
        if sides == "left" and value > 0 or sides == "right" and value < 0:
            continue
        var lateral: Vector3 = side*(width*.5-.08)*float(value)
        var rail: StaticBody3D = helper.block(group,a.lerp(b,.5)+lateral+Vector3.UP*.72,Vector3(.13,.15,maxf(.15,delta.length()-.86)),tint.darkened(.4),"Rail")
        rail.look_at(b+lateral+Vector3.UP*.72)
        for along in [.15,.5,.85]:
            _box(a.lerp(b,along)+lateral+Vector3.UP*.34,Vector3(.14,.68,.14),tint.darkened(.42))

func _decoration(item: Dictionary,path: Array,width: float) -> void:
    var style: String = item["decor"]
    for n in range(path.size()-1):
        var a: Vector3 = path[n]
        var b: Vector3 = path[n+1]
        var p := a.lerp(b,.53)
        if a.distance_to(b)<3.2:
            continue
        if style in ["arches","gate"]:
            var heading := Composer.forward(a,b)
            var side := Vector3.UP.cross(heading)
            var span := width*.65+.38
            var bearing := atan2(heading.x,heading.z)
            var safe := true
            for direction in [-1,1]:
                var foot := p+side*span*float(direction)
                if not _clear_post(foot,path):
                    safe = false
            if safe:
                for direction in [-1,1]:
                    var pillar := _box(p+side*span*float(direction)+Vector3.UP*1.65,Vector3(.35,3.3,.5),tint.darkened(.42),"ArchPillar")
                    pillar.rotation.y = bearing
                var lintel := _box(p+Vector3.UP*3.45,Vector3(span*2+.35,.35,.45),tint.darkened(.38),"ArchLintel")
                lintel.rotation.y = bearing
        elif style in ["spires","posts","cables","turret","mast","beacon"]:
            var span := 2.7 if style in ["beacon","mast","cables"] else 1.6
            var heading := (b-a)
            heading.y = 0
            var offset := Vector3.UP.cross(heading.normalized())*(width*.75)*float(1-2*(n%2))
            _box(p+offset-Vector3.UP*1.6,Vector3(.44,span,.48),tint.darkened(.33),"Support")

func _clear_post(at: Vector3, path: Array) -> bool:
    var ground := Vector3(at.x,0,at.z)
    for n in range(path.size()-1):
        var start: Vector3 = path[n]
        var end: Vector3 = path[n+1]
        if at.y<minf(start.y,end.y)-3.5 or at.y>maxf(start.y,end.y)+2:
            continue
        var on_path := Geometry3D.get_closest_point_to_segment(ground,Vector3(start.x,0,start.z),Vector3(end.x,0,end.z))
        if ground.distance_to(on_path)<.94:
            return false
    return true

func _moving(item: Dictionary) -> void:
    var stations: Array = item["stations"].map(func(point):return _point(point))
    var direction := _forward()
    for n in range(item["links"].size()):
        var a: Vector3 = stations[n]
        var b: Vector3 = stations[n+1]
        var link: Variant = item["links"][n]
        if link is String:
            var segments: Array = [a]
            var connects_from := n>0 and item["links"][n-1] is Array
            var connects_to: bool = n+1<item["links"].size() and item["links"][n+1] is Array
            var inset: float = minf(.75,(b-a).dot(direction)*.30)
            var first := a+direction*inset if connects_from else a
            var last := b-direction*inset if connects_to else b
            if connects_from:
                segments.append(first)
            if connects_to:
                segments.append(last)
            elif b.is_equal_approx(to) and b.y-a.y>.1 and (b-a).dot(direction)>2.3:
                segments.append(b-direction*1.95)
            segments.append(b)
            _strip(segments,3.3,direction)
            if segments.size()>2 and not connects_to:
                for leg in range(segments.size()-1):
                    var approach: Vector3 = first if leg==0 else segments[leg]
                    _waypoints(approach,segments[leg+1],"moving")
            else:
                _waypoints(first,last,"moving")
        else:
            var deck := Vector3(link[2],.38,link[3])
            var reach := deck.z*.5+.10
            var origin := a+direction*reach-Vector3.UP*(deck.y*.5)
            var destination := b-direction*reach-Vector3.UP*(deck.y*.5)
            if item.get("lift_guides",false):
                _box(origin-Vector3.UP*2+Vector3.UP.cross(direction)*2.1,Vector3(.34,8,.34),tint.darkened(.35),"LiftGuide")
                _box(origin-Vector3.UP*2-Vector3.UP.cross(direction)*2.1,Vector3(.34,8,.34),tint.darkened(.35),"LiftGuide")
            var platform := Moving.create(origin,deck,tint.lightened(.23),destination-origin,float(link[1]),yaw)
            platform.name = "Ferry%d" % n
            group.add_child(platform)
            map.module_platforms.append(platform)
            var top := Vector3.UP*(deck.y*.5)
            var hold := a-direction*.68
            if not map.route.is_empty():
                var last: Array = map.route[-1]
                hold.y = last[1]
            var after: Vector3 = stations[n+2]
            var exit := b+direction*minf(.75,(after-b).dot(direction)*.30)
            map._waypoint(origin+top,"ferry")
            map.module_ferries[map.route.size()-1] = {"platform":platform,"deck":deck,"hold":hold,
                "origin":origin+top,"destination":destination+top,"exit":exit,"direction":direction}

func _waypoints(a: Vector3,b: Vector3,kind: String) -> void:
    var count := maxi(1,ceili(a.distance_to(b)/.65))
    for n in range(count+1):
        map._waypoint(a.lerp(b,n/float(count)),kind)


func _strip(points: Array,width: float,terminal: Vector3 = Vector3.ZERO,widths: Array = []) -> void:
    var edges: Array = []
    for n in range(points.size()):
        var at: Vector3 = points[n]
        var incoming: Vector3 = at-points[n-1] if n>0 else points[1]-at
        var outgoing: Vector3 = points[n+1]-at if n<points.size()-1 else incoming
        incoming.y = 0
        outgoing.y = 0
        var left := Vector3.UP.cross(incoming.normalized())
        var right := Vector3.UP.cross(outgoing.normalized())
        if not terminal.is_zero_approx():
            left = Vector3.UP.cross(terminal)
            right = left
        var across := (left+right).normalized()
        var span: float = width if widths.is_empty() else widths[n]
        var extension := span*.5/maxf(.57,across.dot(left))
        edges.append([at-across*extension,at+across*extension])
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for n in range(edges.size()-1):
        var top: Array = [edges[n][0],edges[n][1],edges[n+1][1],edges[n+1][0]]
        var near_center: Vector3 = top[0].lerp(top[1],.46)
        var far_center: Vector3 = top[3].lerp(top[2],.46)
        _quad(surface,[top[0],near_center,far_center,top[3]],tint)
        _quad(surface,[near_center,top[1],top[2],far_center],tint)
        var bottom: Array = top.map(func(point):return point-Vector3.UP*.24)
        for side in [1,3]:
            var next: int = (side+1)%4
            _quad(surface,[top[side],bottom[side],bottom[next],top[next]],tint.darkened(.28))
    surface.generate_normals()
    var visual := MeshInstance3D.new()
    visual.mesh = surface.commit()
    var collider := CollisionShape3D.new()
    collider.shape = visual.mesh.create_trimesh_shape()
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    body.add_child(collider)
    group.add_child(body)
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.cull_mode = BaseMaterial3D.CULL_DISABLED
    visual.material_override = material
    group.add_child(visual)

func _quad(surface: SurfaceTool,points: Array,color: Color) -> void:
    for i in [0,1,2,0,2,3]:
        surface.set_color(color)
        surface.add_vertex(points[i])
