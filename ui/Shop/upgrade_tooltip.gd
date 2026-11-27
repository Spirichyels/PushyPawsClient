extends RefCounted
const Upgrades=preload("res://Shared/ability_upgrades.gd")
const NAMES={"count":"Двойники","slide_bonus":"Прибавка скорости скольжения","slow_percent":"Замедление","slow_duration":"Время замедления","body_size":"Размер корпуса ×","trigger_radius":"Радиус срабатывания","damage":"Урон","burn_duration":"Длительность горения","burn_damage":"Горение за тик","heal":"Лечение за тик","knockback":"Отбрасывание","cooldown":"КД","range":"Дальность","radius":"Радиус","width":"Ширина","duration":"Длительность","pull_speed":"Притягивание","chain_range":"Дальность перескока","jumps":"Ударов","projectile_speed":"Скорость полёта"}
static func fields_text(stats: Dictionary,fields: Array) -> String:
    var values:=PackedStringArray()
    for field in fields:
        if not stats.has(field):continue
        var unit: String=" с" if field in ["cooldown","duration","burn_duration","slow_duration"] else " м" if field in ["range","radius","width","chain_range","trigger_radius"] else " м/с" if field in ["pull_speed","projectile_speed"] else "%" if field in ["slide_bonus","slow_percent"] else ""
        values.append("%s: %s%s"%[NAMES.get(field,field),snappedf(float(stats[field]),.01),unit])
    return "; ".join(values)
static func branch_text(definition: Dictionary,branch: Dictionary,level: int,allocation: Dictionary) -> String:
    var levels: Array=definition["levels"]
    var spent: int=int(allocation.get(branch["id"],0))
    var maximum: int=mini(levels.size()-1,spent+maxi(0,10-maxi(1,level)))
    var lines:=PackedStringArray(["%s — %s"%[definition["name"],branch["name"]],"Все ступени этой ветки:"])
    for points in range(levels.size()):
        var stats: Dictionary=Upgrades.build(definition,points+1,{branch["id"]:points})
        var mark: String=" ← сейчас" if points==spent else " ← следующее" if points==spent+1 and maximum>spent else ""
        if points>maximum:mark=" • выше лимита текущего билда"
        lines.append("%d очк. — %s%s"%[points,fields_text(stats,branch["fields"]),mark])
    lines.append("\nОбщий максимум: 10 уровней, 9 улучшений на все ветки вместе.")
    if level<10:
        lines.append("Следующая покупка: %d G. Ещё можно вложить сюда %d очк."%[int(levels[mini(maxi(1,level),levels.size()-1)]["cost"]),maximum-spent])
    else:lines.append("Достигнут общий уровень 10.")
    return "\n".join(lines)
static func ability_text(definition: Dictionary) -> String:
    var lines:=PackedStringArray([str(definition["name"]),preload("res://Shared/ability_input.gd").label(definition),"Все значения по ступеням (0 — база, 9 — вся прокачка в одну ветку):"])
    for branch in definition.get("upgrade_branches",[]):
        lines.append("\n"+str(branch["name"]))
        for field in branch["fields"]:
            var values:=PackedStringArray()
            for n in range(definition["levels"].size()):
                var stats: Dictionary=Upgrades.build(definition,n+1,{branch["id"]:n})
                values.append(str(snappedf(float(stats.get(field,0)),.01)))
            lines.append("%s: %s"%[NAMES.get(field,field)," → ".join(values)])
    lines.append("\nВсего девять улучшений. Значения разных веток не растут одновременно.")
    return "\n".join(lines)
