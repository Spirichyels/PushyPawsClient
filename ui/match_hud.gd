extends CanvasLayer
signal ready_requested
var match_state: Dictionary={}
var local_id: int=-1
var signature:=""
@onready var rows: GridContainer=$Score/Margin/Scroll/Rows
func _ready() -> void:
    get_viewport().size_changed.connect(_layout)
    Preferences.changed.connect(_layout)
    WindowLayout.resized.connect(_layout)
    $Score.minimum_size_changed.connect(func():call_deferred("_layout"))
    _layout()
func show_connection_status(message: String) -> void:
    if Network.room_menu:Network.room_menu.set_status(message)
func show_match(state: Dictionary,id: int=-1) -> void:
    match_state=state;local_id=id
    var scores: Array=state.get("scores",[]).duplicate()
    scores.sort_custom(func(a,b):return int(a["score"])>int(b["score"]) if int(a["score"])!=int(b["score"]) else int(a["id"])<int(b["id"]))
    var display: Array=[]
    for player in scores:display.append([player["id"],player["name"],player["health"],player.get("max_health",100),player["score"],player.get("kills",0)])
    var next: String=JSON.stringify([display,id])
    if next==signature:return
    signature=next
    var cells: Array=["ИГРОК","HP","ОЧКИ","КИЛЛЫ"]
    for row in display:
        cells.append(str(row[1])+ (" • ТЫ" if int(row[0])==id else ""))
        cells.append("%s/%d"%[snappedf(float(row[2]),.1),int(row[3])])
        cells.append(str(int(row[4])));cells.append(str(int(row[5])))
    while rows.get_child_count()>cells.size():
        var node: Node=rows.get_child(-1);rows.remove_child(node);node.queue_free()
    for index in range(cells.size()):
        var label: Label
        if index>=rows.get_child_count():
            label=Label.new();label.mouse_filter=Control.MOUSE_FILTER_IGNORE
            label.add_theme_font_size_override("font_size",13)
            rows.add_child(label)
        else:label=rows.get_child(index)
        label.text=cells[index]
        label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if index%4==0 else HORIZONTAL_ALIGNMENT_RIGHT
        if index%4==0:
            label.custom_minimum_size=Vector2(140,0)
            label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
            label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
        label.modulate=Color("#89e3a1") if index>=4 and int(display[(index-4)/4][0])==id else Color("#c7ddef") if index<4 else Color.WHITE
    call_deferred("_layout")
func _process(_delta: float) -> void:
    $Score.visible=not Network.match_state.is_empty() and not match_state.get("scores",[]).is_empty() and (not Network.ability_ui or not Network.ability_ui.shop_open)
func _layout() -> void:
    if not is_node_ready():return
    var screen: Vector2=get_viewport().get_visible_rect().size
    var width: float=380 if not Preferences.touch_enabled() else 340
    var height: float=minf(rows.get_combined_minimum_size().y+24,screen.y-100 if not Preferences.touch_enabled() else minf(screen.y*.48,screen.y-410*Preferences.button_scale))
    var panel: Control=$Score
    panel.set_anchors_preset(Control.PRESET_TOP_LEFT,true)
    WindowLayout.place("PlayerRoster",panel,Vector2(screen.x-width-18,58),Vector2(width,maxf(48,height)),"right")
