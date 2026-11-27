extends Node3D

func apply_effect(effect: Dictionary, _players: Dictionary) -> void:
	var p: Array = effect["pos"]
	var origin: Array = effect["from"]
	$Destination.position = Vector3(p[0], p[1], p[2]) + Vector3.UP * float(effect["age"])
	$Origin.position = Vector3(origin[0], origin[1], origin[2]) + Vector3.UP * float(effect["age"])
