extends PanelContainer
const BRANCH=preload("res://ui/Shop/UpgradeBranch.tscn")
const Text = preload("res://ui/Abilities/ability_text.gd")
const Tooltip=preload("res://ui/Shop/upgrade_tooltip.gd")
const Upgrades = preload("res://Shared/ability_upgrades.gd")
signal buy_requested(id: String, branch: String)
signal equip_requested(id: String, slot: int)
var ability_id:=""
var current_slot:=-1
var selected_slot:=1
var branch_ids: Array[String]=[]
@onready var purchase: Button=$Content/Header/Purchase
func _ready() -> void:
    purchase.pressed.connect(func(): buy_requested.emit(ability_id,""))
    $Content/EquipRow/Equip.pressed.connect(func(): equip_requested.emit(ability_id,selected_slot))
    $Content/EquipRow/Remove.pressed.connect(func(): equip_requested.emit("",current_slot))
func _upgrade(index: int) -> void:
    if index<branch_ids.size(): buy_requested.emit(ability_id,branch_ids[index])
func configure(id: String, definition: Dictionary, account: Dictionary, target_slot: int = 1) -> void:
    ability_id=id
    selected_slot=clampi(target_slot,1,5)
    var level:=int(account.get("levels",{}).get(id,0))
    var levels: Array=definition["levels"]
    var points: Dictionary=account.get("upgrades",{}).get(id,{})
    var current:=Upgrades.build(definition,maxi(1,level),points)
    $Content/Header/Icon.texture=load("res://Art/Abilities/%s.png"%definition["icon"])
    $Content/Header/Icon.modulate=Color(definition["color"])
    current_slot=account.get("loadout",[]).find(id)
    var location:=" • в запасе" if level>0 and current_slot<0 else ""
    $Content/Header/Title.text="%s • %s%s"%[definition["name"],"Ур. %d/10"%level if level>0 else "Не изучено",location]
    purchase.tooltip_text=Tooltip.ability_text(definition)
    purchase.visible=level==0
    purchase.text="Изучить • %d G"%int(levels[0]["cost"])
    purchase.disabled=int(account.get("gold",0))<int(levels[0]["cost"])
    $Content/Description.text=preload("res://Shared/ability_input.gd").label(definition)+"\n"+str(definition["description"])
    $Content/Stats.text=Text.display_stats(definition,current)+" • Каст: %s с"%definition.get("cast_time",0)
    $Content/Upgrades.visible=level>0
    branch_ids.clear()
    var summary:=PackedStringArray()
    var branches: Array=definition.get("upgrade_branches",[])
    while $Content/Upgrades.get_child_count()>branches.size():
        var extra: Node=$Content/Upgrades.get_child(-1)
        $Content/Upgrades.remove_child(extra)
        extra.queue_free()
    for i in range(branches.size()):
        var holder: Node=$Content/Upgrades.get_node_or_null("Branch%d"%i)
        if not holder:
            holder=BRANCH.instantiate()
            holder.name="Branch%d"%i
            $Content/Upgrades.add_child(holder)
            holder.get_node("Buy").pressed.connect(_upgrade.bind(i))
        var branch: Dictionary=branches[i]
        branch_ids.append(branch["id"])
        var spent:=int(points.get(branch["id"],0))
        summary.append("%s: %d"%[branch["name"],spent])
        holder.get_node("Label").text="%s • %d очк."%[branch["name"],spent]
        var button: Button=holder.get_node("Buy")
        var cost:=int(levels[mini(level,levels.size()-1)]["cost"])
        var next_stats:=Upgrades.preview(definition,level,points,branch["id"])
        var changes:=PackedStringArray()
        for field in branch["fields"]:
            if current.has(field) and next_stats.has(field) and current[field]!=next_stats[field]:changes.append("%s → %s"%[snappedf(float(current[field]),.01),snappedf(float(next_stats[field]),.01)])
        button.text=("%s • %d G"%[" / ".join(changes),cost]) if level<10 else "Уровень 10 — максимум"
        button.disabled=level>=10 or int(account.get("gold",0))<cost
        button.tooltip_text=Tooltip.branch_text(definition,branch,level,points)
        holder.get_node("Label").tooltip_text=button.tooltip_text
    $Content/NextStats.visible=level>0
    $Content/NextStats.text="Распределение: "+", ".join(summary)+". Каждое улучшение усиливает выбранную ветку."
    $Content/EquipRow.visible=level>0 and id!="shove"
    var key:=Text.slot_label(selected_slot)
    $Content/EquipRow/Equip.text="Уже в %s"%key if current_slot==selected_slot else "Поставить в %s"%key
    $Content/EquipRow/Equip.disabled=current_slot==selected_slot
    var loadout: Array=account.get("loadout",["shove","","","","",""])
    var old:=str(loadout[selected_slot])
    $Content/EquipRow/Target.text="Заменит: %s"%Network.ability_catalog.get(old,{}).get("name","свободный слот")
    $Content/EquipRow/Remove.visible=current_slot>=1
    if current_slot>=1: $Content/EquipRow/Remove.text="Снять с %s"%Text.slot_label(current_slot)
