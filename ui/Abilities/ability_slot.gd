extends Button
const Text = preload("res://ui/Abilities/ability_text.gd")
const Catalog = preload("res://Shared/catalog.gd")
@export_range(0, 5) var slot_index := 0
signal slot_selected(index: int)
func _ready() -> void:
	pressed.connect(func(): slot_selected.emit(slot_index))
func show_account(account: Dictionary, catalog: Dictionary) -> void:
	$Content/Key.text = Text.slot_label(slot_index)
	var loadout: Array = account.get("loadout", ["", "", "", "", "", ""])
	var id := str(loadout[slot_index])
	var definition: Dictionary = catalog.get(id, {})
	if definition.is_empty():
		modulate = Color.WHITE
		$Content/Icon.texture = null
		$Content/Detail.text = "Пусто"
		tooltip_text = "Свободный слот. Выбери способность в магазине [B]."
		return
	var level := int(account.get("levels", {}).get(id, 0))
	$Content/Icon.texture = load("res://Art/Abilities/%s.png" % definition["icon"])
	$Content/Icon.modulate = Color(definition["color"])
	var cooldown := float(account.get("cooldowns", {}).get(id, 0))
	$Content/Detail.text = "%.1f c" % cooldown if cooldown > 0.0 else "Ур. %d" % level
	modulate = Color(0.65, 0.65, 0.7) if cooldown > 0 else Color.WHITE
	tooltip_text = "%s · уровень %d\n%s\n\n%s" % [definition["name"], level, preload("res://Shared/ability_input.gd").label(definition)+"\n"+str(definition["description"]), Text.display_stats(definition,Catalog.upgraded_stats(definition, level,account.get("upgrades",{}).get(id,{})))+" • Каст: %s с"%definition.get("cast_time",0)]
