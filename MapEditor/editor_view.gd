extends SubViewportContainer

signal object_picked(index: int)
signal place_requested(point: Vector3, normal: Vector3)

const Objects = preload("res://Maps/Authored/map_objects.gd")
const Document = preload("res://Maps/Authored/map_document.gd")
const SELECTION := Color("#ffff87")
const TRAVEL := Color("#67ffe2")

var space: SubViewport
var camera: Camera3D
var geometry: Node3D
var guides: MeshInstance3D
var floor_grid: MeshInstance3D
var target := Vector3(0,10.5,0)
var yaw := .62
var pitch := .62
var distance := 39.0
var working_height := 10.5
var orbiting := false
var panning := false
var placing := false
var playback := false
var elapsed := 0.0
var platforms: Array[Node3D] = []

func _ready() -> void:
    stretch = true
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    mouse_default_cursor_shape = Control.CURSOR_CROSS
    space = SubViewport.new()
    space.own_world_3d = true
    space.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    add_child(space)
    var world := WorldEnvironment.new()
    world.environment = Environment.new()
    world.environment.background_mode = Environment.BG_COLOR
    world.environment.background_color = Color("#1a2530")
    world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    world.environment.ambient_light_color = Color("#a9c1d5")
    world.environment.ambient_light_energy = .67
    space.add_child(world)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-58,-32,0)
    light.light_energy = .95
    space.add_child(light)
    camera = Camera3D.new()
    space.add_child(camera)
    geometry = Node3D.new()
    space.add_child(geometry)
    guides = MeshInstance3D.new()
    space.add_child(guides)
    floor_grid = MeshInstance3D.new()
    space.add_child(floor_grid)
    _grid()
    _aim()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        match event.button_index:
            MOUSE_BUTTON_RIGHT: orbiting = event.pressed
            MOUSE_BUTTON_MIDDLE: panning = event.pressed
            MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
                if event.pressed:
                    distance = clampf(distance * (.86 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.16),2,320)
                    _aim()
            MOUSE_BUTTON_LEFT:
                if event.pressed:
                    _pick(event.position)
        accept_event()
    elif event is InputEventMouseMotion and (orbiting or panning):
        if orbiting:
            yaw -= event.relative.x*.008
            pitch = clampf(pitch+event.relative.y*.008,.10,1.54)
        else:
            target -= (camera.global_basis.x*event.relative.x-camera.global_basis.y*event.relative.y)*distance*.0017
        _aim()
        accept_event()

func _process(delta: float) -> void:
    if playback:
        elapsed += delta
        for platform in platforms:
            platform.seek(elapsed)

func set_playback(active: bool) -> void:
    playback = active
    elapsed = 0
    for platform in platforms:
        platform.seek(0)

func rebuild(data: Dictionary, index: int) -> void:
    for child in geometry.get_children():
        geometry.remove_child(child)
        child.queue_free()
    platforms.clear()
    var textures := Objects.texture_cache(data)
    for n in range(data["objects"].size()):
        var item: Dictionary = data["objects"][n]
        var built := Objects.build(geometry,item,textures,true)
        built.set_meta("editor_index",n)
        if item["type"] == "platform":
            platforms.append(built)
    highlight(data,index)

func highlight(data: Dictionary, index: int) -> void:
    guides.mesh = null
    if index < 0 or index >= data["objects"].size():
        return
    var item: Dictionary = data["objects"][index]
    var point := Document.vector(item["position"])
    var size := Document.vector(item["size"])
    var angle := deg_to_rad(float(item["angle"]))
    if item["type"] == "spawn":
        point.y += .13
    if item["type"] == "flag":
        size = Vector3(maxf(.55,size.x*2),2.55,.25)
        point.y += 1.26
    var mesh := ImmediateMesh.new()
    mesh.surface_begin(Mesh.PRIMITIVE_LINES,_guide_material())
    _outline(mesh,point,size*1.03,angle,SELECTION)
    if item["type"] == "platform":
        var end := point+Document.vector(item["travel"])
        _outline(mesh,end,size,angle,TRAVEL)
        _line(mesh,point,end,TRAVEL)
    mesh.surface_end()
    guides.mesh = mesh

func frame_selection(data: Dictionary, index: int) -> void:
    if index < 0:
        target = Vector3(0,working_height,0)
        distance = 39
    else:
        var item: Dictionary = data["objects"][index]
        target = Document.vector(item["position"])
        distance = clampf(Document.vector(item["size"]).length()*2,5,180)
    _aim()

func set_grid_height(height: float) -> void:
    working_height = height
    floor_grid.position.y = height-.015

func check_markers(data: Dictionary) -> String:
    var state := space.find_world_3d().direct_space_state
    var capsule := CapsuleShape3D.new()
    capsule.radius = .4624
    capsule.height = 1.5915
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = capsule
    query.collision_mask = 1
    for n in range(data["objects"].size()):
        var item: Dictionary = data["objects"][n]
        if item["type"] not in ["spawn","flag"]:
            continue
        var at := Document.vector(item["position"])
        var node: Node3D = geometry.get_child(n)
        if node is CollisionObject3D:
            query.exclude = [node.get_rid()]
        else:
            var exclusions: Array[RID] = []
            for child in node.get_children():
                if child is CollisionObject3D:
                    exclusions.append(child.get_rid())
            query.exclude = exclusions
        var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.06,at-Vector3.UP*.35,1,query.exclude)
        var ground := state.intersect_ray(ray)
        if ground.is_empty() or ground["normal"].y < .75:
            return "Объект %d (%s) должен стоять на полу." % [n+1,"спавн" if item["type"] == "spawn" else "флаг"]
        var floor: Vector3 = ground["position"]
        query.transform = Transform3D(Basis.IDENTITY,floor+Vector3.UP*(capsule.height*.5+.06))
        if not state.intersect_shape(query,1).is_empty():
            return "Оставь свободное место для игрока у объекта %d." % (n+1)
    return ""

func _pick(position: Vector2) -> void:
    var origin := camera.project_ray_origin(position)
    var direction := camera.project_ray_normal(position)
    var ray := PhysicsRayQueryParameters3D.create(origin,origin+direction*720,1)
    var hit := space.find_world_3d().direct_space_state.intersect_ray(ray)
    if not placing:
        var node: Node = hit.get("collider")
        while node and not node.has_meta("editor_index"):
            node = node.get_parent()
        object_picked.emit(int(node.get_meta("editor_index")) if node else -1)
        return
    if not hit.is_empty():
        place_requested.emit(hit["position"],hit["normal"])
    elif absf(direction.y) > .001:
        var length := (working_height-origin.y)/direction.y
        if length > 0:
            place_requested.emit(origin+direction*length,Vector3.UP)

func _aim() -> void:
    var radial := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
    camera.position = target+radial*distance
    camera.look_at(target)

func _grid() -> void:
    var mesh := ImmediateMesh.new()
    var material := _guide_material()
    material.no_depth_test = false
    mesh.surface_begin(Mesh.PRIMITIVE_LINES,material)
    for axis in range(-80,81):
        var color := Color("#456277") if axis % 5 == 0 else Color("#2c3b4b")
        _line(mesh,Vector3(axis,0,-80),Vector3(axis,0,80),color)
        _line(mesh,Vector3(-80,0,axis),Vector3(80,0,axis),color)
    mesh.surface_end()
    floor_grid.mesh = mesh
    set_grid_height(working_height)

func _guide_material() -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.vertex_color_use_as_albedo = true
    material.no_depth_test = true
    return material

func _outline(mesh: ImmediateMesh, at: Vector3, size: Vector3, angle: float, color: Color) -> void:
    var points: Array[Vector3] = []
    for y in [-.5,.5]:
        for corner in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
            points.append(at+(Vector3(corner.x,y,corner.y)*size).rotated(Vector3.UP,angle))
    for i in range(4):
        _line(mesh,points[i],points[(i+1)%4],color)
        _line(mesh,points[4+i],points[4+(i+1)%4],color)
        _line(mesh,points[i],points[i+4],color)

func _line(mesh: ImmediateMesh, a: Vector3, b: Vector3, color: Color) -> void:
    mesh.surface_set_color(color)
    mesh.surface_add_vertex(a)
    mesh.surface_set_color(color)
    mesh.surface_add_vertex(b)
