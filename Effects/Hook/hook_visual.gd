extends Node3D

func apply_effect(effect: Dictionary, players: Dictionary) -> void:
    var p: Array = effect["pos"]
    var pos := Vector3(p[0], p[1], p[2])
    $Tip.position = pos
    $Tip.scale=Vector3.ONE*float(effect.get("radius",.45))/.45
    var owner := str(int(effect["owner"]))
    if not players.has(owner):
        return
    var origin: Array = players[owner]["pos"]
    var start := Vector3(origin[0], origin[1], origin[2]) + Vector3.UP * 0.8
    var offset := pos - start
    $Chain.position = (start + pos) * 0.5
    $Chain.scale = Vector3(1.0, maxf(0.01, offset.length()), 1.0)
    if offset.length_squared() > 0.001:
        $Chain.quaternion = Quaternion(Vector3.UP, offset.normalized())

    var targets: Array=effect.get("targets",[])
    $Chain.visible=targets.is_empty()
    if not targets.is_empty() and players.has(str(int(targets[0]))):
        var first: Array=players[str(int(targets[0]))]["pos"]
        $Tip.position=Vector3(first[0],first[1],first[2])+Vector3.UP*.8
    for node in get_children():
        if str(node.name).begins_with("Branch"):node.visible=false
    for target in targets:
        var key: String=str(int(target))
        if not players.has(key):continue
        var name: String="Branch"+key
        var chain: Node3D=get_node_or_null(name)
        if not chain:
            chain=$Chain.duplicate();chain.name=name;add_child(chain)
        chain.visible=true
        var point: Array=players[key]["pos"]
        var end: Vector3=Vector3(point[0],point[1],point[2])+Vector3.UP*.8
        var branch: Vector3=end-start
        chain.position=(start+end)*.5
        chain.scale=Vector3(1,maxf(.01,branch.length()),1)
        if branch.length_squared()>.001:chain.quaternion=Quaternion(Vector3.UP,branch.normalized())
