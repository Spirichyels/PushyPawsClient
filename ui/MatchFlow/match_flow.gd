extends CanvasLayer

var state: Dictionary = {}
var report: Dictionary = {}
var current_round := -1
var previous_phase := ""
var was_dead := false
var delay_remaining := -1.0
var pending_death := false
var pending_results := false
var report_available := false
var menu_shown := false
var freeze_remaining := -1.0
var last_round_limit := -1
@onready var header: PanelContainer = $Root/Intermission
@onready var buttons: FlowContainer = $Root/Intermission/Content/Actions
@onready var recap: PanelContainer = $Root/DeathRecap

func _ready() -> void:
    get_viewport().size_changed.connect(_layout)
    WindowLayout.resized.connect(_layout)
    header.minimum_size_changed.connect(func():call_deferred("_layout"))
    buttons.get_node("Ready").pressed.connect(func():Network.send_ready(true))
    buttons.get_node("Shop").pressed.connect(func():Network.ability_ui.toggle_shop())
    buttons.get_node("Report").pressed.connect(func():recap.visible=not recap.visible)
    buttons.get_node("Restart").pressed.connect(func():Network.new_match(int(buttons.get_node("Rounds").value)))
    buttons.get_node("ApplyRounds").pressed.connect(func():Network.configure_room(str(Network.latest_snapshot.get("map","GrassLava")),int(buttons.get_node("Rounds").value)))
    recap.close_requested.connect(func():recap.hide())
    buttons.get_node("Watch").pressed.connect(_watch)
    $RestartOverlay/RestartAlways.pressed.connect(func():Network.new_match(int(state.get("round_limit",5))))
    call_deferred("_layout")

func freeze_camera(camera: Camera3D) -> void:
    if not is_instance_valid(camera):return
    $DeathCamera.global_transform=camera.global_transform
    $DeathCamera.fov=camera.fov
    $DeathCamera.make_current()
    freeze_remaining=float(state.get("death_menu_delay",2))

func reset() -> void:
    state.clear();report.clear();previous_phase="";current_round=-1
    was_dead=false;pending_death=false;pending_results=false;menu_shown=false
    delay_remaining=-1;freeze_remaining=-1;report_available=false;last_round_limit=-1
    header.hide();recap.hide();$Root/Countdown.hide();$Root/Announcement.hide();$RestartOverlay/RestartAlways.hide()

func show_snapshot(snapshot: Dictionary) -> void:
    state=snapshot.get("match",{})
    var phase: String=str(state.get("phase",""))
    var number: int=int(state.get("round",0))
    if number!=current_round or phase=="waiting":
        if number!=current_round or previous_phase!="waiting":
            was_dead=false;pending_death=false;pending_results=false;menu_shown=false
            report_available=false;delay_remaining=-1;recap.hide();header.hide()
        current_round=number
    report=snapshot.get("death_report",{})
    var dead: bool=bool(report.get("dead",false))
    if phase!=previous_phase:
        if phase in ["countdown","playing"]:
            Network.room_menu._open(false)
            if phase=="countdown" or previous_phase=="countdown":
                _close_panels();menu_shown=false;header.hide();recap.hide();freeze_remaining=-1
        elif phase=="results":
            Network.room_menu._open(false)
            pending_results=true
            if not menu_shown and delay_remaining<0:delay_remaining=float(state.get("death_menu_delay",2))
        previous_phase=phase
    if dead and not was_dead:
        was_dead=true;pending_death=true
        delay_remaining=float(state.get("death_menu_delay",2))
        Network.room_menu._open(false)
        _close_panels()
    $Root/Countdown.visible=phase=="countdown"
    $Root/Countdown.text="%d\nПриготовься!"%maxi(1,ceili(float(state.get("countdown",3))))
    $Root/Announcement.visible=delay_remaining>0 and (pending_death or pending_results)
    $Root/Announcement.text="ТЫ ПОГИБ\nМагазин и отчёт об уроне через пару секунд" if pending_death else "РАУНД ЗАВЕРШЁН\n"+_winner_title()
    if menu_shown or phase=="results":_header()
    if report_available:recap.show_report(report)
    _layout()

func _winner_title() -> String:
    if state.get("match_over",false):
        var names:=PackedStringArray()
        for row in state.get("match_winners",[]):names.append(str(row["name"]))
        return "Победитель матча: "+", ".join(names) if not names.is_empty() else "Матч завершён — ничья"
    var winner: String=str(state.get("winner",""))
    return "Победитель раунда: "+winner if not winner.is_empty() else "Раунд завершён — ничья"

func _header() -> void:
    var phase: String=str(state.get("phase",""))
    header.visible=phase=="results" or (menu_shown and was_dead and Network.ability_ui.shop_open)
    $Root/Intermission/Content/Title.text=_winner_title() if phase=="results" else "Ты выбыл • раунд продолжается"
    var info: String="Раунд %d / %d"%[int(state.get("round",0)),int(state.get("round_limit",5))]
    for row in (state.get("results",[]) if phase=="results" else []):
        if int(row["id"])==Network.my_id:info+=" • Убийств: %d • За раунд: +%d очков • Всего: %d"%[int(row["kills"]),int(row["points"]),int(row["score"])]
    $Root/Intermission/Content/Info.text=info
    var host: bool=int(state.get("host_id",-1))==Network.my_id
    var over: bool=state.get("match_over",false)
    var ready:=false
    for row in state.get("scores",[]):
        if int(row["id"])==Network.my_id:ready=bool(row.get("ready",false))
    buttons.get_node("Ready").visible=phase=="results" and not over
    buttons.get_node("Ready").disabled=ready or not bool(state.get("can_ready",false))
    buttons.get_node("Ready").text="Ждём остальных…" if ready else "Готов"
    buttons.get_node("Restart").visible=host
    buttons.get_node("Watch").visible=phase=="playing" and was_dead
    buttons.get_node("Report").visible=report_available
    for key in ["RoundsLabel","Rounds","ApplyRounds"]:buttons.get_node(key).visible=phase=="results" and host
    var limit: int=int(state.get("round_limit",5))
    if limit!=last_round_limit:buttons.get_node("Rounds").value=limit;last_round_limit=limit

func _close_panels() -> void:
    Network.ability_ui.shop.hide();Network.ability_ui.skin_menu.hide();Network.ability_ui.player_table.hide()
    Network.ability_ui.targeting.cancel()

func _process(delta: float) -> void:
    if freeze_remaining>=0:
        freeze_remaining-=delta
        if freeze_remaining<0 and not Network.can_play():
            get_tree().current_scene.get_node("OverviewCamera").make_current()
    if delay_remaining>=0:
        delay_remaining-=delta
        if delay_remaining<=0:
            delay_remaining=-1
            menu_shown=true
            Network.room_menu._open(false)
            _close_panels()
            Network.ability_ui.shop.show()
            Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
            if pending_death:
                report_available=true;recap.show_report(report);recap.show()
            pending_death=false;pending_results=false
            $Root/Announcement.hide()
            _header();_layout()
    if Network.ability_ui and Network.room_menu:
        header.visible=(state.get("phase","")=="results" or (menu_shown and was_dead and Network.ability_ui.shop_open)) and not Network.room_menu.panel_open
        recap.visible=recap.visible and not Network.room_menu.panel_open

func _layout() -> void:
    if not is_node_ready():return
    var size: Vector2=get_viewport().get_visible_rect().size
    $Root.position=Vector2.ZERO;$Root.size=size
    WindowLayout.place("Intermission",header,Vector2(18,8),Vector2(800,90),"left")
    $RestartOverlay/RestartAlways.position=Vector2(size.x-276,8)
    $RestartOverlay/RestartAlways.visible=not state.is_empty() and int(state.get("host_id",-1))==Network.my_id
    $Root/Countdown.position=Vector2(size.x*.5-250,size.y*.5-150);$Root/Countdown.size=Vector2(500,220)
    $Root/Announcement.position=Vector2(size.x*.5-440,size.y*.5-80);$Root/Announcement.size=Vector2(880,130)
    var recap_top: float=maxf(120,header.get_global_rect().end.y+20) if header.visible else 120
    WindowLayout.place("DeathRecap",recap,Vector2(0,recap_top),Vector2(450,maxf(280,size.y-recap_top-24)),"right")
    if Network.ability_ui:Network.ability_ui.get_node("ResponsiveLayout")._layout()

func _input(event: InputEvent) -> void:
    if recap.visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
        recap.hide();get_viewport().set_input_as_handled()

func _watch() -> void:
    _close_panels();recap.hide();Network.room_menu._open(false);header.hide()
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
