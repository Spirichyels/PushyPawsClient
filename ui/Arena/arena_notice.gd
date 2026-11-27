extends Label
var active_state:=false
func show_state(snapshot: Dictionary) -> void:
	var state: Dictionary = snapshot.get("arena",{})
	active_state = snapshot.get("map", "") == "GrassLava" and snapshot.get("match",{}).get("phase","") == "playing" and state.has("total")
	visible = active_state
	if not active_state:
		text = ""
		return
	if not state.get("warning",[]).is_empty():
		text = "Секторы исчезнут через %.1f с" % float(state.get("remaining",0))
		modulate = Color("#ff9679")
	elif state.get("removed",[]).size() >= int(state.get("total",0)):
		text = "Остался центральный остров"
		modulate = Color("#a5e6ad")
	else:
		text = "Следующее обрушение: %.0f с" % float(state.get("remaining",0))
		modulate = Color("#e9efb8")
