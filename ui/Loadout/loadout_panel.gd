extends VBoxContainer
signal slot_selected(slot: int)
var selected_slot:=1
func _ready() -> void:
	for button in $Slots.get_children(): button.selected.connect(_select)
func _select(slot: int) -> void:
	if slot<1: return
	selected_slot=slot
	slot_selected.emit(slot)
func show_account(account: Dictionary, catalog: Dictionary) -> void:
	var loadout: Array=account.get("loadout",["shove","","","","",""])
	for i in range(6):
		var id:=str(loadout[i])
		$Slots.get_child(i).show_slot(id,catalog.get(id,{}),int(account.get("levels",{}).get(id,0)),i==selected_slot)
	$Hint.text="Выбран слот %s. Ниже нажми «Поставить в %s» у нужной способности. Снятые способности сохраняют уровни."%[["ЛКМ","Q","E","R","F","C"][selected_slot],["ЛКМ","Q","E","R","F","C"][selected_slot]]
