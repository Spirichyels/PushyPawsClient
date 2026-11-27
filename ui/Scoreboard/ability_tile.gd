extends PanelContainer
const Text=preload("res://ui/Abilities/ability_text.gd")
const Upgrades=preload("res://Shared/ability_upgrades.gd")
func configure(id: String,definition: Dictionary,player: Dictionary) -> void:
	var level:=int(player.get("levels",{}).get(id,0))
	var slot: int=player.get("loadout",[]).find(id)
	$Content/Icon.texture=load("res://Art/Abilities/%s.png"%definition["icon"])
	$Content/Icon.modulate=Color(definition["color"])
	$Content/Level.text="Ур. %d"%level if level>0 else "—"
	$Content/Slot.text=Text.slot_label(slot) if slot>=0 else ("Запас" if level>0 else "")
	modulate=Color.WHITE if level>0 else Color(1,1,1,.28)
	var style: StyleBoxFlat=get_theme_stylebox("panel").duplicate()
	style.border_color=Color("#79d9f0") if slot>=0 else Color("#465569")
	add_theme_stylebox_override("panel",style)
	tooltip_text="%s • %s\n%s"%[definition["name"],"уровень %d/10"%level if level>0 else "не изучено",definition["description"]]
	if level>0:
		var points: Dictionary=player.get("upgrades",{}).get(id,{})
		tooltip_text+="\n"+Text.display_stats(definition,Upgrades.build(definition,level,points))
		for branch in definition.get("upgrade_branches",[]):tooltip_text+="\n%s: %d очк."%[branch["name"],int(points.get(branch["id"],0))]
