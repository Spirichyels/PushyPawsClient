extends Node3D

func apply_status(data: Dictionary) -> void:
	var p: Array = data["pos"]
	position = Vector3(p[0], p[1], p[2])
	$Shield.visible = float(data.get("shield", 0.0)) > 0.0
	$Burning.visible = data.get("burn", false)
	$ReflectShield.visible = float(data.get("reflect",0)) > 0.0
