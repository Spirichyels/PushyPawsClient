extends Panel
signal shop_requested
signal skins_requested
signal players_requested
signal add_bot_requested
signal remove_bot_requested
signal layout_requested
var hidden_by_user:=false
var compact:=false
@onready var actions: VBoxContainer=$Actions
func _ready() -> void:
    hidden_by_user=bool(Preferences.config.get_value("windows","action_menu_hidden",false))
    compact=bool(Preferences.config.get_value("windows","action_menu_compact",false))
    $Header/Hide.pressed.connect(func():set_hidden(true))
    $Header/Collapse.pressed.connect(func():set_compact(not compact))
    $Actions/Shop.pressed.connect(func():shop_requested.emit())
    $Actions/Skins.pressed.connect(func():skins_requested.emit())
    $Actions/Players.pressed.connect(func():players_requested.emit())
    $Actions/Bots.add_requested.connect(func():add_bot_requested.emit())
    $Actions/Bots.remove_requested.connect(func():remove_bot_requested.emit())
    resized.connect(_layout_content)
    _layout_content()
func set_hidden(value: bool) -> void:
    hidden_by_user=value
    Preferences.config.set_value("windows","action_menu_hidden",value)
    Preferences.config.save("user://client_settings.cfg")
    layout_requested.emit()
func set_compact(value: bool) -> void:
    compact=value
    Preferences.config.set_value("windows","action_menu_compact",value)
    Preferences.config.save("user://client_settings.cfg")
    layout_requested.emit()
func show_match(state: Dictionary,local_id: int) -> void:
    $Actions/Bots.show_match(state,local_id)
func _layout_content() -> void:
    if not is_node_ready():return
    $Header.position=Vector2(8,4)
    $Header.size=Vector2(size.x-16,26)
    $Header/Collapse.text="+" if compact else "−"
    actions.visible=not compact
    set_meta("resize_enabled",not compact)
    var available:=Vector2(maxf(1,size.x-16),maxf(1,size.y-44))
    var original:=Vector2(272,maxf(190,actions.get_combined_minimum_size().y))
    var factor: float=minf(available.x/original.x,available.y/original.y)
    actions.size=Vector2(available.x/factor,original.y)
    actions.scale=Vector2.ONE*factor
    actions.position=Vector2(8,36)
