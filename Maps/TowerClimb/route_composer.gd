extends RefCounted

const TYPES := ["closed","stairs","parkour","bridge","moving","open","arches","balconies","rampart","switchback","crossing"]
const ELEVATION := {"closed":2.0,"stairs":4.0,"parkour":3.0,"bridge":1.0,"moving":3.0,
    "open":2.5,"arches":2.4,"balconies":2.8,"rampart":3.0,"switchback":4.4,"crossing":2.6,"flag":6.0}
const PALETTE := {"closed":"#9385a2","stairs":"#92abb5","parkour":"#72aa96","bridge":"#cda575","moving":"#4e9eac",
    "open":"#83a068","arches":"#ba9085","balconies":"#6c9bb5","rampart":"#ac9293",
    "switchback":"#a392be","crossing":"#8298ac","flag":"#d5b171"}
const MOVES := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const START := Vector2i(1,1)
const SPACING := 28.0
const THROAT := 6.0

static func compose(seed_value: int, variants: Dictionary, entry: Vector3) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var count := rng.randi_range(10,11)
    var cells: Array[Vector2i] = [START]
    if not _walk(cells,count+1,rng):
        return []
    var kinds := TYPES.duplicate()
    _shuffle(kinds,rng)
    if not "moving" in kinds.slice(0,count-1):
        var slot := rng.randi_range(0,count-2)
        kinds[slot] = "moving"
    kinds = kinds.slice(0,count-1)
    kinds.append("flag")
    var plan := []
    var height := entry.y
    for index in range(count):
        var kind: String = kinds[index]
        var a := _anchor(cells[index],entry,height)
        height += float(ELEVATION[kind])
        var b := _anchor(cells[index+1],entry,height)
        var heading := forward(a,b)
        var from := a+heading*THROAT
        var to := b-heading*THROAT
        plan.append({"kind":kind,"variant":rng.randi_range(0,variants[kind].size()-1),
            "from":coords(from),"to":coords(to),"entry":coords(a),"exit":coords(b)})
    return plan

static func forward(a: Vector3,b: Vector3) -> Vector3:
    var offset := b-a
    offset.y = 0
    return offset.normalized()

static func point(a: Vector3,b: Vector3,local: Array) -> Vector3:
    var axis := Vector3.UP.cross(forward(a,b))
    var delta := b-a
    return a+axis*float(local[0])+Vector3(delta.x*local[2],delta.y*local[1],delta.z*local[2])

static func coords(v: Vector3) -> Array:
    return [v.x,v.y,v.z]

static func vector(v: Array) -> Vector3:
    return Vector3(v[0],v[1],v[2])

static func next_seed(old: int, rng: RandomNumberGenerator) -> int:
    var value := rng.randi_range(1,2147483646)
    return value+1 if value==old else value

static func _walk(cells: Array[Vector2i], count: int, rng: RandomNumberGenerator) -> bool:
    if cells.size() == count:
        return true
    var moves := MOVES.duplicate()
    _shuffle(moves,rng)
    for move in moves:
        if cells.size()==1 and move==Vector2i.UP:
            continue
        var next: Vector2i = cells[-1]+move
        if not Rect2i(0,0,4,3).has_point(next) or next in cells:
            continue
        cells.append(next)
        if _walk(cells,count,rng):
            return true
        cells.pop_back()
    return false

static func _anchor(cell: Vector2i, origin: Vector3, y: float) -> Vector3:
    var delta := cell-START
    return Vector3(origin.x+delta.x*SPACING,y,origin.z+delta.y*SPACING)

static func _shuffle(values: Array, rng: RandomNumberGenerator) -> void:
    for index in range(values.size()-1,0,-1):
        var other := rng.randi_range(0,index)
        var old: Variant = values[other]
        values[other] = values[index]
        values[index] = old
