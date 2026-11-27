extends VBoxContainer
signal add_requested
signal remove_requested
const LEVELS=["easy","normal","hard","nightmare"]
func _ready() -> void:
    for title in ["Лёгкий","Обычный","Сложный","Кошмар"]:$Selection/Difficulty.add_item(title)
    $Selection/Difficulty.select(1)
    $Selection/Difficulty.item_selected.connect(func(index):Network.bot_difficulty=LEVELS[index])
    for count in [1,10,100]:$Selection/Count.add_item("×"+str(count))
    $Selection/Count.item_selected.connect(func(index):Network.bot_batch=[1,10,100][index])
    $Buttons/Add.pressed.connect(func():add_requested.emit())
    $Buttons/Remove.pressed.connect(func():remove_requested.emit())
func show_match(state: Dictionary,local_id: int) -> void:
    var mine:=0
    for bot in state.get("bots",[]):
        if int(bot["owner"])==local_id:mine+=1
    $Buttons/Add.disabled=local_id<0
    $Buttons/Remove.disabled=mine==0
