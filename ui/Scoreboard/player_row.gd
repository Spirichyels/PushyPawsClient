extends PanelContainer
const TILE=preload("res://ui/Scoreboard/AbilityTile.tscn")
var player_id: int=-1
func _ready() -> void:
    $Content/Header/Kick.pressed.connect(func():Network.kick_player(player_id))
func configure(player: Dictionary,catalog: Dictionary,local_id: int) -> void:
    player_id=int(player["id"])
    $Content/Header/Kick.visible=Network.my_id==int(Network.match_state.get("host_id",-1)) and player_id!=Network.my_id
    var name_text:=str(player.get("name","Игрок"))
    if int(player["id"])==local_id:name_text+="  • ТЫ"
    if player.get("bot",false):name_text+="  [бот]"
    $Content/Header/Name.text=name_text
    $Content/Header/Health.text="HP: %.1f/%d"%[float(player.get("health",0)),int(player.get("max_health",100))]
    $Content/Header/Gold.text="Золото: %d"%int(player.get("gold",0))
    $Content/Header/Crystals.text="Кристаллы: %d"%int(player.get("crystals",0))
    $Content/Header/Score.text="%d очк. • %d убийств • %d побед"%[int(player.get("score",0)),int(player.get("kills",0)),int(player.get("wins",0))]
    var status:="Наблюдает" if player.get("spectating",false) else ("Выбыл" if player.get("eliminated",false) else "В игре")
    var vulnerability: Dictionary=player.get("vulnerability",{})
    status+=" • Попаданий: %d • Отбрасывание ×%.1f"%[int(vulnerability.get("hits",0)),float(vulnerability.get("multiplier",1))]
    $Content/Status.text=status+"  •  Способности: активные со своей клавишей; изученные вне панели — «Запас»; серые — не изучены."
    for id in Network.game_config.get("ability_files",catalog.keys()):
        if not catalog.has(id):continue
        var tile: Node=$Content/Abilities.get_node_or_null(str(id))
        if not tile:
            tile=TILE.instantiate()
            tile.name=str(id)
            $Content/Abilities.add_child(tile)
        tile.configure(id,catalog[id],player)
