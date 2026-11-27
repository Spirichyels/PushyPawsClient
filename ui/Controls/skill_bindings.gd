extends VBoxContainer
var listening:=-1
var buttons: Array[Button]=[]
const RESERVED=[KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META,KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_TAB,KEY_B,KEY_K,KEY_P,KEY_M,KEY_T,KEY_F2,KEY_F11]
func _ready() -> void:
    for index in range(6):
        var row:=HBoxContainer.new();$Rows.add_child(row)
        var label:=Label.new();label.text="Толчок" if index==0 else "Слот %d"%index;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
        var button:=Button.new();button.custom_minimum_size=Vector2(180,32);row.add_child(button);buttons.append(button)
        button.pressed.connect(func():listening=index;_refresh())
    $Reset.pressed.connect(func():listening=-1;Preferences.reset_bindings())
    Preferences.changed.connect(_refresh);_refresh()
func _refresh() -> void:
    for index in range(buttons.size()):buttons[index].text="Нажми кнопку…" if index==listening else Preferences.binding_label(index)
    $Hint.text="Ожидаю кнопку. Esc — отмена. Занятые другими слотами кнопки поменяются местами." if listening>=0 else "Нажми кнопку слота, затем новую клавишу или кнопку мыши. WASD и кнопки меню зарезервированы."
func _input(event: InputEvent) -> void:
    if listening<0:return
    if not is_visible_in_tree():listening=-1;_refresh();return
    var binding: Dictionary={}
    if event is InputEventKey and event.pressed and not event.echo:
        var code: int=event.physical_keycode if event.physical_keycode else event.keycode
        if code==KEY_ESCAPE:listening=-1;_refresh()
        elif code in RESERVED or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:$Hint.text="Эта кнопка зарезервирована. Выбери другую (без Ctrl/Alt/Shift)."
        else:binding={"kind":"key","code":code}
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:binding={"kind":"mouse","code":event.button_index}
    else:return
    if not binding.is_empty():
        var index: int=listening;listening=-1;Preferences.set_slot_binding(index,binding);_refresh()
    get_viewport().set_input_as_handled()
