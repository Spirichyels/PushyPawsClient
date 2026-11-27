extends Node3D
const Catalog = preload("res://Skins/skin_catalog.gd")
signal model_changed(model: Node3D)
var skin_id := "classic"
var current_model: Node3D
var definitions := Catalog.all()
func _ready() -> void:
	current_model = get_child(0) as Node3D
	current_model.apply_color(Color(definitions[skin_id]["color"]))
func set_skin(id: String, color: Color = Color.TRANSPARENT) -> void:
	if not definitions.has(id): return
	if color.a <= 0.0: color = Color(definitions[id]["color"])
	if id == skin_id:
		current_model.apply_color(color)
		return
	var packed := load(str(definitions[id]["scene"])) as PackedScene
	if not packed:
		return
	var replacement := packed.instantiate() as Node3D
	if current_model:
		remove_child(current_model)
		current_model.queue_free()
	current_model = replacement
	current_model.fur_color = color
	skin_id = id
	add_child(current_model)
	model_changed.emit(current_model)
