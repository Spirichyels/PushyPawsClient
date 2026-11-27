extends RefCounted
static func destination(space: PhysicsDirectSpaceState3D,hit: Dictionary,height: float=1.5915,radius: float=.4624) -> Vector3:
    var point: Vector3=hit["position"];var normal: Vector3=hit["normal"]
    if normal.y>.5:return point+Vector3.UP*.04
    var extent: float=radius+.12+(height*.5-radius)*absf(normal.y)
    var foot: Vector3=point+normal*extent-Vector3.UP*height*.5
    var ray:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*1.2,foot-Vector3.UP*1.5,1)
    var ground: Dictionary=space.intersect_ray(ray)
    if not ground.is_empty() and ground["normal"].y>.5:foot.y=maxf(foot.y,ground["position"].y+.08)
    return foot
