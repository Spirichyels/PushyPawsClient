extends PanelContainer
signal close_requested
var report: Dictionary = {}
func _ready() -> void:
    $Margin/Content/Header/Close.pressed.connect(func():close_requested.emit())
func show_report(data: Dictionary) -> void:
    report=data
    var death: Dictionary=data.get("death",{})
    $Margin/Content/Summary.text="Получено за раунд: %s HP\nПричина смерти: %s • %s"%[snappedf(float(data.get("total",0)),.01),death.get("name","Окружение"),death.get("cause","Неизвестно")]
    var lines:=PackedStringArray()
    var totals: Dictionary={}
    for hit in data.get("hits",[]):
        var key: String="%s • %s"%[hit.get("name","Окружение"),hit.get("cause","")]
        totals[key]=float(totals.get(key,0))+float(hit["amount"])
    lines.append("ПО ИСТОЧНИКАМ")
    for source in totals:lines.append("%s: %s HP"%[source,snappedf(float(totals[source]),.01)])
    lines.append("\nВСЕ ПОПАДАНИЯ ПО ПОРЯДКУ")
    for hit in data.get("hits",[]):
        var time: float=float(hit.get("time",0))
        var blocked: float=float(hit.get("blocked",0))
        lines.append("%02d:%04.1f • %s • %s: −%s HP%s"%[int(time/60),fmod(time,60),hit.get("name","Окружение"),hit.get("cause",""),snappedf(float(hit["amount"]),.01)," (щит поглотил %s)"%snappedf(blocked,.01) if blocked>0 else ""])
    if data.get("hits",[]).is_empty():lines.append("Урон не зарегистрирован: возможна смерть от падения.")
    $Margin/Content/Log.text="\n".join(lines)
