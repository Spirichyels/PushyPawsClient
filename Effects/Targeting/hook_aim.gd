extends Node3D
func show_direction(origin: Vector3,direction: Vector3,length: float,target_in_sight: bool,width: float=.3) -> void:
    var z: Vector3=direction.normalized()
    var up: Vector3=Vector3.UP if absf(z.dot(Vector3.UP))<.98 else Vector3.FORWARD
    var x: Vector3=up.cross(z).normalized()
    var y: Vector3=z.cross(x).normalized()
    global_transform=Transform3D(Basis(x,y,z),origin)
    $Line.position=Vector3(0,0,length*.5)
    $Line.scale=Vector3(maxf(.1,width)/.3,1,maxf(.01,length))
    $Arrow.position=Vector3(0,0,length)
    var color:=Color(.35,1,.66,.25) if target_in_sight else Color(.24,.78,1,.18)
    $Line.material_override.albedo_color=color
