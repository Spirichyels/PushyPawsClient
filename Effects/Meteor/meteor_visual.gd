extends Node3D

func apply_effect(effect: Dictionary, _players: Dictionary) -> void:
    var p: Array = effect["pos"]
    position = Vector3(p[0], p[1], p[2])
    var progress := clampf(float(effect["age"]) / float(effect["fall_time"]), 0.0, 1.0)
    var hit: bool = effect["impacted"]
    var n: Array=effect.get("normal",[0,1,0])
    var normal:=Vector3(n[0],n[1],n[2]).normalized()
    $Rock.position=normal*float(effect.get("spawn_distance",22.5))*(1-progress*progress)
    $Rock.rotation=Vector3(progress*5,progress*3,0);$Rock.visible=not hit
    $Tail.position=$Rock.position+normal*2.3;$Tail.visible=not hit
    $Ring.basis=Basis(Quaternion(Vector3.UP,Vector3(n[0],n[1],n[2]).normalized()))
    $Ring.position=normal*.06
    $Ring.scale = Vector3.ONE * float(effect["radius"]) / 4.0
    $Blast.position=normal*.3
    $Blast.visible = hit
    var size := float(effect["radius"]) * clampf((float(effect["age"]) - float(effect["fall_time"])) / 0.3, 0.1, 1.1)
    $Blast.scale = Vector3(size, maxf(0.2, size * 0.3), size)
