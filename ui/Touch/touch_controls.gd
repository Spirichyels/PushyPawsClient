extends CanvasLayer
const BUTTON=preload("res://ui/Touch/touch_button.gd")
var movement:=Vector2.ZERO
var sprinting:=true
var alternate_support:=false
var joystick_index:=-1
var look_index:=-1
var joystick_center:=Vector2(110,600)
var joystick_radius:=66.0
var joystick_tip:=Vector2.ZERO
var buttons: Dictionary={}
var surface: Node2D
var safe:=Vector4.ZERO
func _ready() -> void:
    layer=12
    surface=Node2D.new();add_child(surface)
    surface.draw.connect(_draw_joystick)
    for key in ["attack","jump","slot1","slot2","slot3","slot4","slot5","confirm","cancel","run","view","support"]:
        var button: Node=BUTTON.new();button.name=key;surface.add_child(button);buttons[key]=button
        button.pressed.connect(_action.bind(key))
    buttons["attack"].label="Толчок";buttons["jump"].label="Прыжок"
    buttons["confirm"].label="Применить";buttons["cancel"].label="Отмена"
    buttons["run"].label="Бег";buttons["view"].label="Вид";buttons["support"].label="На себя"
    get_viewport().size_changed.connect(_layout);Preferences.changed.connect(_layout)
    _layout()
func _layout() -> void:
    var size: Vector2=get_viewport().get_visible_rect().size
    safe=Vector4.ZERO
    if OS.has_feature("android"):
        var area: Rect2i=DisplayServer.get_display_safe_area()
        var window: Vector2=Vector2(DisplayServer.window_get_size())
        if area.size.x>0 and area.size.y>0 and window.x>0 and window.y>0:
            var ratio: Vector2=size/window
            safe=Vector4(area.position.x*ratio.x,area.position.y*ratio.y,maxf(0,window.x-area.end.x)*ratio.x,maxf(0,window.y-area.end.y)*ratio.y)
    joystick_center=Vector2(110+safe.x,size.y-112-safe.w)
    var scale: float=Preferences.button_scale
    var x: float=size.x-68-safe.z
    var y: float=size.y-82-safe.w
    for i in range(1,6):
        var button: Node2D=buttons["slot%d"%i]
        button.position=Vector2(x-((i-1)%3)*82*scale,y-92*scale-float((i-1)/3)*82*scale)
        button.radius=34*scale
    buttons["attack"].position=Vector2(x,y)
    buttons["jump"].position=Vector2(x-94*scale,y)
    buttons["confirm"].position=Vector2(x-196*scale,y)
    buttons["cancel"].position=Vector2(x-280*scale,y)
    buttons["run"].position=Vector2(110+safe.x,size.y-245-safe.w)
    buttons["view"].position=Vector2(size.x*.5+50,126+safe.y)
    buttons["support"].position=Vector2(size.x*.5-50,126+safe.y)
    for key in ["attack","jump","confirm","cancel"]:buttons[key].radius=34*scale
func reset_input() -> void:
    movement=Vector2.ZERO;joystick_index=-1;look_index=-1;joystick_tip=Vector2.ZERO
    for button in buttons.values():button.reset()
    if surface:surface.queue_redraw()
func _process(_delta: float) -> void:
    var show: bool=Preferences.touch_enabled() and Network.can_play() and Network.ability_ui and not Network.ability_ui.shop_open
    if visible!=show:
        visible=show
        if not show:reset_input()
    if not show:return
    var ui: Node=Network.ability_ui
    var account: Dictionary=ui.account
    var targeting: bool=not ui.targeting.selected_ability.is_empty()
    buttons["confirm"].visible=targeting
    buttons["cancel"].visible=targeting or account.get("casting",{}).get("phase","")=="casting"
    buttons["attack"].selected=false;buttons["run"].selected=sprinting;buttons["support"].selected=alternate_support
    for slot in range(6):
        var key: String="attack" if slot==0 else "slot%d"%slot
        var button: Node=buttons[key]
        var loadout: Array=account.get("loadout",[])
        var id: String=str(loadout[slot]) if loadout.size()>slot else ""
        var d: Dictionary=Network.ability_catalog.get(id,{})
        button.level=int(account.get("levels",{}).get(id,0))
        button.icon=load("res://Art/Abilities/%s.png"%d["icon"]) if d.has("icon") else null
        button.cooldown=float(account.get("cooldowns",{}).get(id,0))
        button.selected=ui.targeting.selected_ability==id and not id.is_empty()
        button.label="Толчок" if slot==0 else str(slot) if id.is_empty() else str(d.get("name",id)).left(10)
        button.queue_redraw()
    surface.queue_redraw()
func _input(event: InputEvent) -> void:
    if not visible:return
    if event is InputEventScreenTouch:
        for button in buttons.values():
            if button.visible and button.touch(event):get_viewport().set_input_as_handled();return
        if event.pressed:
            if joystick_index<0 and event.position.distance_to(joystick_center)<joystick_radius*1.7:
                joystick_index=event.index;_joystick(event.position);get_viewport().set_input_as_handled()
            elif look_index<0 and event.position.x>get_viewport().get_visible_rect().size.x*.35 and event.position.y>220+safe.y:
                look_index=event.index;get_viewport().set_input_as_handled()
        else:
            if event.index==joystick_index:joystick_index=-1;movement=Vector2.ZERO;joystick_tip=Vector2.ZERO
            if event.index==look_index:look_index=-1
    elif event is InputEventScreenDrag:
        if event.index==joystick_index:_joystick(event.position);get_viewport().set_input_as_handled()
        elif event.index==look_index and Network.local_player:
            var player: Node=Network.local_player
            player.camera_yaw=wrapf(player.camera_yaw-event.relative.x*Preferences.sensitivity*.12,-180,180)
            player.camera_pitch=clampf(player.camera_pitch-event.relative.y*Preferences.sensitivity*.12,-89,89)
            player._update_camera();get_viewport().set_input_as_handled()
func _joystick(point: Vector2) -> void:
    joystick_tip=(point-joystick_center).limit_length(joystick_radius)
    movement=Vector2(joystick_tip.x,-joystick_tip.y)/joystick_radius
func _action(key: String) -> void:
    if not Network.can_play():return
    var player: Node=Network.local_player
    match key:
        "attack":Network.send_attack(deg_to_rad(player.camera_yaw),deg_to_rad(player.camera_pitch))
        "jump":Network.send_jump()
        "confirm":Network.ability_ui.targeting.confirm()
        "cancel":Network.ability_ui.targeting.cancel();Network.cancel_cast()
        "run":sprinting=not sprinting
        "view":player.is_first_person=not player.is_first_person;player._update_camera()
        "support":
            alternate_support=not alternate_support
            buttons["support"].label="На кота" if alternate_support else "На себя"
        _:
            if key.begins_with("slot"):Network.ability_ui.targeting.select_slot(int(key.trim_prefix("slot")),alternate_support)
func _draw_joystick() -> void:
    surface.draw_circle(joystick_center,joystick_radius,Color(.1,.18,.25,.45))
    surface.draw_arc(joystick_center,joystick_radius,0,TAU,48,Color(.5,.8,1,.7),2)
    surface.draw_circle(joystick_center+joystick_tip,25,Color(.45,.75,.9,.8))
func _notification(what: int) -> void:
    if what==MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT:
        reset_input()
        Network.send_input(0,0)
