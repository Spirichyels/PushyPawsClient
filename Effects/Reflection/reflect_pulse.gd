extends MeshInstance3D

func apply_effect(effect: Dictionary, _players: Dictionary) -> void:
    var point: Array = effect["pos"]
    position = Vector3(point[0],point[1],point[2])
    var phase := float(effect["age"])/float(effect["duration"])
    scale = Vector3.ONE*(1.0+phase*.12)
    material_override.albedo_color.a = maxf(0,.45*(1-phase))
