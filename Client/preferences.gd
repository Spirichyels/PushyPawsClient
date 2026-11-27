extends Node
signal changed
var config:=ConfigFile.new()
var player_name:=""
var address:="127.0.0.1"
var port:=8000
var touch_mode:=-1
var sensitivity:=2.0
var button_scale:=1.0
var quality:=0
func _ready() -> void:
    config.load("user://client_settings.cfg")
    player_name=str(config.get_value("player","name","Кот %04d"%randi_range(1,9999)))
    address=str(config.get_value("network","address","127.0.0.1"))
    port=int(config.get_value("network","port",8000))
    touch_mode=int(config.get_value("controls","touch_mode",-1))
    sensitivity=float(config.get_value("controls","sensitivity",2.0))
    button_scale=float(config.get_value("controls","button_scale",1.0))
    quality=int(config.get_value("graphics","quality",0))
func touch_enabled() -> bool:return (OS.has_feature("android") or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())) if touch_mode<0 else touch_mode==1
func save() -> void:
    config.set_value("player","name",player_name)
    config.set_value("network","address",address);config.set_value("network","port",port)
    config.set_value("controls","touch_mode",touch_mode);config.set_value("controls","sensitivity",sensitivity);config.set_value("controls","button_scale",button_scale)
    config.set_value("graphics","quality",quality);config.save("user://client_settings.cfg")
    changed.emit()
func set_touch(value: int) -> void:
    touch_mode=value;save()
    Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if touch_enabled() else (Input.MOUSE_MODE_CAPTURED if Network.can_play() and not Network.ability_ui.shop_open else Input.MOUSE_MODE_VISIBLE)

const DEFAULT_BINDINGS=[{"kind":"mouse","code":MOUSE_BUTTON_LEFT},{"kind":"key","code":KEY_Q},{"kind":"key","code":KEY_E},{"kind":"key","code":KEY_R},{"kind":"key","code":KEY_F},{"kind":"key","code":KEY_C}]
var ability_bindings: Array=[]
func slot_binding(index: int) -> Dictionary:
    if ability_bindings.is_empty():
        var saved: Variant=config.get_value("controls","ability_bindings",DEFAULT_BINDINGS)
        ability_bindings=saved.duplicate(true) if saved is Array and saved.size()==6 else DEFAULT_BINDINGS.duplicate(true)
        for slot in range(6):
            if not ability_bindings[slot] is Dictionary or not ability_bindings[slot].get("kind","") in ["key","mouse"] or int(ability_bindings[slot].get("code",0))<=0:ability_bindings[slot]=DEFAULT_BINDINGS[slot].duplicate()
    return ability_bindings[index]
func slot_matches(index: int,event: InputEvent) -> bool:
    var binding: Dictionary=slot_binding(index)
    if binding["kind"]=="mouse":return event is InputEventMouseButton and event.pressed and event.button_index==int(binding["code"])
    return event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode else event.keycode)==int(binding["code"])
func binding_label(index: int) -> String:
    var binding: Dictionary=slot_binding(index);var code: int=int(binding["code"])
    if binding["kind"]=="key":return OS.get_keycode_string(code)
    return {MOUSE_BUTTON_LEFT:"ЛКМ",MOUSE_BUTTON_RIGHT:"ПКМ",MOUSE_BUTTON_MIDDLE:"СКМ",MOUSE_BUTTON_XBUTTON1:"Мышь 4",MOUSE_BUTTON_XBUTTON2:"Мышь 5"}.get(code,"Мышь "+str(code))
func set_slot_binding(index: int,binding: Dictionary) -> void:
    var old: Dictionary=slot_binding(index).duplicate()
    for other in range(6):
        if other!=index and slot_binding(other)==binding:ability_bindings[other]=old
    ability_bindings[index]=binding.duplicate()
    config.set_value("controls","ability_bindings",ability_bindings);save()
func reset_bindings() -> void:
    ability_bindings=DEFAULT_BINDINGS.duplicate(true)
    config.set_value("controls","ability_bindings",ability_bindings);save()
