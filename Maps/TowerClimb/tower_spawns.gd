extends RefCounted
static func points(data: Dictionary) -> Array[Vector3]:
    var result: Array[Vector3]=[]
    var start: Array=data["stages"][0]["from"]
    var center:=Vector3(start[0],float(data.get("surface_y",10.5))+.1,start[2])
    var radius: float=float(data.get("entry_spawn_distance",18))
    for index in range(32):
        var angle: float=lerpf(deg_to_rad(-70),deg_to_rad(70),index/31.0)
        result.append(center+Vector3(sin(angle),0,-cos(angle))*radius)
    return result
