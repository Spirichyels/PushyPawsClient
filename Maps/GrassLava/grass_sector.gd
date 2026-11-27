extends MeshInstance3D

const DISPLAY_LIFT := .07
@export var sector_id := 0
@export var inner_radius := 35.0
@export var outer_radius := 45.0
@export var start_angle := 0.0
@export var end_angle := PI / 6.0
func _ready() -> void:
	material_override = material_override.duplicate()
func configure(id: int, inner: float, outer: float, a: float, b: float, height: float) -> void:
	position.y = height + DISPLAY_LIFT
	var unchanged := mesh != null and inner_radius == inner and outer_radius == outer and start_angle == a and end_angle == b
	sector_id = id
	inner_radius = inner
	outer_radius = outer
	start_angle = a
	end_angle = b
	if unchanged: return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in range(8):
		var a0 := lerpf(a, b, float(step) / 8)
		var a1 := lerpf(a, b, float(step + 1) / 8)
		var vertices := [Vector3(sin(a0)*inner,0,cos(a0)*inner),Vector3(sin(a0)*outer,0,cos(a0)*outer),Vector3(sin(a1)*outer,0,cos(a1)*outer),Vector3(sin(a1)*inner,0,cos(a1)*inner)]
		for index in [0,2,1,0,3,2]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(vertices[index].x, vertices[index].z))
			surface.add_vertex(vertices[index])
	mesh = surface.commit()
func set_state(removed: bool, warning: bool) -> void:
	visible = not removed
	material_override.set_shader_parameter("warning", 1.0 if warning else 0.0)
