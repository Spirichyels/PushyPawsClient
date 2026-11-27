extends SubViewportContainer
@onready var appearance: Node3D = $Viewport/Appearance
func _ready() -> void:
	appearance.model_changed.connect(_animate)
	_animate(appearance.current_model)
func _animate(model: Node3D) -> void:
	var animation: AnimationPlayer = model.get_node("AnimationPlayer")
	animation.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	animation.play("Idle")
func show_skin(id: String, color: Color = Color.TRANSPARENT) -> void:
	appearance.set_skin(id, color)
func _process(delta: float) -> void:
	$Viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if is_visible_in_tree(): appearance.rotation.y += delta * 0.25
