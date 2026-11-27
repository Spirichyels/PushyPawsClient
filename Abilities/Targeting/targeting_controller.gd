extends Node3D
const Catalog=preload("res://Shared/catalog.gd")
signal hint_changed(text: String)
var selected_ability:=""
var target_point:=Vector3.ZERO
var target_valid:=false
var unit_targeting:=false
var unit_target_id:=-1
var reason:=""
@onready var hook_aim: Node3D=$HookAim
@onready var ring: MeshInstance3D=$TargetRing
func select_slot(index: int,alternate: bool=false) -> void:
    var ui: Node=Network.ability_ui
    if ui.shop_open or not Network.can_play() or ui.account.is_empty():return
    if ui.account.get("casting",{}).get("phase","") in ["casting","channel"]:ui.show_notice("Сначала заверши или отмени текущий каст");return
    var id: String=str(ui.account["loadout"][index])
    if id.is_empty():return
    var cooldown: float=float(ui.account.get("cooldowns",{}).get(id,0))
    if cooldown>0:ui.show_notice("Перезарядка: %.1f с"%cooldown);return
    if index==0:
        cancel();Network.send_attack(deg_to_rad(Network.local_player.camera_yaw),deg_to_rad(Network.local_player.camera_pitch));return
    if selected_ability==id:cancel();return
    cancel()
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Preferences.touch_enabled() else Input.MOUSE_MODE_CAPTURED
    var definition: Dictionary=Network.ability_catalog[id]
    unit_targeting=(alternate and definition.get("unit_targeting",false)) or definition.get("targeting")=="unit"
    if definition["targeting"]=="self" and not unit_targeting:Network.send_cast(id,Vector3.ZERO);return
    if definition.get("cast_input",{}).get("activation")=="press":
        Network.local_player._update_camera()
        var aim: Vector3=-Network.local_player.camera_3d.global_basis.z.normalized()
        if definition["cast_input"]["aim"]=="horizontal":aim=Vector3.BACK.rotated(Vector3.UP,deg_to_rad(Network.local_player.camera_yaw))
        var stats: Dictionary=Catalog.upgraded_stats(definition,int(ui.account["levels"][id]),ui.account.get("upgrades",{}).get(id,{}))
        var origin: Vector3=Network.local_player.global_position+Vector3.UP*float(definition.get("muzzle_height",.8))
        Network.send_cast(id,origin+aim*maxf(3,float(stats.get("range",stats.get("radius",3)))),-1,aim)
        return
    selected_ability=id
    ring.visible=definition["targeting"] in ["area","point"] or unit_targeting
    hook_aim.visible=definition["targeting"]=="direction" and not unit_targeting
    _update_target()
func handle_mouse(event: InputEventMouseButton) -> void:
    if event.button_index==MOUSE_BUTTON_RIGHT:cancel()
    elif event.button_index==MOUSE_BUTTON_LEFT:
        if selected_ability.is_empty():Network.send_attack(deg_to_rad(Network.local_player.camera_yaw),deg_to_rad(Network.local_player.camera_pitch))
        else:confirm()
func confirm() -> void:
    if selected_ability.is_empty():return
    Network.local_player._update_camera()
    _update_target()
    if target_valid:
        Network.send_cast(selected_ability,target_point,unit_target_id,_confirmed_direction())
        cancel()
    else:Network.show_notice(reason)
func _process(_delta: float) -> void:_update_target()
func _clear_world(start: Vector3,finish: Vector3) -> bool:
    var q:=PhysicsRayQueryParameters3D.create(start,finish,1)
    return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _update_target() -> void:
    if selected_ability.is_empty() or not Network.can_play():return
    var camera: Camera3D=Network.local_player.camera_3d
    # Ignore geometry behind the player when the third-person camera sits across a wall.
    var start: Vector3=Network.local_player.global_position+Vector3.UP*1.5
    var direction: Vector3=-camera.global_basis.z.normalized()
    var definition: Dictionary=Network.ability_catalog[selected_ability]
    var stats: Dictionary=Catalog.upgraded_stats(definition,int(Network.ability_ui.account["levels"][selected_ability]),Network.ability_ui.account.get("upgrades",{}).get(selected_ability,{}))
    var body: Node3D=Network.local_player
    var muzzle: Vector3=body.global_position+Vector3.UP*float(definition.get("muzzle_height",.8))
    var space: PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
    target_valid=false;reason="Нет доступной цели";unit_target_id=-1
    if unit_targeting:
        var best: float=cos(deg_to_rad(8))
        for id in Network.players:
            if id==Network.my_id:continue
            var data: Dictionary=Network.latest_snapshot.get("players",{}).get(str(id),{})
            if float(data.get("health",0))<=0:continue
            var point: Vector3=Network.players[id].global_position+Vector3.UP*.8
            var offset: Vector3=point-start
            if offset.length_squared()<.01:continue
            var alignment: float=direction.dot(offset.normalized())
            if alignment<=best:continue
            if body.global_position.distance_to(Network.players[id].global_position)>float(stats["range"]):continue
            if not _clear_world(body.global_position+Vector3.UP*.65,Network.players[id].global_position+Vector3.UP*.65):continue
            if not _clear_world(start,point):continue
            best=alignment;unit_target_id=id;target_point=point
        var decoy: Dictionary = {}
        if selected_ability=="chain_lightning":
            for effect in Network.latest_snapshot.get("effects",[]):
                if effect["kind"]!="cat_decoy" or effect["burst"] or not effect.get("armed",true) or int(effect["owner"])==Network.my_id:continue
                var p: Array=effect["pos"]
                var point:=Vector3(p[0],p[1],p[2])+Vector3.UP*.8
                var delta:=point-start
                var alignment:=direction.dot(delta.normalized())
                if alignment<=best or muzzle.distance_to(point)>float(stats["range"]) or not _clear_world(start,point):continue
                best=alignment
                decoy=effect
                unit_target_id=-int(effect["id"])-1
                target_point=point
        target_valid=unit_target_id!=-1
        hook_aim.hide()
        if target_valid:
            var foot: Vector3=target_point-Vector3.UP*.8
            ring.visible=true;ring.global_position=foot+Vector3.UP*.07;ring.scale=Vector3.ONE*.75
            var label: String = decoy["name"] if unit_target_id<-1 else Network.latest_snapshot["players"][str(unit_target_id)].get("name","Кот")
            _color(true);reason="Цель: "+label
        else:
            var wall: Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+direction*float(stats["range"]),1))
            target_valid=selected_ability=="chain_lightning" and not wall.is_empty() and wall["collider"].has_meta("destructible_geometry") and wall["collider"].breakable
            ring.visible=target_valid
            if target_valid:
                target_point=wall["position"]
                ring.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,wall["normal"])),target_point+wall["normal"]*.06)
                ring.scale=Vector3.ONE*.65;_color(true);reason="Треснувшая стена"
            else:reason="Наведи прицел на доступного кота" if selected_ability=="swap" else "Наведи прицел на доступного кота или треснувшую стену"
    else:
        var q:=PhysicsRayQueryParameters3D.create(start,start+direction*250,3 if definition["targeting"]=="direction" else 1)
        q.exclude=[body.get_node("TargetBody").get_rid()]
        var hit: Dictionary=space.intersect_ray(q)
        target_point=hit.get("position",start+direction*float(stats.get("range",stats.get("radius",20))))
        if definition["targeting"]=="direction":
            var aim: Vector3=direction.normalized()
            if not definition.get("aim_3d",false):
                aim=Vector3(direction.x,0,direction.z).normalized()
            if aim.is_zero_approx():aim=Vector3.BACK.rotated(Vector3.UP,deg_to_rad(body.camera_yaw))
            target_point=muzzle+aim*float(stats.get("range",stats.get("radius",20)))
            var wall_q:=PhysicsRayQueryParameters3D.create(muzzle,target_point,1)
            var wall: Dictionary=space.intersect_ray(wall_q)
            var length: float=muzzle.distance_to(wall.get("position",target_point))
            target_valid=length>.15
            hook_aim.visible=true;ring.hide()
            hook_aim.show_direction(muzzle,aim,length,not hit.is_empty() and hit["collider"].has_meta("player_id"),float(stats.get("projectile_radius",.12))*2)
            reason="Выбери направление"
        else:
            ring.visible=not hit.is_empty();hook_aim.hide()
            if hit.is_empty():reason="Нужна поверхность под прицелом"
            else:
                target_valid=true
                reason="Выбери поверхность"
                if target_valid:
                    target_valid=body.global_position.distance_to(target_point)<=float(stats["range"])
                    reason="Слишком далеко"
                if target_valid:
                    target_valid=_clear_world(body.global_position+Vector3.UP*1.5,target_point+hit["normal"]*.05)
                    reason="Мешает препятствие"
                if target_valid and selected_ability=="blink":
                    var shape:=CapsuleShape3D.new();shape.radius=.4624;shape.height=1.5915
                    var check:=PhysicsShapeQueryParameters3D.new();check.shape=shape
                    var destination: Vector3=preload("res://Shared/blink_placement.gd").destination(space,hit)
                    check.transform=Transform3D(Basis.IDENTITY,destination+Vector3.UP*.79575)
                    check.collision_mask=3;check.exclude=[body.get_node("TargetBody").get_rid()]
                    target_valid=space.intersect_shape(check,1).is_empty()
                    reason="Недостаточно места для кота"
                var normal: Vector3=hit.get("normal",Vector3.UP)
                if target_valid and selected_ability=="ice_lane" and (normal.y<.7 or hit["collider"] is AnimatableBody3D):
                    target_valid=false
                    reason="Лужа требует неподвижного пола"
                ring.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,normal)),target_point+normal*.06)
                ring.scale=Vector3.ONE*float(stats.get("radius",.6))
                _color(target_valid)
    var action: String="Применить / Отмена" if Preferences.touch_enabled() else "ЛКМ — применить • ПКМ / Esc — отменить"
    hint_changed.emit(str(definition["name"])+": "+(action if target_valid and not unit_targeting else reason+" • "+action))
func _color(valid: bool) -> void:ring.material_override.albedo_color=Color("#78f4af") if valid else Color("#ff3b3b")
func cancel() -> void:
    selected_ability="";unit_targeting=false;unit_target_id=-1;target_valid=false
    if ring:ring.hide()
    if hook_aim:hook_aim.hide()
    hint_changed.emit("")

func _confirmed_direction() -> Vector3:
    if not Network.ability_catalog[selected_ability].get("targeting","") in ["direction","forward"]:return Vector3.ZERO
    var aim: Vector3=-Network.local_player.camera_3d.global_basis.z.normalized()
    if not Network.ability_catalog[selected_ability].get("aim_3d",false):
        aim=Vector3(aim.x,0,aim.z).normalized()
    return aim
