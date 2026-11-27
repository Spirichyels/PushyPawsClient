extends Node3D

var destination := Vector3.ZERO
var first := true

func apply_effect(effect: Dictionary, _players: Dictionary) -> void:
    var p: Array = effect["pos"]
    destination = Vector3(p[0],p[1],p[2])
    if first or effect["burst"]:
        position=destination
    first=false
    $Model.visible = not effect["burst"]
    $Ring.visible = effect["burst"]
    if effect["burst"]:
        var phase := clampf((float(effect["age"])-float(effect["burst_at"]))/.36,0,1)
        $Ring.scale=Vector3.ONE*maxf(.16,float(effect["radius"])*phase)
        $Ring.material_override.albedo_color.a=1-phase
        return
    var d: Array = effect["direction"]
    rotation.y=atan2(float(d[0]),float(d[2]))
    $Model.apply_pose(effect)

func _process(delta: float) -> void:
    position=position.lerp(destination,1-exp(-delta*26))
