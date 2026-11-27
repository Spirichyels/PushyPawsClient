extends AnimatableBody3D

var origin := Vector3.ZERO
var travel := Vector3.ZERO
var period := 6.0

static func create(at: Vector3, size: Vector3, tint: Color, offset: Vector3, seconds: float, angle: float = 0.0) -> AnimatableBody3D:
    var platform := AnimatableBody3D.new()
    platform.set_script(load("res://Maps/Common/moving_platform.gd"))
    platform.origin = at
    platform.travel = offset
    platform.period = seconds
    platform.position = at
    platform.rotation.y = angle
    platform.collision_layer = 1
    platform.collision_mask = 0
    platform.sync_to_physics = false
    var collider := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    platform.add_child(collider)
    var visual := MeshInstance3D.new()
    visual.name = "Mesh"
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = tint
    material.roughness = .8
    visual.material_override = material
    platform.add_child(visual)
    return platform

func seek(elapsed: float) -> void:
    var phase := fposmod(elapsed, period) / period
    var progress := clampf((phase - .10) / .30, 0, 1) - clampf((phase - .60) / .30, 0, 1)
    position = origin + travel * progress
