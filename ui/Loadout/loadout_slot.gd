extends Button
@export_range(0,5) var slot_index:=0
signal selected(index: int)
func _ready() -> void:
	pressed.connect(func(): selected.emit(slot_index))
func show_slot(id: String, definition: Dictionary, level: int, chosen: bool) -> void:
	$Content/Key.text=["ЛКМ","Q","E","R","F","C"][slot_index]
	$Content/Name.text=definition.get("name","Свободно")
	$Content/Level.text="Ур. %d / 10"%level if not id.is_empty() else "Пустой слот"
	disabled=slot_index==0
	modulate=Color("#9cddff") if chosen else Color.WHITE
	tooltip_text="Толчок всегда на ЛКМ" if slot_index==0 else "Выбрать этот слот для замены"
