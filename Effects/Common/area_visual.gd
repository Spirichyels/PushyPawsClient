extends Node3D
@export_enum("projectile","pulse","zone","trail","heal","mine","wave") var mode := "pulse"
func apply_effect(e: Dictionary, _players: Dictionary) -> void:
    var p: Array = e.get("pos",[0,0,0])
    position = Vector3(p[0],p[1],p[2])
    if e.has("normal") and mode not in ["projectile","trail"]:
        var n: Array=e["normal"]
        basis=Basis(Quaternion(Vector3.UP,Vector3(n[0],n[1],n[2]).normalized()))
    var age := float(e.get("age",0.0))
    var radius := float(e.get("radius",1.0))
    $Ring.position.y = 0.07
    $Core.position.y = 0.0 if mode in ["projectile","wave"] else 0.45
    $Ring.visible = mode not in ["projectile"] or (mode=="projectile" and e.get("impacted",false))
    $Ring.scale = Vector3.ONE * radius
    if mode == "projectile":
        $Core.scale = Vector3.ONE * (radius*2.0 if e.get("impacted",false) else 0.7)
        $Core.rotation.y = age * 9
    elif mode == "pulse":
        $Ring.scale = Vector3.ONE * radius * clampf(age/0.4,0.05,1.0)
        $Core.scale = Vector3(radius*0.2,0.15,radius*0.2)
    elif mode == "zone":
        $Ring.rotation.y = age
        $Core.scale = Vector3(0.6+sin(age*5)*0.1,0.25,0.6+sin(age*5)*0.1)
    elif mode == "heal":
        $Ring.position.y = 0.1 + fmod(age,1.0)*1.4
        $Core.scale = Vector3(0.2,0.5,0.2)
    elif mode == "mine":
        $Ring.visible = e.get("armed",false)
        $Ring.scale = Vector3.ONE * (radius if e.get("exploded",false) else 0.65)
        var size := float(e.get("body_size",1))
        $Core.position.y = .15*size
        $Core.scale = Vector3.ONE * (radius*2.0 if e.get("exploded",false) else .3*size)
    elif mode == "wave":
        $Core.scale = Vector3(float(e.get("width",2.5)),0.3,0.3)
        var d: Array = e.get("direction",[0,0,1])
        basis=Basis(Quaternion(Vector3.BACK,Vector3(d[0],d[1],d[2]).normalized()))
        $Ring.hide()
    else:
        $Core.scale = Vector3(0.3,0.6,0.3)
