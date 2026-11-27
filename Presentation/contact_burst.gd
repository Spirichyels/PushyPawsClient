extends Node3D
var age:=0.0
func start(color: Color,damage: float) -> void:
    $Ring.material_override=$Ring.material_override.duplicate()
    $Ring.material_override.albedo_color=color
    $Amount.text="−%.1f"%damage
    $Amount.modulate=color
func _process(delta: float) -> void:
    age+=delta
    $Ring.scale=Vector3.ONE*(.1+age*4)
    $Amount.position.y=age*1.5
    $Ring.transparency=clampf(age/.35,0,1)
    $Amount.modulate.a=clampf(1-age/.65,0,1)
    if age>.65:queue_free()
