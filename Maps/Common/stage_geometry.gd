extends RefCounted
const BLOCK=preload("res://Maps/Common/MapBlock.tscn")
func block(parent: Node,at: Vector3,size: Vector3,color: Color,name_hint: String="") -> StaticBody3D:
    var item: StaticBody3D=BLOCK.instantiate()
    if not name_hint.is_empty():item.name=name_hint
    item.dimensions=size;item.tint=color;item.position=at;parent.add_child(item)
    return item
func ramp(parent: Node,a: Vector3,b: Vector3,width: float,color: Color,base_y: float) -> void:
    ramp_path(parent,[a,b],width,color,base_y)
func ramp_path(parent: Node,path: Array,width: float,color: Color,base_y: float) -> void:
    var axis: Vector3=(path[-1]-path[0]).normalized()
    var side: Vector3=Vector3.UP.cross(axis).normalized()*width*.5
    var points:=PackedVector3Array()
    for center in path:
        for p in [center-side,center+side]:
            points.append(p);points.append(Vector3(p.x,base_y-.3,p.z))
    var shape:=ConvexPolygonShape3D.new();shape.points=points
    var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0
    var collision:=CollisionShape3D.new();collision.shape=shape;body.add_child(collision)
    var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for index in range(path.size()-1):
        var a: Vector3=path[index];var b: Vector3=path[index+1]
        var a_bottom:=Vector3(a.x,base_y-.3,a.z);var b_bottom:=Vector3(b.x,base_y-.3,b.z)
        var faces: Array=[
            [a-side,a+side,b+side,b-side],
            [a-side,b-side,b_bottom-side,a_bottom-side],
            [a+side,a_bottom+side,b_bottom+side,b+side],
            [a_bottom-side,b_bottom-side,b_bottom+side,a_bottom+side]]
        if index==0:faces.append([a-side,a_bottom-side,a_bottom+side,a+side])
        if index==path.size()-2:faces.append([b-side,b+side,b_bottom+side,b_bottom-side])
        for face in range(faces.size()):
            st.set_color(color if face==0 else color.darkened(.2))
            for indices in [[0,2,1],[0,3,2]]:
                for vertex in indices:st.add_vertex(faces[face][vertex])
    st.generate_normals()
    var visual:=MeshInstance3D.new();visual.mesh=st.commit()
    var material:=StandardMaterial3D.new();material.albedo_color=Color.WHITE;material.vertex_color_use_as_albedo=true;material.cull_mode=BaseMaterial3D.CULL_DISABLED
    visual.material_override=material;body.add_child(visual);parent.add_child(body)
