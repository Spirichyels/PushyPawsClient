extends CanvasLayer
var target_id:=-1
var candidates: Array[int]=[]
var active:=false
var first_person:=true
var hidden_model: Node3D
var view_target:=-1
var smooth_yaw:=0.0
var smooth_pitch:=0.0
var smooth_eye:=Vector3.ZERO
var smoothing: Dictionary=preload("res://Shared/catalog.gd").read_json("res://Data/Camera/spectator.json")
@onready var camera: Camera3D=$Camera
func _ready() -> void:
    $Panel/Actions/Previous.pressed.connect(func():cycle(-1))
    $Panel/Actions/Next.pressed.connect(func():cycle(1))
    $Panel/Actions/Mode.pressed.connect(toggle_mode)
    $Panel/Actions/Shop.pressed.connect(func():Network.ability_ui.toggle_shop())
func update_snapshot(snapshot: Dictionary) -> void:
    candidates.clear()
    for key in snapshot.get("players",{}):
        var id: int=int(key);var row: Dictionary=snapshot["players"][key]
        if id!=Network.my_id and float(row.get("death",-1))<0 and float(row.get("health",0))>0:candidates.append(id)
    candidates.sort()
    if target_id not in candidates:target_id=candidates[0] if not candidates.is_empty() else -1
func cycle(step: int) -> void:
    if candidates.is_empty():target_id=-1;return
    _restore_model()
    var index: int=candidates.find(target_id)
    target_id=candidates[posmod(index+step,candidates.size())]
func toggle_mode() -> void:
    first_person=not first_person;_restore_model()
func _restore_model() -> void:
    if is_instance_valid(hidden_model):hidden_model.show()
    hidden_model=null
func _process(delta: float) -> void:
    var was_active: bool=active
    active=Network.my_id>=0 and Network.match_state.get("phase","")=="playing" and not Network.can_play() and (not Network.match_flow or Network.match_flow.freeze_remaining<0) and target_id>=0
    $Panel.visible=active and not Network.ability_ui.shop_open
    if not active:
        _restore_model()
        if was_active and not Network.can_play():get_tree().current_scene.get_node("OverviewCamera").make_current()
        return
    if not Network.players.has(target_id):return
    var actor: Node3D=Network.players[target_id]
    var data: Dictionary=Network.latest_snapshot.get("players",{}).get(str(target_id),{})
    var yaw: float=float(data.get("rot",0));var pitch: float=float(data.get("pitch",0))
    var raw_eye: Vector3=actor.global_position+Vector3.UP*1.5
    if view_target!=target_id or not was_active:
        smooth_yaw=yaw;smooth_pitch=pitch;smooth_eye=raw_eye;view_target=target_id
    var rotation_factor: float=1-exp(-delta*float(smoothing.get("rotation_response",12)))
    smooth_yaw=lerp_angle(smooth_yaw,yaw,rotation_factor);smooth_pitch=lerpf(smooth_pitch,pitch,rotation_factor)
    if smooth_eye.distance_to(raw_eye)>float(smoothing.get("teleport_snap_distance",8)):smooth_eye=raw_eye
    else:smooth_eye=smooth_eye.lerp(raw_eye,1-exp(-delta*float(smoothing.get("position_response",18))))
    var direction:=Vector3(sin(smooth_yaw)*cos(smooth_pitch),sin(smooth_pitch),cos(smooth_yaw)*cos(smooth_pitch))
    var eye: Vector3=smooth_eye
    var position: Vector3=eye
    if first_person:
        if hidden_model!=actor.model:_restore_model();hidden_model=actor.model
        hidden_model.hide()
    else:
        _restore_model()
        position=eye-direction*3.2+Vector3.UP*.45
        var query:=PhysicsRayQueryParameters3D.create(eye,position,1)
        var hit: Dictionary=actor.get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():position=hit["position"]+hit["normal"]*.18
    camera.look_at_from_position(position,eye+direction*3);camera.make_current()
    $Panel/Actions/Name.text="Наблюдение: %s • %s HP"%[data.get("name","Кот"),snappedf(float(data.get("health",0)),.1)]
    $Panel/Actions/Mode.text="От 1 лица" if first_person else "От 3 лица"
    var viewport: Vector2=get_viewport().get_visible_rect().size
    WindowLayout.place("Spectator",$Panel,Vector2(16,viewport.y-65),Vector2(minf(viewport.x-32,900),50),"bottom_center")
func _unhandled_input(event: InputEvent) -> void:
    if not active or Network.ability_ui.shop_open:return
    if event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_LEFT:cycle(1);get_viewport().set_input_as_handled()
        elif event.button_index==MOUSE_BUTTON_RIGHT:cycle(-1);get_viewport().set_input_as_handled()
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_RIGHT:cycle(1);get_viewport().set_input_as_handled()
        elif event.keycode==KEY_LEFT:cycle(-1);get_viewport().set_input_as_handled()
        elif event.keycode==KEY_SPACE:toggle_mode();get_viewport().set_input_as_handled()
