extends RefCounted
var grid: AStarGrid2D
var floor_y:=10.5
var origin:=Vector2(-46,-40)
var step:=2.0
func path(map: Node3D,start: Vector3,finish: Vector3) -> Array:
    if grid==null:_build(map)
    var first: Vector2i=_cell(start);var last: Vector2i=_cell(finish)
    var first_solid: bool=grid.is_point_solid(first);var last_solid: bool=grid.is_point_solid(last)
    grid.set_point_solid(first,false);grid.set_point_solid(last,false)
    var ids: Array[Vector2i]=grid.get_id_path(first,last)
    grid.set_point_solid(first,first_solid);grid.set_point_solid(last,last_solid)
    var points: Array=[]
    for id in ids:
        var at: Vector2=grid.get_point_position(id);points.append(Vector3(at.x,floor_y+.1,at.y))
    if not points.is_empty():points[-1]=finish
    return points
func _cell(point: Vector3) -> Vector2i:
    return Vector2i(clampi(roundi((point.x-origin.x)/step),0,grid.region.size.x-1),clampi(roundi((point.z-origin.y)/step),0,grid.region.size.y-1))
func _build(map: Node3D) -> void:
    floor_y=float(map.definition.get("surface_y",10.5))
    var extended: bool=map.definition.has("route_plan")
    if extended:origin=Vector2(-54,-40)
    grid=AStarGrid2D.new();grid.region=Rect2i(0,0,59 if extended else 55,41);grid.cell_size=Vector2.ONE*step;grid.offset=origin
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update()
    var capsule:=CapsuleShape3D.new();capsule.radius=.57;capsule.height=1.7
    var query:=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.collision_mask=1
    var space: PhysicsDirectSpaceState3D=map.get_world_3d().direct_space_state
    for z in range(grid.region.size.y):
        for x in range(grid.region.size.x):
            var id:=Vector2i(x,z);var at: Vector2=grid.get_point_position(id)
            query.transform=Transform3D(Basis.IDENTITY,Vector3(at.x,floor_y+.98,at.y))
            grid.set_point_solid(id,not space.intersect_shape(query,1).is_empty())
