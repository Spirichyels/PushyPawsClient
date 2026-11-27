extends PanelContainer
const CARD = preload("res://ui/Skins/SkinCard.tscn")
signal close_requested
signal buy_requested(id: String)
signal equip_requested(id: String)
@onready var cards: VBoxContainer = $Margin/Content/Body/Scroll/Cards
@onready var preview: SubViewportContainer = $Margin/Content/Body/PreviewColumn/Preview
var selected_skin := "classic"
var previous_signature := ""
var catalog := {}
func _ready() -> void:
	$Margin/Content/Header/Close.pressed.connect(func(): close_requested.emit())
func show_account(account: Dictionary, definitions: Dictionary, config: Dictionary) -> void:
	var signature := JSON.stringify([account.get("crystals"), account.get("owned_skins"), account.get("skin"), definitions])
	if previous_signature == signature:
		return
	previous_signature = signature
	catalog = definitions
	$Margin/Content/Header/Balance.text = "%d %s" % [int(account.get("crystals", 0)), config.get("currency_name", "Кристаллы")]
	for id in config.get("skin_files", definitions.keys()):
		if not definitions.has(id): continue
		var card: Node = cards.get_node_or_null(str(id))
		if not card:
			card = CARD.instantiate()
			card.name = str(id)
			cards.add_child(card)
			card.preview_requested.connect(show_preview)
			card.buy_requested.connect(func(skin): buy_requested.emit(skin))
			card.equip_requested.connect(func(skin): equip_requested.emit(skin))
		card.configure(str(id), definitions[id], account)
	show_preview(selected_skin)
func show_preview(id: String) -> void:
	if not catalog.has(id): return
	selected_skin = id
	preview.show_skin(id, Color(catalog[id]["color"]))
	$Margin/Content/Body/PreviewColumn/SelectedName.text = catalog[id]["name"]
