extends Label
func show_match(data: Dictionary) -> void:
    visible=data.get("phase","")=="playing"
    var elapsed:=int(data.get("elapsed",0))
    text="Раунд %d/%d • %02d:%02d • %d HP"%[int(data.get("round",0)),int(data.get("round_limit",5)),int(elapsed/60.0),elapsed%60,int(data.get("max_health",100))]
