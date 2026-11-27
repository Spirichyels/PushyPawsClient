extends Node3D
const SOUND_SOURCE := {"ice_lane":"frost_nova","swap":"blink","reflect_shield":"shield"}
const BURST=preload("res://Presentation/ContactBurst.tscn")
var seen_events: Dictionary={}
var casts: Dictionary={}
var streams: Dictionary={}
var loaded:=false
func _ready() -> void:
    for id in Network.ability_catalog:
        for phase in ["cast","release","impact"]:
            var path: String="res://Presentation/Audio/%s-%s.wav"%[SOUND_SOURCE.get(id,id),phase]
            if ResourceLoader.exists(path):streams[id+"/"+phase]=load(path)
    loaded=true
func _sound(id: String,phase: String,pos: Vector3) -> void:
    if not loaded or not streams.has(id+"/"+phase):return
    var audio:=AudioStreamPlayer3D.new();audio.stream=streams[id+"/"+phase]
    audio.volume_db=-7;audio.unit_size=7;audio.max_distance=65;audio.max_db=0
    add_child(audio);audio.global_position=pos;audio.finished.connect(audio.queue_free);audio.play()
func update_snapshot(snapshot: Dictionary) -> void:
    var actors: Dictionary=snapshot.get("players",{})
    for key in actors:
        var data: Dictionary=actors[key]
        var cast: Dictionary=data.get("casting",{})
        if cast.is_empty():continue
        var phase: String=cast.get("phase","")
        var stamp: String="%s:%s:%s"%[key,cast.get("sequence",0),phase]
        if casts.has(stamp):continue
        casts[stamp]=Time.get_ticks_msec()
        var pos: Array=data["pos"]
        if phase in ["casting","released","channel"]:
            _sound(cast["ability"],"cast" if phase=="casting" else "release",Vector3(pos[0],pos[1]+1,pos[2]))
    for event in snapshot.get("combat_events",[]):
        var id: int=int(event["id"])
        if seen_events.has(id):continue
        seen_events[id]=Time.get_ticks_msec()
        if event["kind"]!="damage":continue
        var ability: String="shove"
        for skill in Network.ability_catalog:
            if Network.ability_catalog[skill]["name"]==event["cause"]:ability=skill;break
        var p: Array=event["pos"];var pos:=Vector3(p[0],p[1],p[2])
        var burst: Node3D=BURST.instantiate();add_child(burst);burst.global_position=pos
        burst.start(Color(Network.ability_catalog.get(ability,{}).get("color","#ffffff")),float(event["value"]))
        _sound(ability,"impact",pos)
    for collection in [seen_events,casts]:
        for key in collection.keys():
            if Time.get_ticks_msec()-int(collection[key])>4000:collection.erase(key)
