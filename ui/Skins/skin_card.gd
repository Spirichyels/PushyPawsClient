extends PanelContainer
signal preview_requested(id: String)
signal buy_requested(id: String)
signal equip_requested(id: String)
var skin_id := ""
var owned := false
func _ready() -> void:
	$Content/Buttons/Preview.pressed.connect(func(): preview_requested.emit(skin_id))
	$Content/Buttons/Action.pressed.connect(func():
		if owned: equip_requested.emit(skin_id)
		else: buy_requested.emit(skin_id))
func configure(id: String, definition: Dictionary, account: Dictionary) -> void:
	skin_id = id
	owned = id in account.get("owned_skins", ["classic"])
	$Content/Heading/Icon.modulate = Color(definition["color"])
	$Content/Heading/Name.text = definition["name"]
	var active := str(account.get("skin", "classic")) == id
	var price := int(definition["price"])
	$Content/Heading/State.text = "Надет" if active else ("Куплен" if owned else "%d кристаллов" % price)
	$Content/Buttons/Action.text = "Надет" if active else ("Надеть" if owned else "Купить · %d" % price)
	$Content/Buttons/Action.disabled = active or (not owned and int(account.get("crystals", 0)) < price)
