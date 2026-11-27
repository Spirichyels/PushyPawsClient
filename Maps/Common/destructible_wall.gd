extends "res://Maps/Common/map_block.gd"
signal broken
@export var max_health:=60.0
@export var breakable:=true
@export var surface_kind:="wall"
var authored_tint := Color.TRANSPARENT
var health:=60.0
var warning_remaining:=-1.0
var cracks: MeshInstance3D
var warning_material: StandardMaterial3D
func _ready() -> void:
    super._ready();health=max_health
    _make_cracks();_appearance()
func _make_cracks() -> void:
    cracks=MeshInstance3D.new();cracks.name="Cracks";var mesh:=ImmediateMesh.new()
    mesh.surface_begin(Mesh.PRIMITIVE_LINES)
    for side in [-1,1]:
        var points: Array[Vector3]=[]
        for n in range(7):
            var u: float=(n/6.0-.5)*.8
            var v: float=(-.12 if n%2==0 else .12)
            var point: Vector3
            if surface_kind=="floor":point=Vector3(u*dimensions.x,dimensions.y*.5+.008,v*dimensions.z)
            elif dimensions.x<dimensions.z:point=Vector3(side*(dimensions.x*.5+.008),u*dimensions.y,v*dimensions.z)
            else:point=Vector3(v*dimensions.x,u*dimensions.y,side*(dimensions.z*.5+.008))
            points.append(point)
        for n in range(points.size()-1):mesh.surface_add_vertex(points[n]);mesh.surface_add_vertex(points[n+1])
        if surface_kind=="floor":break
    mesh.surface_end();cracks.mesh=mesh
    var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("#33281d")
    cracks.material_override=material;add_child(cracks)
func set_breakable(value: bool) -> void:
    if breakable==value:return
    breakable=value
    if is_node_ready():_appearance()
func take_damage(amount: float) -> void:
    if not breakable or health<=0 or amount<=0:return
    set_health(maxf(0,health-amount))
    if health<=0:broken.emit()
func fracture() -> void:
    if health<=0:return
    set_health(0);broken.emit()
func set_health(value: float) -> void:
    var next: float=clampf(value,0,max_health)
    if next==health and visible==(next>0):return
    health=next;visible=health>0;collision_layer=1 if health>0 else 0
    $Collision.set_deferred("disabled",health<=0)
    _appearance()
func set_warning(remaining: float) -> void:
    var starting: bool=warning_remaining<0 and remaining>=0
    warning_remaining=remaining
    if starting:
        set_breakable(true)
        warning_material=$Mesh.material_override.duplicate() as StandardMaterial3D
        warning_material.emission_enabled=true;warning_material.emission=Color("#ff762c")
        $Mesh.material_override=warning_material
    elif remaining<0 and warning_material:
        warning_material=null;_appearance()
func _appearance() -> void:
    tint=Color("#9c8458") if surface_kind=="floor" and breakable else Color("#5d6c6c") if surface_kind=="floor" else Color("#b0925c") if breakable else Color("#414f60")
    if authored_tint.a > 0:tint=authored_tint
    if is_instance_valid(cracks):cracks.visible=breakable
    if warning_material:$Mesh.material_override=warning_material
func _process(_delta: float) -> void:
    if warning_material and visible and DisplayServer.get_name()!="headless":
        var pulse: float=.5+.5*sin(Time.get_ticks_msec()*.018)
        warning_material.albedo_color=Color("#f4602d").lerp(Color("#ffcb63"),pulse)
        warning_material.emission_energy_multiplier=.4+pulse*1.2
func restore() -> void:
    set_warning(-1);set_health(max_health)
