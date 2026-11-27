extends Node3D
func apply_effect(e: Dictionary, _players: Dictionary) -> void:
	var points: Array = e.get("points",[e.get("from",[0,0,0]),e.get("pos",[0,0,0])])
	for i in range(get_child_count()):
		var segment: Node3D = get_child(i)
		segment.visible = i+1 < points.size()
		if not segment.visible: continue
		var a: Array = points[i]
		var b: Array = points[i+1]
		var start := Vector3(a[0],a[1],a[2])
		var finish := Vector3(b[0],b[1],b[2])
		var offset := finish-start
		segment.position = (start+finish)*0.5
		segment.scale = Vector3(1,maxf(0.01,offset.length()),1)
		if offset.length_squared()>0.001: segment.quaternion = Quaternion(Vector3.UP,offset.normalized())
