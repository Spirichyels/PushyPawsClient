extends CanvasLayer

signal closed

const Document = preload("res://Maps/Authored/map_document.gd")
const View = preload("res://MapEditor/editor_view.gd")
const Inspector = preload("res://MapEditor/editor_inspector.gd")
const TYPE_NAMES := ["Стена / пол","Разрушаемая стена","Спавн игрока","Движущаяся платформа","Флаг"]
const RULE_NAMES := ["Последний выживший","Захват флага","Флаг или последний выживший"]
const HISTORY_LIMIT := 64

var document := Document.new_map()
var saved := {}
var map_id := ""
var selected := -1
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var busy := false
var view: View
var inspector: Inspector
var tool: OptionButton
var grid: SpinBox
var objects: ItemList
var title: LineEdit
var rules: OptionButton
var status: Label
var playback: Button
var undo_button: Button
var redo_button: Button
var delete_button: Button
var copy_button: Button
var confirm: ConfirmationDialog
var after_confirm: Callable

func _ready() -> void:
    var theme := Theme.new()
    theme.default_font_size = 15
    $Root.theme = theme
    var background := StyleBoxFlat.new()
    background.bg_color = Color("#15212b")
    for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
        background.set_content_margin(side,12)
    $Root.add_theme_stylebox_override("panel",background)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation",10)
    $Root.add_child(layout)
    var bar := HBoxContainer.new()
    layout.add_child(bar)
    var heading := Inspector.label(bar,"Редактор карт")
    heading.add_theme_font_size_override("font_size",23)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    Inspector.button(bar,"Новая").pressed.connect(func(): _leave_or(_new))
    Inspector.button(bar,"Открыть JSON").pressed.connect(func(): _leave_or(_open))
    Inspector.button(bar,"Сохранить").pressed.connect(func(): _save(false))
    Inspector.button(bar,"Экспорт JSON").pressed.connect(func(): _save(true))
    Inspector.button(bar,"В меню").pressed.connect(func(): _leave_or(_close))

    var panels := HBoxContainer.new()
    panels.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panels.add_theme_constant_override("separation",10)
    layout.add_child(panels)
    var toolbox := VBoxContainer.new()
    toolbox.custom_minimum_size.x = 238
    panels.add_child(toolbox)
    Inspector.label(toolbox,"Название карты")
    title = LineEdit.new()
    title.max_length = 64
    toolbox.add_child(title)
    title.text_submitted.connect(func(_value): _apply())
    Inspector.label(toolbox,"Условие победы")
    rules = OptionButton.new()
    toolbox.add_child(rules)
    for rule in RULE_NAMES:
        rules.add_item(rule)
    rules.item_selected.connect(func(_index): _apply())
    Inspector.label(toolbox,"Инструмент")
    tool = OptionButton.new()
    tool.add_item("Выбрать объект")
    for name_text in TYPE_NAMES:
        tool.add_item(name_text)
    toolbox.add_child(tool)
    tool.item_selected.connect(func(index): view.placing = index > 0)
    var snap := HBoxContainer.new()
    toolbox.add_child(snap)
    grid = Inspector.number(snap,"Шаг",.05,8,.05)
    grid.value = .5
    var height := Inspector.number(snap,"Уровень", -4,160,.5)
    height.value = 10.5
    height.value_changed.connect(func(value): view.set_grid_height(value))
    Inspector.label(toolbox,"Объекты на карте")
    objects = ItemList.new()
    objects.size_flags_vertical = Control.SIZE_EXPAND_FILL
    toolbox.add_child(objects)
    objects.item_selected.connect(_select)
    objects.item_activated.connect(func(index): view.frame_selection(document,index))
    var edit := HBoxContainer.new()
    toolbox.add_child(edit)
    copy_button = Inspector.button(edit,"Копия")
    copy_button.pressed.connect(_duplicate)
    delete_button = Inspector.button(edit,"Удалить")
    delete_button.pressed.connect(_delete)
    var history := HBoxContainer.new()
    toolbox.add_child(history)
    undo_button = Inspector.button(history,"Отменить")
    redo_button = Inspector.button(history,"Вернуть")
    undo_button.pressed.connect(func(): _history(undo_stack,redo_stack))
    redo_button.pressed.connect(func(): _history(redo_stack,undo_stack))

    var center := VBoxContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panels.add_child(center)
    var view_bar := HBoxContainer.new()
    center.add_child(view_bar)
    Inspector.button(view_bar,"К объекту").pressed.connect(func(): view.frame_selection(document,selected))
    playback = Inspector.button(view_bar,"Движение платформ")
    playback.toggle_mode = true
    playback.toggled.connect(func(active): view.set_playback(active))
    view = View.new()
    center.add_child(view)
    view.object_picked.connect(_select)
    view.place_requested.connect(_place)
    var hints := Inspector.label(center,"ЛКМ — выбор или установка · ПКМ — поворот · СКМ — сдвиг камеры · Колесо — масштаб")
    hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size.x = 304
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panels.add_child(scroll)
    inspector = Inspector.new()
    inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(inspector)
    inspector.apply_requested.connect(_apply)
    inspector.file_requested.connect(_choose_texture)
    status = Inspector.label(layout,"")
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    confirm = ConfirmationDialog.new()
    confirm.title = "Несохранённые изменения"
    confirm.dialog_text = "Продолжить без сохранения правок?"
    confirm.ok_button_text = "Продолжить"
    add_child(confirm)
    confirm.confirmed.connect(func(): after_confirm.call())
    _new()

func _new() -> void:
    map_id = ""
    _load(Document.new_map(),"Новая карта. Выбери инструмент и щёлкни по площадке.")
    view.frame_selection(document,-1)

func _load(data: Dictionary, message: String) -> void:
    document = data
    saved = data.duplicate(true)
    undo_stack.clear()
    redo_stack.clear()
    selected = -1
    title.text = document["name"]
    rules.select(Document.RULES.find(document["win"]))
    _refresh()
    status.text = message

func _close() -> void:
    closed.emit()
    queue_free()

func _leave_or(action: Callable) -> void:
    _apply()
    if document == saved:
        action.call()
    else:
        after_confirm = action
        confirm.popup_centered()

func _select(index: int) -> void:
    selected = index
    _show_selection()

func _show_selection() -> void:
    var exists := selected >= 0 and selected < objects.item_count
    var item: Dictionary = document["objects"][selected] if exists else {}
    if exists:
        objects.select(selected)
        objects.ensure_current_is_visible()
    else:
        objects.deselect_all()
    inspector.show_item(item,document["textures"],objects.get_item_text(selected) if exists else "")
    copy_button.disabled = not exists
    delete_button.disabled = not exists
    view.highlight(document,selected)

func _refresh() -> void:
    objects.clear()
    for n in range(document["objects"].size()):
        var kind: String = document["objects"][n]["type"]
        objects.add_item("%d · %s" % [n+1,TYPE_NAMES[Document.TYPES.find(kind)]])
    undo_button.disabled = undo_stack.is_empty()
    redo_button.disabled = redo_stack.is_empty()
    view.rebuild(document,selected)
    _show_selection()

func _apply() -> void:
    if busy:
        return
    var next := document.duplicate(true)
    next["name"] = title.text.strip_edges()
    next["win"] = Document.RULES[rules.selected]
    if selected >= 0:
        next["objects"][selected] = inspector.read_item(document["objects"][selected]["type"])
    var problem := Document.problem(next,true)
    if not problem.is_empty():
        status.text = problem
        return
    _commit(next,selected)

func _place(at: Vector3, normal: Vector3) -> void:
    if busy or tool.selected < 1:
        return
    if document["objects"].size() >= Document.MAX_OBJECTS:
        status.text = "Лимит объектов на карте."
        return
    var kind: String = Document.TYPES[tool.selected-1]
    var next := document.duplicate(true)
    if kind == "flag" and next["objects"].any(func(item): return item["type"] == "flag"):
        status.text = "Флаг уже есть. Выбери его в списке и перемести."
        return
    if kind in ["spawn","flag"] and normal.y < .75:
        status.text = "Поставь объект на верхнюю грань площадки."
        return
    var item := Document.object(kind,at)
    var size := Document.vector(item["size"])
    var offset := Vector3.ZERO
    if kind in ["wall","breakable","platform"]:
        offset = normal.sign()*size*.5
    var snapped := at.snapped(Vector3.ONE*grid.value)
    var face := normal.abs()
    if face.x > .9:
        snapped.x = at.x
    elif face.y > .9:
        snapped.y = at.y
    elif face.z > .9:
        snapped.z = at.z
    snapped += offset
    item["position"] = Document.coords(snapped.clamp(Vector3(-160,-4,-160),Vector3.ONE*160))
    next["objects"].append(item)
    _commit(next,next["objects"].size()-1)

func _delete() -> void:
    if selected < 0 or busy:
        return
    var next := document.duplicate(true)
    next["objects"].remove_at(selected)
    _commit(next,mini(selected,next["objects"].size()-1))

func _duplicate() -> void:
    if selected < 0 or busy or document["objects"].size() >= Document.MAX_OBJECTS:
        return
    var item: Dictionary = document["objects"][selected].duplicate(true)
    if item["type"] == "flag":
        status.text = "На карте может быть только один флаг."
        return
    var at := Document.vector(item["position"])
    at.x = at.x + 1.5 if at.x < 158.5 else at.x - 1.5
    item["position"] = Document.coords(at)
    var next := document.duplicate(true)
    next["objects"].append(item)
    _commit(next,next["objects"].size()-1)

func _commit(next: Dictionary, index: int) -> void:
    if next == document:
        return
    undo_stack.append({"document":document,"selected":selected})
    if undo_stack.size() > HISTORY_LIMIT:
        undo_stack.pop_front()
    redo_stack.clear()
    document = next
    selected = index
    status.text = "Есть несохранённые изменения."
    _refresh()

func _history(from: Array[Dictionary], to: Array[Dictionary]) -> void:
    if from.is_empty() or busy:
        return
    to.append({"document":document,"selected":selected})
    var entry: Dictionary = from.pop_back()
    document = entry["document"]
    selected = entry["selected"]
    title.text = document["name"]
    rules.select(Document.RULES.find(document["win"]))
    status.text = "Карта сохранена." if document == saved else "Есть несохранённые изменения."
    _refresh()

func _dialog(mode: FileDialog.FileMode, filters: PackedStringArray, callback: Callable) -> FileDialog:
    var dialog := FileDialog.new()
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode = mode
    dialog.filters = filters
    dialog.use_native_dialog = true
    add_child(dialog)
    dialog.file_selected.connect(func(path): callback.call(path);dialog.queue_free())
    dialog.canceled.connect(dialog.queue_free)
    return dialog

func _open() -> void:
    DirAccess.make_dir_recursive_absolute(Document.DIRECTORY)
    var dialog := _dialog(FileDialog.FILE_MODE_OPEN_FILE,["*.json ; Карта Pushy Paws"],_open_file)
    dialog.current_dir = ProjectSettings.globalize_path(Document.DIRECTORY)
    dialog.popup_centered_ratio(.7)

func _open_file(path: String) -> void:
    var data := Document.read(path)
    var problem := Document.problem(data,true)
    if not problem.is_empty():
        status.text = problem
        return
    var id := path.get_file().get_basename()
    var directory := ProjectSettings.globalize_path(Document.DIRECTORY).simplify_path().trim_suffix("/")
    map_id = id if Document.valid_id(id) and ProjectSettings.globalize_path(path).get_base_dir().simplify_path() == directory else ""
    _load(data,"Открыта карта «%s»." % data["name"])

func _save(export_copy: bool) -> void:
    if busy:
        return
    _apply()
    if title.text.strip_edges().is_empty():
        status.text = "Введи название карты."
        return
    var problem := Document.problem(document)
    if not problem.is_empty():
        status.text = problem
        return
    busy = true
    playback.set_pressed_no_signal(false)
    view.set_playback(false)
    await get_tree().physics_frame
    await get_tree().physics_frame
    problem = view.check_markers(document)
    busy = false
    if not problem.is_empty():
        status.text = problem
        return
    if export_copy:
        var dialog := _dialog(FileDialog.FILE_MODE_SAVE_FILE,["*.json ; Карта Pushy Paws"],_export_file)
        dialog.current_file = (map_id if not map_id.is_empty() else "pushy-paws-map")+".json"
        dialog.popup_centered_ratio(.7)
        return
    if map_id.is_empty():
        map_id = Document.new_id()
    var result := Document.write(Document.DIRECTORY.path_join(map_id+".json"),document)
    if result == OK:
        saved = document.duplicate(true)
        status.text = "Карта «%s» сохранена. Её можно выбрать в меню комнаты." % document["name"]
    else:
        status.text = "Карта не сохранилась. "+error_string(result)

func _export_file(path: String) -> void:
    var result := Document.write(path if path.ends_with(".json") else path+".json",document)
    status.text = "Копия карты экспортирована." if result == OK else "Ошибка экспорта. "+error_string(result)

func _choose_texture() -> void:
    if selected >= 0:
        _dialog(FileDialog.FILE_MODE_OPEN_FILE,["*.png, *.jpg, *.jpeg ; Изображения"],_import_texture).popup_centered_ratio(.7)

func _import_texture(path: String) -> void:
    if selected < 0:
        return
    var file := FileAccess.open(path,FileAccess.READ)
    if not file or file.get_length() > 8388608:
        status.text = "Выбери PNG или JPG размером до 8 МБ."
        return
    var image := Image.load_from_file(path)
    if not image or image.is_empty():
        status.text = "Не удалось открыть изображение."
        return
    image.convert(Image.FORMAT_RGB8)
    var longest := float(maxi(image.get_width(),image.get_height()))
    if longest > 128:
        image.resize(maxi(1,roundi(image.get_width()*128/longest)),maxi(1,roundi(image.get_height()*128/longest)),Image.INTERPOLATE_LANCZOS)
    var bytes := image.save_png_to_buffer()
    while bytes.size() > Document.MAX_TEXTURE_BYTES:
        image.resize(maxi(1,roundi(image.get_width()*.8)),maxi(1,roundi(image.get_height()*.8)),Image.INTERPOLATE_LANCZOS)
        bytes = image.save_png_to_buffer()
    var encoded := Marshalls.raw_to_base64(bytes)
    var id := "img_"+encoded.sha256_text().substr(0,16)
    if not document["textures"].has(id) and document["textures"].size() >= Document.MAX_TEXTURES:
        status.text = "На карте можно использовать до %d загруженных текстур." % Document.MAX_TEXTURES
        return
    var next := document.duplicate(true)
    next["textures"][id] = encoded
    var item := inspector.read_item(document["objects"][selected]["type"])
    item["texture"] = id
    next["objects"][selected] = item
    _commit(next,selected)
