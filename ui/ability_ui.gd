extends CanvasLayer

const Text = preload("res://ui/Abilities/ability_text.gd")
var account := {}
var notice_until:=0
var notice_text:=""
@onready var bar: HBoxContainer = $Root/AbilityBar
@onready var skin_menu: PanelContainer = $Root/SkinMenu
@onready var player_table: PanelContainer=$Root/PlayerTable
@onready var shop: PanelContainer = $Root/AbilityShop
@onready var targeting: Node3D = $TargetingController
@onready var wallet: Label = $Root/Wallet
@onready var feed: Label = $Root/KillFeed
@onready var hint: Label = $Root/Hint
@onready var crosshair: Control = $Root/Crosshair

# Small read-only facade for the gameplay controller and integration checks.
var shop_open: bool:
    get: return shop.visible or skin_menu.visible or player_table.visible or (is_instance_valid(Network.room_menu) and Network.room_menu.panel_open)
var panel: PanelContainer:
    get: return shop
var shop_list: VBoxContainer:
    get: return shop.cards
var slot_views: Array:
    get: return bar.get_children()
var selected_ability: String:
    get: return targeting.selected_ability
var target_point: Vector3:
    get: return targeting.target_point
var target_valid: bool:
    get: return targeting.target_valid

func _ready() -> void:
    $Root/Build.text = "PUSHY PAWS · "+Network.BUILD
    var menu: Node=$Root/ActionMenu
    $Root/ActionMenuToggle.pressed.connect(func():menu.set_hidden(false))
    menu.layout_requested.connect(func():$ResponsiveLayout._layout())
    menu.shop_requested.connect(toggle_shop)
    menu.skins_requested.connect(toggle_skins)
    menu.players_requested.connect(toggle_players)
    menu.add_bot_requested.connect(func():Network.add_bot())
    menu.remove_bot_requested.connect(func():Network.remove_bot())
    player_table.close_requested.connect(toggle_players)
    skin_menu.close_requested.connect(toggle_skins)
    skin_menu.buy_requested.connect(func(id): Network.buy_skin(id))
    skin_menu.equip_requested.connect(func(id): Network.equip_skin(id))
    shop.close_requested.connect(toggle_shop)
    shop.buy_requested.connect(func(id,branch): Network.buy_ability(id,branch))
    shop.equip_requested.connect(func(id, slot): Network.equip_ability(id, slot))
    targeting.hint_changed.connect(func(text):
        if Time.get_ticks_msec()>notice_until:hint.text=text)
    for slot in bar.get_children():
        slot.slot_selected.connect(_select_slot)

func show_snapshot(snapshot: Dictionary) -> void:
    account = {"gold": 0, "levels": {"shove": 1}, "loadout": ["shove", "", "", "", "", ""], "cooldowns": {}}
    for row in snapshot.get("match", {}).get("scores", []):
        if int(row["id"]) == Network.my_id:
            account = row
    $Root/ActionMenu.show_match(snapshot.get("match",{}), Network.my_id)
    $Root/ArenaNotice.show_state(snapshot)
    wallet.text = ("%d G" if Preferences.touch_enabled() else "%d G    Магазин [B]") % int(account.get("gold", 0))
    $Root/Build.text = "PUSHY PAWS · %s · %s" % [Network.BUILD,snapshot.get("map","GrassLava")]
    var lines := PackedStringArray()
    for item in snapshot.get("match", {}).get("killfeed", []):
        lines.append("%s  →  %s  · %s" % [item["killer"], item["victim"], item["cause"]])
    feed.text = "\n".join(lines)
    for slot in bar.get_children():
        slot.show_account(account, Network.ability_catalog)
    shop.show_account(account, Network.ability_catalog)
    skin_menu.show_account(account, Network.skin_catalog, Network.skin_config)
    player_table.show_snapshot(snapshot,Network.ability_catalog)
    $Root/RoundNotice.show_match(snapshot.get("match",{}))
    $Root/HitVulnerability.show_state(account.get("vulnerability",{}))
    $Root/LocalHealth.show_account(account,float(snapshot.get("match",{}).get("max_health",100)))
    if not Network.can_play():
        targeting.cancel()

func toggle_shop() -> void:
    player_table.hide()
    Network.cancel_cast()
    shop.visible = not shop.visible
    skin_menu.hide()
    targeting.cancel()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Preferences.touch_enabled() or shop_open or not Network.can_play() else Input.MOUSE_MODE_CAPTURED
    Network.send_input(0, 0)

func toggle_skins() -> void:
    player_table.hide()
    Network.cancel_cast()
    skin_menu.visible = not skin_menu.visible
    shop.hide()
    targeting.cancel()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Preferences.touch_enabled() or shop_open or not Network.can_play() else Input.MOUSE_MODE_CAPTURED
    Network.send_input(0, 0)

func toggle_players() -> void:
    player_table.visible=not player_table.visible
    shop.hide()
    skin_menu.hide()
    targeting.cancel()
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Preferences.touch_enabled() or shop_open or not Network.can_play() else Input.MOUSE_MODE_CAPTURED
    Network.send_input(0,0)

func _input(event: InputEvent) -> void:
    if is_instance_valid(Network.room_menu) and Network.room_menu.content.get_node("SkillBindings").listening>=0:return
    if not event is InputEventKey or not event.pressed or event.echo:return
    if event.physical_keycode==KEY_M and not shop_open:
        $Root/ActionMenu.set_hidden(not $Root/ActionMenu.hidden_by_user)
    elif event.physical_keycode==KEY_F2 and Network.can_play() and not shop_open and not Preferences.touch_enabled():
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE else Input.MOUSE_MODE_VISIBLE
        Network.send_input(0,0)
    elif event.physical_keycode==KEY_TAB:
        toggle_players()
    else:return
    get_viewport().set_input_as_handled()

func disconnected() -> void:
    player_table.hide()
    targeting.cancel()
    shop.hide()
    skin_menu.hide()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    show_snapshot({})

func _process(_delta: float) -> void:
    var watching: bool=Network.spectator and Network.spectator.active
    bar.visible=not watching and not shop_open and not Preferences.touch_enabled()
    $Root/ActionMenu.visible=not shop_open and not $Root/ActionMenu.hidden_by_user
    $Root/ActionMenuToggle.visible=not shop_open and $Root/ActionMenu.hidden_by_user
    wallet.visible=not watching and not shop_open
    $Root/LocalHealth.visible=not watching and not shop_open and not Network.match_state.is_empty()
    $Root/HitVulnerability.visible=Network.can_play() and not shop_open
    $Root/RoundNotice.visible=not shop_open and Network.match_state.get("phase","")=="playing"
    $Root/ArenaNotice.visible=not shop_open and $Root/ArenaNotice.active_state
    $Root/Build.visible=not Preferences.touch_enabled()
    crosshair.visible = Network.can_play() and not shop_open 

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.physical_keycode == KEY_B:
            toggle_shop()
        elif event.physical_keycode == KEY_P and not shop_open:
            Network.add_bot()
        elif event.physical_keycode == KEY_K:
            toggle_skins()
        elif event.keycode == KEY_ESCAPE:
            if player_table.visible:toggle_players()
            elif skin_menu.visible:toggle_skins()
            elif shop.visible:toggle_shop()
            elif not selected_ability.is_empty():targeting.cancel()
            else:Network.room_menu.toggle()
        else:
            _handle_skill_binding(event)
            return
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.pressed:
        _handle_skill_binding(event)

func _handle_skill_binding(event: InputEvent) -> void:
    if shop_open or not Network.can_play():return
    if event is InputEventMouseButton and not Preferences.touch_enabled() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        if event.button_index==MOUSE_BUTTON_RIGHT and not selected_ability.is_empty():
            Network.cancel_cast();targeting.cancel();get_viewport().set_input_as_handled();return
        if event.button_index==MOUSE_BUTTON_LEFT and not selected_ability.is_empty():
            targeting.confirm();get_viewport().set_input_as_handled();return
    if event is InputEventMouseButton and (Preferences.touch_enabled() or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED):return
    for index in range(6):
        if Preferences.slot_matches(index,event):
            _select_slot(index,event.alt_pressed if event is InputEventKey else false)
            get_viewport().set_input_as_handled();return

func _select_slot(index: int,alternate: bool=false) -> void:
    targeting.select_slot(index,alternate)

func show_notice(text: String) -> void:
    notice_text=text;notice_until=Time.get_ticks_msec()+2800
    hint.text=text
