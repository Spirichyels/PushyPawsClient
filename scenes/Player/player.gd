extends Node3D

@onready var camera_3d: Camera3D = $Camera3D
@onready var model: Node3D = $Model

var desired_position:=Vector3.ZERO
var first_snapshot:=true
var last_teleport := 0
var camera_yaw := 0.0
var camera_pitch := -12.0
var camera_distance := 3.0
var is_first_person := true
var sensitivity := 2.0
var last_sent_yaw := 0.0
var last_sent_pitch := 0.0


func apply_server_state(data: Dictionary) -> void:
	var coords: Array = data["pos"]
	desired_position = Vector3(coords[0], coords[1], coords[2])
	var teleport := int(data.get("teleport",0))
	if first_snapshot or teleport != last_teleport or global_position.distance_to(desired_position)>4:
		global_position=desired_position
	last_teleport=teleport
	first_snapshot=false
	rotation.y = data.get("rot", 0.0)
	model.apply_pose(data)
	model.visible = not (Network.local_player == self and is_first_person)
	if Network.local_player == self:
		_update_camera()


func activate_camera() -> void:
	camera_3d.make_current()
	_update_camera()
	_publish_look(true)


func _update_camera() -> void:
	model.visible = not is_first_person
	var yaw := deg_to_rad(camera_yaw)
	var pitch := deg_to_rad(camera_pitch)
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var eye := global_position + Vector3.UP * 1.5
	if not is_first_person:
		eye -= direction * camera_distance
	camera_3d.look_at_from_position(eye, eye + direction)
	_publish_look()


func _unhandled_input(event: InputEvent) -> void:
	if not Network.can_play() or Network.local_player != self:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Network.ability_ui.shop_open and not Preferences.touch_enabled():
		camera_yaw = wrapf(camera_yaw - event.relative.x * Preferences.sensitivity * 0.1, -180.0, 180.0)
		camera_pitch = clampf(camera_pitch - event.relative.y * Preferences.sensitivity * 0.1, -89.0, 89.0)
		_update_camera()


func _input(event: InputEvent) -> void:
	if not Network.can_play() or Network.local_player != self:
		return
	if event.is_action_pressed("toggle_view") and not Network.ability_ui.shop_open:
		is_first_person = not is_first_person
		_update_camera()


func _physics_process(_delta: float) -> void:
	if not Network.can_play() or Network.local_player != self:
		return

	var yaw := deg_to_rad(camera_yaw)
	var input: Vector2=Vector2.ZERO
	var sprinting: bool=Input.is_action_pressed("sprint")
	if not Network.ability_ui.shop_open:
		if Preferences.touch_enabled() and Network.touch_controls:
			input=Network.touch_controls.movement;sprinting=Network.touch_controls.sprinting
		elif Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:input=Input.get_vector("leftA","rightD","downS","upW")
	var forward := Vector3.BACK.rotated(Vector3.UP, yaw)
	var right := Vector3.LEFT.rotated(Vector3.UP, yaw)
	var move := right * input.x + forward * input.y
	Network.send_input(move.x,move.z,sprinting)

	if Input.is_action_just_pressed("jump") and not Network.ability_ui.shop_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Network.send_jump()

	_publish_look()

func _process(delta: float) -> void:
	if first_snapshot:return
	global_position=global_position.lerp(desired_position,1-exp(-delta*32))
	if Network.local_player==self:_update_camera()

func _publish_look(force: bool=false) -> void:
	if Network.local_player!=self or not Network.can_play():return
	var yaw: float=deg_to_rad(camera_yaw)
	var pitch: float=deg_to_rad(camera_pitch)
	if force or absf(angle_difference(last_sent_yaw,yaw))>.0005 or absf(last_sent_pitch-pitch)>.0005:
		last_sent_yaw=yaw;last_sent_pitch=pitch
		Network.send_rotation(yaw,pitch)
