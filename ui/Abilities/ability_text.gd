extends RefCounted
static func slot_label(index: int) -> String:
    return Preferences.binding_label(index)
static func number(value: float) -> String:return str(snappedf(value,.01))
static func stats_text(stats: Dictionary) -> String:
    var parts:=PackedStringArray()
    if float(stats.get("damage",0))>0:
        parts.append("Урон: "+number(float(stats["damage"])))
    if float(stats.get("heal",0))>0:
        var total: float=float(stats["heal"])*float(stats.get("duration",4))/float(stats.get("tick_interval",1))
        parts.append("Лечение: %s HP за %s с (%s HP за тик)"%[number(total),stats.get("duration",4),number(float(stats["heal"]))])
    if float(stats.get("knockback",0))>0:
        var units: float=float(Network.game_config.get("knockback",{}).get("units_per_meter",100))
        parts.append("Толчок: %s (≈ %s м × уязвимость цели)"%[number(float(stats["knockback"])),number(float(stats["knockback"])/units)])
    parts.append("КД: %s с"%stats.get("cooldown",0))
    for key in ["range","length","radius","width","duration"]:
        if float(stats.get(key,0))>0:
            parts.append("%s: %s %s"%[{"range":"Дальность","length":"Длина полосы","radius":"Радиус","width":"Ширина","duration":"Длительность"}[key],number(float(stats[key])),"с" if key=="duration" else "м"])
    if stats.has("arc_degrees"):parts.append("Сектор: %s°"%stats["arc_degrees"])
    if stats.has("projectile_speed"):parts.append("Полёт: %s м/с"%stats["projectile_speed"])
    if stats.has("projectile_radius"):parts.append("Ширина снаряда: %s м"%number(float(stats["projectile_radius"])*2))
    if stats.has("follow_duration"):parts.append("Удержание рядом: %s с"%number(float(stats["follow_duration"])))
    if stats.has("pull_speed"):parts.append("Подтягивание: %s м/с"%stats["pull_speed"])
    if stats.has("slide_bonus"):parts.append("Скорость скольжения: +%d%%"%int(stats["slide_bonus"]))
    if stats.has("slow_duration"):parts.append("Время замедления: %s с"%number(float(stats["slow_duration"])))
    if stats.has("slow_percent"):parts.append("Замедление: %d%%"%int(stats["slow_percent"]))
    if stats.has("count"):parts.append("Двойников: %d"%int(stats["count"]))
    if stats.has("body_size"):parts.append("Размер мины ×"+number(float(stats["body_size"])))
    if stats.has("jumps"):parts.append("Ударов: %s"%stats["jumps"])
    if stats.has("slow_factor"):parts.append("Замедление: %d%%"%roundi((1-float(stats["slow_factor"]))*100))
    var text: String=" · ".join(parts)
    if stats.has("burn_duration"):
        text+="\nГорение: %s урона каждые %s с, длительность %s с"%[number(float(stats["burn_damage"])),stats["burn_interval"],stats["burn_duration"]]
    if stats.has("tick_interval") and float(stats.get("damage",0))>0:text+=" · Урон каждые %s с"%stats["tick_interval"]
    return text

static func display_stats(definition: Dictionary,stats: Dictionary) -> String:
    var display: Dictionary=stats.duplicate()
    if definition.get("id")=="cat_decoy":
        return stats_text(display)+" · Срабатывает в пределах "+number(float(stats["trigger_radius"]))+" м"
    if definition.get("cast_input",{}).get("aim") in ["self","self_area"]:display.erase("range")
    return stats_text(display)
