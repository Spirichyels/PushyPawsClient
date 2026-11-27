extends Node3D
@export var fur_color := Color("#e7aa5a")
var materials: Array[StandardMaterial3D] = []
var applied_color := Color.TRANSPARENT
func _ready() -> void:
	for node in $metarig.find_children("*", "MeshInstance3D", true, false):
		for surface in range(node.mesh.get_surface_count()):
			var original: Material = node.get_active_material(surface)
			if original is StandardMaterial3D:
				var material: StandardMaterial3D = original.duplicate()
				node.set_surface_override_material(surface, material)
				materials.append(material)
	apply_color(fur_color)
func apply_color(color: Color) -> void:
	if color == applied_color: return
	fur_color = color
	applied_color = color
	for material in materials:
		material.albedo_color = color
