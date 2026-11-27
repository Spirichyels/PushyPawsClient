extends Node
var poses: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Presentation/gestures.json"))
var skeleton: Skeleton3D
var sparks: Array[MeshInstance3D]=[]
func bind(model: Node3D) -> void:
    skeleton=model.get_node("metarig/Skeleton3D")
    for node in sparks:
        if is_instance_valid(node):node.queue_free()
    sparks.clear()
    for side in range(2):
        var node:=MeshInstance3D.new();var sphere:=SphereMesh.new()
        sphere.radius=.075;sphere.height=.15;sphere.radial_segments=12;sphere.rings=6
        var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        node.mesh=sphere;node.material_override=mat;model.add_child(node);node.hide();sparks.append(node)
func clear() -> void:
    for node in sparks:
        if is_instance_valid(node):node.hide()
func apply(ability: String,progress: float,released: bool) -> void:
    if not skeleton or not poses.has(ability):return
    var p: Array=poses[ability]
    var definition: Dictionary=Network.ability_catalog.get(ability,{})
    for side in range(sparks.size()):
        var bone: int=skeleton.find_bone("hand.L" if side==0 else "hand.R")
        var pos: Vector3=(skeleton.global_transform*skeleton.get_bone_global_pose(bone)).origin
        sparks[side].global_position=pos
        sparks[side].scale=Vector3.ONE*(.7+progress*.7)
        sparks[side].material_override.albedo_color=Color(definition.get("color","#ffffff"))
        sparks[side].visible=not released
    var weight: float=(1.0-progress) if released else smoothstep(0,.35,progress)
    for pair in [["upper_arm.L",p[0]],["upper_arm.R",p[1]]]:
        var index: int=skeleton.find_bone(pair[0])
        var angles: Array=pair[1]
        var q:=Quaternion.from_euler(Vector3(angles[0],angles[1],angles[2])*weight)
        skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*q)
    var spine: int=skeleton.find_bone("spine.002")
    skeleton.set_bone_pose_rotation(spine,skeleton.get_bone_pose_rotation(spine)*Quaternion(Vector3.RIGHT,float(p[2])*weight))
