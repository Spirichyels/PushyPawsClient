extends VBoxContainer

const Document = preload("res://Maps/Authored/map_document.gd")
const MATERIALS := ["Цвет без рисунка","Камень","Дерево","Металл","Плитка","Трава"]

signal apply_requested
signal file_requested

var position_fields: Array[SpinBox]
var size_fields: Array[SpinBox]
var travel_fields: Array[SpinBox]
var angle: SpinBox
var health: SpinBox
var period: SpinBox
var tint: ColorPickerButton
var textures: OptionButton
var texture_keys: Array = []
var heading: Label
var content: VBoxContainer
var motion: VBoxContainer
var durability: HBoxContainer

func _ready() -> void:
    custom_minimum_size.x = 285
    heading = Label.new()
    heading.add_theme_font_size_override("font_size",20)
    add_child(heading)
    content = VBoxContainer.new()
    add_child(content)
    position_fields = triplet(content,"Позиция X / Y / Z", -160,160,.05)
    size_fields = triplet(content,"Размер X / Y / Z", .1,120,.05)
    angle = number(content,"Поворот Y", -360,360,1)
    tint = ColorPickerButton.new()
    tint.edit_alpha = false
    tint.custom_minimum_size.y = 30
    content.add_child(tint)
    textures = OptionButton.new()
    textures.clip_text = true
    content.add_child(textures)
    var texture_button := button(content,"Загрузить PNG / JPG")
    texture_button.pressed.connect(func(): file_requested.emit())
    durability = HBoxContainer.new()
    content.add_child(durability)
    health = number(durability,"Прочность",1,10000,1)
    motion = VBoxContainer.new()
    content.add_child(motion)
    travel_fields = triplet(motion,"Смещение до финиша X / Y / Z",-70,70,.05)
    period = number(motion,"Цикл, сек",1,60,.1)
    button(content,"Применить к объекту").pressed.connect(func(): apply_requested.emit())
    show_item({},{},"")

func show_item(item: Dictionary, custom: Dictionary, label: String) -> void:
    heading.text = label if not item.is_empty() else "Объект не выбран"
    content.visible = not item.is_empty()
    if item.is_empty():
        return
    for n in range(3):
        position_fields[n].set_value_no_signal(float(item["position"][n]))
        size_fields[n].set_value_no_signal(float(item["size"][n]))
        travel_fields[n].set_value_no_signal(float(item["travel"][n]))
    position_fields[1].min_value = -4
    angle.set_value_no_signal(float(item["angle"]))
    tint.color = Color(item["color"])
    health.set_value_no_signal(float(item["health"]))
    period.set_value_no_signal(float(item["period"]))
    durability.visible = item["type"] == "breakable"
    motion.visible = item["type"] == "platform"
    texture_keys = Document.SURFACES.duplicate()
    textures.clear()
    for name_text in MATERIALS:
        textures.add_item(name_text)
    for id in custom:
        texture_keys.append(id)
        textures.add_item("Текстура %d" % (texture_keys.size()-MATERIALS.size()))
    textures.select(maxi(0,texture_keys.find(item["texture"])))

func read_item(kind: String) -> Dictionary:
    return {"type":kind,"position":values(position_fields),"size":values(size_fields),"angle":angle.value,
        "color":"#"+tint.color.to_html(false),"texture":texture_keys[textures.selected],
        "health":health.value,"travel":values(travel_fields),"period":period.value}

static func values(fields: Array[SpinBox]) -> Array:
    return fields.map(func(field):return field.value)

static func triplet(parent: VBoxContainer, title: String, minimum: float, maximum: float, step: float) -> Array[SpinBox]:
    label(parent,title)
    var row := HBoxContainer.new()
    parent.add_child(row)
    var result: Array[SpinBox] = []
    for axis in ["X","Y","Z"]:
        var field := number(row,"",minimum,maximum,step)
        field.tooltip_text = axis
        field.get_line_edit().custom_minimum_size.x = 60
        result.append(field)
    return result

static func number(parent: Container, title: String, minimum: float, maximum: float, step: float) -> SpinBox:
    if not title.is_empty():
        label(parent,title)
    var spin := SpinBox.new()
    spin.min_value = minimum
    spin.max_value = maximum
    spin.step = step
    spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(spin)
    return spin

static func label(parent: Control, title: String) -> Label:
    var field := Label.new()
    field.text = title
    parent.add_child(field)
    return field

static func button(parent: Container, title: String) -> Button:
    var field := Button.new()
    field.text = title
    parent.add_child(field)
    return field
