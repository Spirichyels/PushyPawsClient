extends Node
@onready var ui: Node=get_parent()
func _ready() -> void:
    get_viewport().size_changed.connect(_layout)
    Preferences.changed.connect(_layout)
    WindowLayout.resized.connect(_layout)
    for name in ["AbilityShop","SkinMenu","PlayerTable"]:
        ui.get_node("Root/"+name).minimum_size_changed.connect(func():call_deferred("_layout"))
    call_deferred("_layout")
func place(control: Control,position: Vector2,size: Vector2) -> void:
    control.set_anchors_preset(Control.PRESET_TOP_LEFT,true)
    control.position=position;control.size=size
func _layout() -> void:
    if not is_instance_valid(ui) or not ui.is_node_ready():return
    var size: Vector2=get_viewport().get_visible_rect().size
    var root: Control=ui.get_node("Root")
    place(root,Vector2.ZERO,size)
    place(root.get_node("Crosshair"),size*.5-Vector2(12,12),Vector2(24,24))
    place(root.get_node("Build"),Vector2(18,12),Vector2(490,24))
    place(root.get_node("ArenaNotice"),Vector2(size.x*.5-260,18),Vector2(520,32))
    place(root.get_node("RoundNotice"),Vector2(size.x*.5-320,55),Vector2(640,30))
    var touch: bool=Preferences.touch_enabled()
    var bar: Control=root.get_node("AbilityBar")
    var minimum: Vector2=bar.get_combined_minimum_size()
    place(bar,Vector2((size.x-minimum.x)*.5,size.y-minimum.y-14),minimum)
    var menu: Control=root.get_node("ActionMenu")
    var menu_origin:=Vector2(18,60 if touch else 188)
    WindowLayout.place("ActionMenu",menu,menu_origin,Vector2(292,208),"left")
    if menu.compact:menu.size.y=34
    menu._layout_content()
    place(root.get_node("ActionMenuToggle"),menu_origin,Vector2(100,34))
    var health_y: float=bar.position.y-36
    if touch:
        var scale: float=Preferences.button_scale
        var safe: Vector4=Network.touch_controls.safe if Network.touch_controls else Vector4.ZERO
        health_y=size.y-82-safe.w-208*scale-42
        place(root.get_node("LocalHealth"),Vector2(size.x-18-safe.z-250*scale,health_y),Vector2(250*scale,28))
    else:place(root.get_node("LocalHealth"),Vector2(bar.position.x,health_y),Vector2(minimum.x,28))
    place(root.get_node("Wallet"),Vector2(18 if touch else size.x*.5-200,12 if touch else health_y-30),Vector2(400,26))
    place(root.get_node("KillFeed"),Vector2(18,282 if touch else 43),Vector2(600,110))
    var cast_height: float=maxf(50,root.get_node("CastBar").get_combined_minimum_size().y)
    place(root.get_node("CastBar"),Vector2(size.x*.5-240,size.y-88 if touch else health_y-38-cast_height),Vector2(480,cast_height))
    place(root.get_node("HitVulnerability"),Vector2(18,354 if touch else size.y-108),Vector2(285,44 if touch else 90))
    place(root.get_node("Hint"),Vector2(size.x*.5-320,size.y*.5+36),Vector2(640,62))
    var paws: Node=get_tree().current_scene.get_node_or_null("FirstPersonPaws/Container")
    if paws:place(paws,Vector2.ZERO,size)
    for name in ["AbilityShop","SkinMenu","PlayerTable"]:
        var margin_x: float=maxf(20,(size.x-1080)*.5)
        var top: float=maxf(110,Network.match_flow.header.get_global_rect().end.y+12) if Network.match_flow and Network.match_flow.header.visible else 40
        WindowLayout.place(name,root.get_node(name),Vector2(margin_x,top),Vector2(size.x-2*margin_x,size.y-top-30))
