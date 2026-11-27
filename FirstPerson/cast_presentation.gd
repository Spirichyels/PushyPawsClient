extends Node
var state := {}
var age_since_packet := 0.0
func receive(snapshot: Dictionary, id: int) -> void:
	state={}
	for player in snapshot.get("match",{}).get("scores",[]):
		if int(player["id"])==id:
			state=player.get("casting",{}).duplicate(true)
			break
	age_since_packet=0.0
func _process(delta: float) -> void:
	age_since_packet+=delta
func current_state() -> Dictionary:
	if state.is_empty(): return {}
	var result := state.duplicate(true)
	result["elapsed"]=float(result.get("elapsed",0))+age_since_packet
	return result
