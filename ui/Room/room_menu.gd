extends CanvasLayer
const Catalog = preload("res://Shared/catalog.gd")
const Editor = preload("res://MapEditor/MapEditor.tscn")
const MAP_NAMES = ["Test Arena","GrassLava","Twin Towers","Labyrinth"]
var map_ids: Array = []
var map_entries: Array = []
var editor_button: Button
var editor: CanvasLayer
const SIZES=[Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]
@onready var content: VBoxContainer=$Root/Panel/Margin/Scroll/Content
@onready var host: Node=$LocalServer
var previous_phase:=""
var lobby_ids: Array=[]
var kick_ids: Array[int]=[]
var kick_signature:=""
var panel_open: bool:
    get:return $Root.visible
func _ready() -> void:
    content.get_node("Title").text = "PUSHY PAWS  •  %s" % ProjectSettings.get_setting("application/config/version")
    get_viewport().size_changed.connect(_layout)
    WindowLayout.resized.connect(_layout)
    $Toggle.pressed.connect(toggle)
    content.get_node("Moderation/Kick").pressed.connect(func():
        var index: int=content.get_node("Moderation/Players").selected
        if index>=0 and index<kick_ids.size():Network.kick_player(kick_ids[index]))
    content.get_node("Connection/Connect").pressed.connect(_connect)
    content.get_node("Connection/Host").pressed.connect(_host)
    content.get_node("Identity/Save").pressed.connect(func():Network.rename_player(content.get_node("Identity/Name").text))
    content.get_node("Identity/Name").text_submitted.connect(func(value):Network.rename_player(value))
    content.get_node("Identity/Controls").item_selected.connect(func(index):Preferences.set_touch(index-1))
    content.get_node("Match/Apply").pressed.connect(func():Network.configure_room(map_ids[content.get_node("Match/Map").selected],int(content.get_node("Match/Rounds").value)))
    content.get_node("Match/Map").item_selected.connect(func(_index):_map_description())
    content.get_node("Actions/Ready").pressed.connect(func():Network.send_ready())
    content.get_node("Actions/AddBot").pressed.connect(func():Network.add_bot())
    content.get_node("Actions/RemoveBot").pressed.connect(func():Network.remove_bot())
    content.get_node("Actions/NewMatch").pressed.connect(func():Network.new_match(int(content.get_node("Match/Rounds").value)))
    content.get_node("Actions/Return").pressed.connect(func():_open(false))
    content.get_node("Actions/Disconnect").pressed.connect(func():Network.disconnect_room())
    content.get_node("Settings/Sensitivity").value_changed.connect(func(value):Preferences.sensitivity=value;Preferences.save())
    content.get_node("Settings/ButtonScale").value_changed.connect(func(value):Preferences.button_scale=value;Preferences.save())
    content.get_node("Settings/Quality").item_selected.connect(_quality)
    content.get_node("Display/Resolution").item_selected.connect(func(index):get_window().size=SIZES[index])
    content.get_node("Display/Fullscreen").toggled.connect(func(on):get_window().mode=Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED)
    content.get_node("Steam/Public").pressed.connect(func():_steam_host(true))
    content.get_node("Steam/Private").pressed.connect(func():_steam_host(false))
    content.get_node("Steam/Browse").pressed.connect(func():Network.steam_rooms.browse())
    content.get_node("Steam/Join").pressed.connect(func():
        var index: int=content.get_node("Steam/Lobbies").selected
        if index>=0 and index<lobby_ids.size():Network.steam_rooms.join(int(lobby_ids[index])))
    content.get_node("Steam/Invite").pressed.connect(func():Network.steam_rooms.invite())
    content.get_node("Settings/ResetWindows").pressed.connect(func():WindowLayout.reset_all())
    editor_button = Button.new()
    editor_button.text = "Редактор карт"
    editor_button.visible = not OS.has_feature("web") and not OS.has_feature("android") and not OS.has_feature("ios")
    content.add_child(editor_button)
    content.move_child(editor_button,content.get_node("MapDescription").get_index()+1)
    editor_button.pressed.connect(_edit_map)
    call_deferred("_layout")
func initialize() -> void:
    content.get_node("Connection/Address").text=Preferences.address
    content.get_node("Connection/Port").value=Preferences.port
    content.get_node("Identity/Name").text=Network.player_name
    var modes: OptionButton=content.get_node("Identity/Controls")
    for text in ["Автоматически","Клавиатура / мышь","Сенсорный интерфейс"]:modes.add_item(text)
    modes.select(Preferences.touch_mode+1)
    var maps: OptionButton=content.get_node("Match/Map")
    _set_maps(Catalog.authored_maps())
    maps.select(1)
    var quality: OptionButton=content.get_node("Settings/Quality")
    quality.add_item("Быстро");quality.add_item("Красиво");quality.select(Preferences.quality)
    content.get_node("Settings/Sensitivity").value=Preferences.sensitivity
    content.get_node("Settings/ButtonScale").value=Preferences.button_scale
    var resolution: OptionButton=content.get_node("Display/Resolution")
    for size in SIZES:resolution.add_item("%d × %d"%[size.x,size.y])
    content.get_node("Display").visible=not OS.has_feature("android") and not OS.has_feature("web")
    content.get_node("Connection/Host").disabled=OS.has_feature("android") or OS.has_feature("web")
    if OS.has_feature("web"):
        content.get_node("Steam").hide()
        content.get_node("SteamStatus").hide()
        if Preferences.address=="127.0.0.1":content.get_node("Connection/Address").text=Network.Address.browser_endpoint()
        content.get_node("Connection/Host").tooltip_text="В браузере подключайся к отдельному серверу на ПК или хостинге."
    var addresses:=PackedStringArray()
    for ip in ([] if OS.has_feature("web") else IP.get_local_addresses()):
        if "." in ip and not ip.begins_with("127."):addresses.append(ip)
    content.get_node("Addresses").text="Адреса этого компьютера: "+", ".join(addresses)
    _map_description();_layout()
func _layout() -> void:
    if not is_node_ready():return
    var size: Vector2=get_viewport().get_visible_rect().size
    $Root.set_anchors_preset(Control.PRESET_TOP_LEFT,true)
    $Root.position=Vector2.ZERO;$Root.size=size
    var panel: Control=$Root/Panel
    WindowLayout.place("Room",panel,Vector2(16,54),Vector2(minf(1160,size.x-32),maxf(260,size.y-72)))
    $Toggle.position=Vector2(size.x-166,8)
func _open(value: bool) -> void:
    $Root.visible=value
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if value or Preferences.touch_enabled() or not Network.can_play() else Input.MOUSE_MODE_CAPTURED
    if Network.touch_controls:Network.touch_controls.reset_input()
    Network.send_input(0,0)
func toggle() -> void:
    if Network.ability_ui:
        Network.ability_ui.targeting.cancel();Network.cancel_cast()
    _open(not panel_open)
func show_launcher() -> void:
    _set_maps(Catalog.authored_maps())
    editor_button.disabled=false
    previous_phase=""
    _open(true)
    content.get_node("Players").text=""
    content.get_node("ResultTitle").text=""
    content.get_node("Results").text=""
    content.get_node("Actions/Ready").disabled=true
    content.get_node("Match/Apply").disabled=true
    content.get_node("Actions/NewMatch").visible=false
    content.get_node("Actions/Return").visible=false
    set_status("Создай комнату или подключись по IP и порту.")
func set_status(text: String) -> void:content.get_node("Status").text=text
func _valid_address() -> bool:
    var resolved: Dictionary=Network.Address.resolve(content.get_node("Connection/Address").text,int(content.get_node("Connection/Port").value),Network.Address.secure_browser())
    if resolved.has("error"):set_status(resolved["error"]);return false
    return true
func _connect() -> void:
    if not _valid_address():return
    Network.connect_address(content.get_node("Connection/Address").text.strip_edges(),int(content.get_node("Connection/Port").value))
func _host() -> void:
    var port: int=int(content.get_node("Connection/Port").value)
    var map_id: String=map_ids[content.get_node("Match/Map").selected]
    content.get_node("Connection/Host").disabled=true
    set_status("Запускаю сервер…")
    var started: bool=await host.start(port,map_id,int(content.get_node("Match/Rounds").value))
    content.get_node("Connection/Host").disabled=false
    if started:
        Network.connect_address("127.0.0.1",port,host.token)
func _steam_host(public: bool) -> void:
    if Network.steam_rooms.initialize():
        await _host()
        if host.process_id>0:Network.steam_rooms.create(public)
func show_lobbies(ids: Array,names: Array) -> void:
    lobby_ids=ids
    var list: OptionButton=content.get_node("Steam/Lobbies");list.clear()
    for name in names:list.add_item(str(name))
func _map_description() -> void:
    var index: int=content.get_node("Match/Map").selected
    if index >= MAP_NAMES.size():
        content.get_node("MapDescription").text="Пользовательская карта. Геометрию, текстуры и правила выдаёт сервер."
        return
    content.get_node("MapDescription").text=["TestArena: классическая арена, побеждает последний живой.","GrassLava: трава исчезает секторами; лава ранит и затрудняет выход.","Twin Towers: каждый раунд меняются порядок модулей, маршрут и место флага. Побеждает взявший флаг или последний живой.","Labyrinth: большой лабиринт с ямами, шипами, лавой и разрушаемыми стенами. Последний живой побеждает."][clampi(index,0,3)]
func _quality(index: int) -> void:
    Preferences.quality=index;Preferences.save()
    var scene: Node=get_tree().current_scene
    if scene and scene.has_node("Light/DirectionalLight3D"):scene.get_node("Light/DirectionalLight3D").shadow_enabled=index>0
func show_snapshot(snapshot: Dictionary) -> void:
    var state: Dictionary=snapshot.get("match",{})
    var phase: String=str(state.get("phase","waiting"))
    _set_maps(state.get("custom_maps",[]))
    editor_button.disabled=true
    if phase!=previous_phase:
        _open(phase=="waiting")
        previous_phase=phase
    var is_host: bool=int(state.get("host_id",-1))==Network.my_id
    _moderation(state,is_host)
    var over: bool=state.get("match_over",false)
    content.get_node("Match/Apply").disabled=not is_host or phase not in ["waiting","results"]
    content.get_node("Match/Map").disabled=int(state.get("round",0))>0
    content.get_node("Actions/NewMatch").visible=is_host
    content.get_node("Actions/Return").visible=phase=="playing"
    content.get_node("Actions/Ready").disabled=phase not in ["waiting","results"] or over or not bool(state.get("can_ready",true))
    content.get_node("Actions/Ready").text="Следующий раунд" if phase=="results" else "Готов"
    var lines:=PackedStringArray()
    for row in state.get("scores",[]):
        lines.append("%s%s  •  %s  •  %s/%s HP  •  %d очк.  •  %d убийств  •  %d побед"%[row["name"]," [хост]" if int(row["id"])==int(state.get("host_id",-1)) else "","Готов" if row.get("ready",false) else ("Выбыл" if row.get("eliminated",false) else "В комнате"),snappedf(float(row["health"]),.1),row.get("max_health",100),int(row["score"]),int(row.get("kills",0)),int(row.get("wins",0))])
        if int(row["id"])==Network.my_id and row.get("ready",false):content.get_node("Actions/Ready").disabled=true
    content.get_node("Players").text="\n".join(lines)
    set_status("%s • %s / сервер %s • Раунд %d / %d • %d мс • Максимум %d HP"%[snapshot.get("map",""),Network.BUILD,Network.server_build,int(state.get("round",0)),int(state.get("round_limit",5)),Network.ping_ms,int(state.get("max_health",100))])
    var results:=PackedStringArray()
    for row in state.get("results",[]):results.append("%s: %d убийств, +%d за победу, +%d очков за раунд → всего %d"%[row["name"],int(row["kills"]),int(row["bonus"]),int(row["points"]),int(row["score"])])
    content.get_node("Results").text="\n".join(results)
    var title: String=""
    if phase=="results":title="Победитель раунда: "+str(state.get("winner","Ничья"))+ (" • Флаг!" if state.get("reason")=="flag" else "")
    if over:
        var names:=PackedStringArray()
        for winner in state.get("match_winners",[]):names.append(str(winner["name"]))
        title="ИТОГ МАТЧА • "+("Победитель: " if names.size()==1 else "Общая победа: ")+", ".join(names)
    content.get_node("ResultTitle").text=title
    if not is_host or content.get_node("Match/Map").disabled:
        var index: int=map_ids.find(str(snapshot.get("map","GrassLava")))
        content.get_node("Match/Map").select(maxi(0,index))
        _map_description()
        if not is_host:content.get_node("Match/Rounds").value=int(state.get("round_limit",5))
func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_F11:
            var full: bool=get_window().mode==Window.MODE_FULLSCREEN
            get_window().mode=Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN

func _moderation(state: Dictionary,is_host: bool) -> void:
    var options: Array=[]
    for row in state.get("scores",[]):
        if int(row["id"])!=Network.my_id:options.append([int(row["id"]),str(row["name"])])
    content.get_node("Moderation").visible=is_host and not options.is_empty()
    var signature: String=JSON.stringify(options)
    if signature==kick_signature:return
    kick_signature=signature
    var select: OptionButton=content.get_node("Moderation/Players")
    var previous: int=kick_ids[select.selected] if select.selected>=0 and select.selected<kick_ids.size() else -1
    select.clear();kick_ids.clear()
    for item in options:
        select.add_item(item[1]);kick_ids.append(item[0])
    if previous in kick_ids:select.select(kick_ids.find(previous))

func _set_maps(custom: Array) -> void:
    if custom == map_entries and not map_ids.is_empty():
        return
    var picker: OptionButton = content.get_node("Match/Map")
    var previous: String = map_ids[picker.selected] if picker.selected >= 0 and picker.selected < map_ids.size() else "GrassLava"
    map_entries = custom.duplicate(true)
    map_ids = Catalog.BUILTIN_MAPS.duplicate()
    picker.clear()
    for title in MAP_NAMES:
        picker.add_item(title)
    for item in custom:
        map_ids.append(item["id"])
        picker.add_item(item["name"])
    var index := map_ids.find(previous)
    picker.select(index if index >= 0 else 1)
    _map_description()

func _edit_map() -> void:
    if Network.connection_enabled or host.starting or is_instance_valid(editor):
        return
    editor = Editor.instantiate()
    var layers: Array[CanvasLayer] = []
    for node in get_parent().get_children():
        if node is CanvasLayer and node.visible:
            node.hide()
            layers.append(node)
    editor.closed.connect(func():
        for node in layers:
            node.show()
        _set_maps(Catalog.authored_maps()))
    get_parent().add_child(editor)
