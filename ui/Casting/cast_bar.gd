extends PanelContainer
@onready var bar: ProgressBar = $Content/Progress
func _process(_delta: float) -> void:
	visible=false
	if not Network.cast_presentation or not Network.can_play() or Network.ability_ui.shop_open: return
	var state: Dictionary = Network.cast_presentation.current_state()
	if state.is_empty(): return
	var phase: String = state.get("phase","")
	var elapsed:=float(state.get("elapsed",0))
	var duration:=maxf(.01,float(state.get("duration",1)))
	if phase not in ["casting","channel"] and elapsed>maxf(.5,duration): return
	visible=true
	var id: String=state.get("ability","")
	var definition: Dictionary=Network.ability_catalog.get(id,{})
	$Content/Header/Name.text=definition.get("name",id)
	$Content/Header/Time.text="%.1f с"%maxf(0,duration-elapsed)
	if definition.has("icon"): $Content/Header/Icon.texture=load("res://Art/Abilities/%s.png"%definition["icon"])
	var fraction:=clampf(elapsed/duration,0,.99)
	bar.value=100*(1.0-fraction if phase=="channel" else fraction)
	var color:=Color("#e3b85e")
	if phase=="channel": color=Color("#6ad8f0")
	if phase=="released":
		bar.value=100
		color=Color("#8ae392")
		$Content/Header/Time.text="Применено"
	elif phase in ["cancelled","interrupted","failed"]:
		bar.value=100
		color=Color("#ea7b78")
		$Content/Header/Time.text={"cancelled":"Отменено","interrupted":"Прервано","failed":"Цель недоступна"}[phase]
	var style: StyleBoxFlat=bar.get_theme_stylebox("fill").duplicate()
	style.bg_color=color
	bar.add_theme_stylebox_override("fill",style)
