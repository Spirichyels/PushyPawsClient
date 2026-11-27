extends RefCounted

const Composer = preload("res://Maps/TowerClimb/route_composer.gd")
const Catalog = preload("res://Shared/catalog.gd")
const KINDS := ["closed","stairs","parkour","bridge","moving","open","flag"]
const PORTS := [
    Vector3(-16,16.5,0), Vector3(-16,18.5,17), Vector3(2,23.5,17), Vector3(2,26.5,1),
    Vector3(25,27.5,1), Vector3(25,30.5,17), Vector3(42,33.5,17), Vector3(42,40.5,1)]
const COLORS := ["#758899","#8296a1","#7daf9e","#b9956b","#69aab4","#779b83","#c2a36a"]
static var variants: Dictionary = {}

static func definitions() -> Dictionary:
    if variants.is_empty():
        variants = Catalog.read_json("res://Data/Maps/TowerModules.json")
    return variants

static func resolve(data: Dictionary) -> Dictionary:
    if not data.has("module_variants"):
        return data
    var available := definitions()
    if int(data.get("route_version",0))==2:
        if not data.has("route_plan"):
            data["route_plan"] = Composer.compose(int(data.get("route_seed",54703)),available,Composer.vector(data["stages"][0]["to"]))
        if not data["route_plan"].is_empty():
            var terminal: Dictionary = data["route_plan"][-1]
            var flag: Dictionary = available["flag"][int(terminal["variant"])]
            var position := Composer.point(Composer.vector(terminal["from"]),Composer.vector(terminal["to"]),flag["path"][-1])
            data["goal"] = Composer.coords(position)
            data["height"] = position.y-float(data["surface_y"])
            return data
    for kind in KINDS:
        if not available.has(kind) or available[kind].size() < 5:
            data.erase("module_variants")
            return data
        data["module_variants"][kind] = clampi(int(data["module_variants"].get(kind,0)),0,4)
    var stage: Dictionary = available["flag"][data["module_variants"]["flag"]]
    var point := transform(6,stage["path"][-1])
    data["goal"] = [point.x,point.y,point.z]
    return data

static func randomize_selection(data: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
    var next := data.duplicate(true)
    if int(data.get("route_version",0))==2:
        var previous_plan: Array = data.get("route_plan",[])
        for _attempt in range(16):
            next["route_seed"] = Composer.next_seed(int(data.get("route_seed",0)),rng)
            next.erase("route_plan")
            resolve(next)
            if previous_plan.is_empty() or _different_route(previous_plan,data["goal"],next):
                break
        return next
    var previous: Dictionary = data["module_variants"]
    var selection := {}
    for kind in KINDS:
        selection[kind] = rng.randi_range(0,4)
    if selection == previous:
        selection["flag"] = (int(selection["flag"])+1)%5
    next["module_variants"] = selection
    return next

static func forward(index: int) -> Vector3:
    var offset: Vector3 = PORTS[index+1]-PORTS[index]
    offset.y = 0.0
    return offset.normalized()

static func transform(index: int, point: Array) -> Vector3:
    var from: Vector3 = PORTS[index]
    var offset: Vector3 = PORTS[index+1]-from
    var side := Vector3.UP.cross(forward(index))
    return from + side*float(point[0]) + Vector3(offset.x*point[2],offset.y*point[1],offset.z*point[2])


static func _different_route(previous: Array, goal: Array, next: Dictionary) -> bool:
    var plan: Array = next["route_plan"]
    var next_goal: Array = next["goal"]
    var distance := Vector2(float(goal[0])-float(next_goal[0]),float(goal[2])-float(next_goal[2])).length()
    return not plan.is_empty() and previous[0]["kind"]!=plan[0]["kind"] and distance>=12.0
