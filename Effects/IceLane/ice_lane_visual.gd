extends MeshInstance3D

const GrassSector = preload("res://Maps/GrassLava/grass_sector.gd")
const BASE_LIFT := .035
const CORE := Color(.20,.62,.92,.77)
const ICE := Color(.32,.80,1,.78)
const EDGE := Color(.74,.97,1,.84)
var surface := StandardMaterial3D.new()
var display_lift := BASE_LIFT

func _ready() -> void:
    surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    surface.vertex_color_use_as_albedo = true
    surface.cull_mode = BaseMaterial3D.CULL_DISABLED
    material_override = surface

func apply_effect(effect: Dictionary, _players: Dictionary) -> void:
    if mesh == null:
        var arena: Node = get_tree().current_scene.get_node_or_null("ArenaMap")
        if is_instance_valid(arena) and arena.map_id=="GrassLava":
            display_lift += GrassSector.DISPLAY_LIFT
        var center := _point(effect["pos"])
        var rim: Array = effect["rim"]
        var patch := ImmediateMesh.new()
        patch.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
        for i in range(rim.size()):
            var a := _point(rim[i])
            var b := _point(rim[(i+1)%rim.size()])
            if (a-center).cross(b-center).length_squared() < .00001:
                continue
            var inner_a := center.lerp(a,.86)
            var inner_b := center.lerp(b,.86)
            _triangle(patch,center,inner_a,inner_b,CORE,ICE,ICE)
            _triangle(patch,inner_a,a,b,ICE,EDGE,EDGE)
            _triangle(patch,inner_a,b,inner_b,ICE,EDGE,ICE)
        patch.surface_end()
        mesh = patch
    surface.albedo_color.a = clampf((float(effect["duration"])-float(effect["age"]))*3,0,1)

func _triangle(patch: ImmediateMesh,a: Vector3,b: Vector3,c: Vector3,color_a: Color,color_b: Color,color_c: Color) -> void:
    patch.surface_set_color(color_a)
    patch.surface_add_vertex(a+Vector3.UP*display_lift)
    patch.surface_set_color(color_b)
    patch.surface_add_vertex(b+Vector3.UP*display_lift)
    patch.surface_set_color(color_c)
    patch.surface_add_vertex(c+Vector3.UP*display_lift)

func _point(coords: Array) -> Vector3:
    return Vector3(coords[0],coords[1],coords[2])
