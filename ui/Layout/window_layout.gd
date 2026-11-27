extends CanvasLayer
const GRIP=preload("res://ui/Layout/ResizeGrip.tscn")
var config: Dictionary=preload("res://Shared/catalog.gd").read_json("res://Data/UI/windows.json")
var sizes: Dictionary={}
var windows: Dictionary={}
var grips: Dictionary={}
signal resized
func _ready() -> void:
    layer=24
    sizes=Preferences.config.get_value("windows","sizes",{})
    get_viewport().size_changed.connect(func():resized.emit())
func place(key: String,panel: Control,origin: Vector2,fallback: Vector2,alignment: String="center") -> void:
    var viewport: Vector2=get_viewport().get_visible_rect().size
    var settings: Dictionary=config.get(key,{})
    var desired:=Vector2(float(settings.get("width",fallback.x)),float(settings.get("height",fallback.y)))
    if desired.x<=0:desired.x=fallback.x
    if desired.y<=0:desired.y=fallback.y
    if sizes.has(key):
        var normalized: Vector2=sizes[key]
        desired=normalized*viewport
    var minimum: Vector2=panel.get_combined_minimum_size().max(Vector2(float(settings.get("min_width",240)),float(settings.get("min_height",100))))
    desired=desired.max(minimum).min(Vector2(viewport.x-24,maxf(minimum.y,viewport.y-(12 if alignment=="bottom_center" else origin.y+12))))
    desired=desired.min(Vector2(maxf(minimum.x,float(settings.get("max_width",viewport.x-24))),maxf(minimum.y,float(settings.get("max_height",viewport.y-24)))))
    if key=="PlayerRoster":desired.x=minf(desired.x,viewport.x*.55)
    if key=="Intermission":
        var roster_width: float=380
        if windows.has("PlayerRoster"):roster_width=windows["PlayerRoster"]["panel"].size.x
        desired.x=minf(desired.x,viewport.x-roster_width-54)
    var position: Vector2=origin
    if alignment in ["center","bottom_center"]:position.x=(viewport.x-desired.x)*.5
    elif alignment=="right":position.x=viewport.x-18-desired.x
    if alignment=="bottom_center":position.y=viewport.y-18-desired.y
    position=position.max(Vector2(12,8))
    if position.y+desired.y>viewport.y-12:desired.y=maxf(minimum.y,viewport.y-position.y-12)
    panel.set_anchors_preset(Control.PRESET_TOP_LEFT,true);panel.position=position;panel.size=desired
    windows[key]={"panel":panel,"origin":origin,"fallback":fallback,"alignment":alignment}
    if not grips.has(key):
        var grip: Control=GRIP.instantiate();grip.key=key;grip.panel=panel;grip.alignment=alignment;add_child(grip);grips[key]=grip
func resize_window(key: String,value: Vector2) -> void:
    if not windows.has(key):return
    var viewport: Vector2=get_viewport().get_visible_rect().size
    sizes[key]=value.max(Vector2(60,40))/viewport
    var win: Dictionary=windows[key]
    place(key,win["panel"],win["origin"],win["fallback"],win["alignment"])
    sizes[key]=win["panel"].size/viewport
    resized.emit()
func reset_window(key: String) -> void:
    sizes.erase(key);save_sizes();resized.emit()
func reset_all() -> void:
    sizes.clear();save_sizes();resized.emit()
func save_sizes() -> void:
    Preferences.config.set_value("windows","sizes",sizes)
    Preferences.config.save("user://client_settings.cfg")
