extends Node2D
signal pressed
signal released
var label:=""
var icon: Texture2D
var radius:=32.0
var finger:=-1
var cooldown:=0.0
var level:=0
var selected:=false
var font:=ThemeDB.fallback_font
func contains(point: Vector2) -> bool:return global_position.distance_to(point)<=radius
func touch(event: InputEventScreenTouch) -> bool:
    if event.pressed and finger<0 and contains(event.position):
        finger=event.index;pressed.emit();queue_redraw();return true
    if not event.pressed and event.index==finger:
        finger=-1;released.emit();queue_redraw();return true
    return false
func reset() -> void:
    if finger>=0:finger=-1;released.emit();queue_redraw()
func _draw() -> void:
    draw_circle(Vector2.ZERO,radius,Color(.055,.09,.15,.9))
    draw_arc(Vector2.ZERO,radius,0,TAU,48,Color(.4,.85,1) if selected or finger>=0 else Color(.3,.48,.6),2)
    if icon:draw_texture_rect(icon,Rect2(Vector2(-21,-25),Vector2(42,42)),false,Color.WHITE if level>0 else Color(.3,.35,.4))
    draw_string(font,Vector2(-radius+5,19),label,HORIZONTAL_ALIGNMENT_CENTER,radius*2-10,13,Color.WHITE)
    if cooldown>0:
        draw_circle(Vector2.ZERO,radius-3,Color(0,0,0,.6))
        draw_string(font,Vector2(-radius,6),"%.1f"%cooldown,HORIZONTAL_ALIGNMENT_CENTER,radius*2,19,Color.WHITE)
