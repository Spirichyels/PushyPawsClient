extends Control
var current_hp:=0.0
var maximum_hp:=100.0
func show_account(account: Dictionary,maximum: float=100.0) -> void:
    maximum_hp=maxf(1,float(account.get("max_health",maximum)))
    current_hp=clampf(float(account.get("health",0)),0,maximum_hp)
    $Bar.max_value=maximum_hp;$Bar.value=current_hp
    $Text.text="HP  %s / %d"%[snappedf(current_hp,.1),int(maximum_hp)]
    var fill: StyleBoxFlat=$Bar.get_theme_stylebox("fill")
    fill.bg_color=Color("#54cf83") if current_hp/maximum_hp>.5 else Color("#e7bd52") if current_hp/maximum_hp>.25 else Color("#ed635f")
