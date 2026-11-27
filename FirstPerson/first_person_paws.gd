extends CanvasLayer
@onready var viewport: SubViewport = $Container/Viewport
@onready var rig: Node3D = $Container/Viewport/Rig
@onready var animator: AnimationPlayer = $Container/Viewport/Rig/Animator
var fur_materials: Array[StandardMaterial3D] = []
var last_color := Color.TRANSPARENT
var idle_time := 0.0
func _ready() -> void:
    for mesh in rig.find_children("*","MeshInstance3D",true,false):
        var material: Material = mesh.material_override
        if material is StandardMaterial3D and material.resource_name=="Fur":
            var copy: StandardMaterial3D = material.duplicate()
            mesh.material_override=copy
            fur_materials.append(copy)
func _process(delta: float) -> void:
    idle_time+=delta
    var shown: bool = Network.can_play() and Network.local_player.is_first_person and not Network.ability_ui.shop_open
    visible=shown
    viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED
    if not shown or not Network.cast_presentation: return
    var color := Color(str(Network.ability_ui.account.get("skin_color","#e7aa5a")))
    if color!=last_color:
        last_color=color
        for material in fur_materials: material.albedo_color=color
    var state: Dictionary = Network.cast_presentation.current_state()
    var phase: String = state.get("phase","")
    var clip := "idle"
    var sample := fmod(idle_time,2.0)
    var glow := false
    if not state.is_empty() and phase in ["casting","channel","released"]:
        var family: String = state.get("animation","gather")
        var elapsed := float(state.get("elapsed",0))
        var duration := maxf(.01,float(state.get("duration",.5)))
        if phase in ["casting","channel"]:
            clip=family
            sample=.64*minf(1.0,elapsed/duration) if phase=="casting" else .64
            glow=family in ["gather","ward"]
        elif elapsed<=duration:
            clip=family
            sample=.64+.36*clampf(elapsed/duration,0,1)
    if animator.current_animation!=clip: animator.play(clip,0.0,0.0)
    animator.seek(sample,true)
    _pose_forearms()
    rig.get_node("Glow").visible=glow
    if glow:
        var progress:=clampf(float(state.get("elapsed",0))/maxf(.01,float(state.get("duration",1))),0,1)
        rig.get_node("Glow").scale=Vector3.ONE*(.06+.10*progress)
        var material: StandardMaterial3D = rig.get_node("Glow").material_override
        material.albedo_color=Color(state.get("color","#ffffff"))
        material.emission=material.albedo_color

func _pose_forearms() -> void:
    # Keep forearms attached below the camera while authored paw clips move the hands.
    for side in range(2):
        var pivot: Node3D=rig.get_node("LeftPivot" if side==0 else "RightPivot")
        var arm: MeshInstance3D=pivot.get_node("Paw/Forearm")
        var wrist:=pivot.global_position+Vector3(0,0,.035)
        var anchor:=Vector3(-.35 if side==0 else .35,-.65,.05)
        var offset:=wrist-anchor
        var basis:=Basis(Quaternion(Vector3.UP,offset.normalized()))
        basis.y*=offset.length()/.36
        arm.global_transform=Transform3D(basis,(wrist+anchor)*.5)
