extends PanelContainer
const ROW=preload("res://ui/Scoreboard/PlayerRow.tscn")
signal close_requested
var snapshot:={}
var catalog:={}
var previous_signature:=""
@onready var rows: VBoxContainer=$Content/Scroll/Rows
func _ready() -> void:
    $Content/Header/Close.pressed.connect(func():close_requested.emit())
    visibility_changed.connect(func():
        if visible:_refresh())
func show_snapshot(data: Dictionary,definitions: Dictionary) -> void:
    snapshot=data
    catalog=definitions
    if visible:_refresh()
func _refresh() -> void:
    var players: Array=snapshot.get("match",{}).get("scores",[])
    var display:=[]
    for player in players:
        var row:={}
        for key in ["id","name","bot","health","max_health","kills","wins","score","gold","crystals","levels","upgrades","loadout","eliminated","spectating","vulnerability"]:row[key]=player.get(key)
        display.append(row)
    var signature:=JSON.stringify([display,Network.my_id,Network.match_state.get("host_id",-1)])
    if signature==previous_signature:return
    previous_signature=signature
    $Content/Header/Title.text="ИГРОКИ • %d"%players.size()
    var ids:=[]
    for player in players:
        var id:=str(int(player["id"]))
        ids.append(id)
        var row: Node=rows.get_node_or_null(id)
        if not row:
            row=ROW.instantiate()
            row.name=id
            rows.add_child(row)
        row.configure(player,catalog,Network.my_id)
        rows.move_child(row,ids.size()-1)
    for row in rows.get_children():
        if str(row.name) not in ids:
            rows.remove_child(row)
            row.queue_free()
    $Content/Empty.visible=players.is_empty()
