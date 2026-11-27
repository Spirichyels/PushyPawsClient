extends Node3D

@export var inner_radius := 15.0
@export var outer_radius := 45.0
@export var surface_y := 10.5

func configure(inner: float, outer: float, height: float) -> void:
	inner_radius = inner
	outer_radius = outer
	surface_y = height

func contains_point(pos: Vector3) -> bool:
	var radius := Vector2(pos.x, pos.z).length()
	return radius > inner_radius and radius <= outer_radius and pos.y <= surface_y + 0.4
