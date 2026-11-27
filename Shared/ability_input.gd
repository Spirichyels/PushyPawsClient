extends RefCounted
const AIM_LABELS={"self":"На себя","self_area":"Вокруг себя · кольцо","horizontal":"Направленная · горизонталь","direction_3d":"Направленная · 3D","surface":"По поверхности","unit":"По цели"}
static func spec(definition: Dictionary) -> Dictionary:
    return definition.get("cast_input",{})
static func label(definition: Dictionary) -> String:
    var input: Dictionary=spec(definition)
    return str(AIM_LABELS.get(input.get("aim",""),"Не указан тип"))+" · "+("Сразу по клавише" if input.get("activation")=="press" else "Подтверждение ЛКМ")+(" · Падение сверху" if definition.get("trajectory")=="vertical_drop" else "")
static func valid(definition: Dictionary) -> bool:
    var input: Dictionary=spec(definition)
    if not input.get("aim","") in AIM_LABELS or not input.get("activation","") in ["press","confirm"]:return false
    if input["aim"] in ["self","self_area"]:return definition.get("targeting")=="self" and input["activation"]=="press" and not definition.get("unit_targeting",false)
    if input["aim"] in ["horizontal","direction_3d"]:return definition.get("targeting") in ["direction","forward"] and bool(definition.get("aim_3d",false))==(input["aim"]=="direction_3d")
    return input["activation"]=="confirm" and (definition.get("targeting") in ["area","point"] if input["aim"]=="surface" else definition.get("targeting")=="unit")
