extends PanelContainer
const CARD=preload("res://ui/Shop/AbilityCard.tscn")
signal close_requested
signal buy_requested(id: String, branch: String)
signal equip_requested(id: String, slot: int)
@onready var cards: VBoxContainer=$Margin/Content/Scroll/Cards
@onready var loadout_panel: VBoxContainer=$Margin/Content/LoadoutPanel
var previous_signature:=""
var account:={}
var catalog:={}
func _ready() -> void:
	$Margin/Content/Header/Close.pressed.connect(func(): close_requested.emit())
	loadout_panel.slot_selected.connect(func(_slot): _refresh())
	$Margin/Content/Filter.toggled.connect(func(_value): _filter())
func show_account(data: Dictionary, definitions: Dictionary) -> void:
	var signature:=JSON.stringify([data.get("gold"),data.get("levels"),data.get("upgrades"),data.get("loadout"),definitions])
	if signature==previous_signature:return
	previous_signature=signature
	account=data
	catalog=definitions
	_refresh()
func _refresh() -> void:
	$Margin/Content/Header/Gold.text="%d G"%int(account.get("gold",0))
	loadout_panel.show_account(account,catalog)
	var economy: Dictionary=Network.game_config.get("economy",{})
	$Margin/Content/EconomyHint.text="Каждому +%d G за раунд • За убийства бонуса нет • Доход у всех одинаковый."%int(economy.get("round_gold",2400))
	for child in cards.get_children():
		if not catalog.has(str(child.name)):
			cards.remove_child(child)
			child.queue_free()
	var index:=0
	for id in Network.game_config.get("ability_files",catalog.keys()):
		if not catalog.has(id):continue
		var card: Node=cards.get_node_or_null(str(id))
		if not card:
			card=CARD.instantiate()
			card.name=str(id)
			cards.add_child(card)
			card.buy_requested.connect(func(ability,branch):buy_requested.emit(ability,branch))
			card.equip_requested.connect(func(ability,slot):equip_requested.emit(ability,slot))
		cards.move_child(card,index)
		index+=1
		card.configure(str(id),catalog[id],account,loadout_panel.selected_slot)
	_filter()
func _filter() -> void:
	for card in cards.get_children():
		card.visible=not $Margin/Content/Filter.button_pressed or int(account.get("levels",{}).get(str(card.name),0))>0
