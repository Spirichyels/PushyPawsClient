extends Control
var key: String
var panel: Control
var alignment: String
var dragging:=false
var origin:=Vector2.ZERO
var original_size:=Vector2.ZERO
func _ready() -> void:
    custom_minimum_size=Vector2(22,22);size=Vector2(22,22)
    mouse_default_cursor_shape=Control.CURSOR_BDIAGSIZE if alignment=="right" else Control.CURSOR_FDIAGSIZE
    tooltip_text="Потяни угол, чтобы изменить размер. Двойной щелчок — сброс размера."
func _process(_delta: float) -> void:
    visible=is_instance_valid(panel) and panel.is_visible_in_tree() and bool(panel.get_meta("resize_enabled",true))
    if not visible:return
    var rect: Rect2=panel.get_global_rect()
    position=Vector2(rect.position.x if alignment=="right" else rect.end.x-22,rect.position.y if alignment=="bottom_center" else rect.end.y-22)
    queue_redraw()
func _draw() -> void:
    var color:=Color(.55,.85,.95,.8)
    for n in [5,11,17]:
        if alignment=="right":draw_line(Vector2(3,22-n),Vector2(n,19),color,2)
        else:draw_line(Vector2(22-n,19),Vector2(19,22-n),color,2)
func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        if event.double_click:
            WindowLayout.reset_window(key);accept_event();return
        dragging=event.pressed
        if dragging:origin=get_global_mouse_position();original_size=panel.size
        else:WindowLayout.save_sizes()
        accept_event()
    elif event is InputEventMouseMotion and dragging:
        var delta: Vector2=get_global_mouse_position()-origin
        var width_delta: float=-delta.x if alignment=="right" else delta.x*2 if alignment in ["center","bottom_center"] else delta.x
        WindowLayout.resize_window(key,original_size+Vector2(width_delta,-delta.y if alignment=="bottom_center" else delta.y))
        accept_event()
