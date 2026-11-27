extends Node3D
const IDLE:=&"Idle"
const WALK:=&"Walk"
const RUN:=&"Run"
const SHOVE:=&"ShoveTwoHands"
const DEATH:=&"Death"
const GESTURE=preload("res://Presentation/cast_gesture.gd")
@export var death_animation: Animation
@onready var appearance: Node3D=$Appearance
@onready var player_name: Label3D=$Nameplate/PlayerName
@onready var health_bar: Label3D=$Nameplate/HealthBar
var animation: AnimationPlayer
var rig: Node3D
var gesture: Node=GESTURE.new()
var latest: Dictionary={}
var packet_age:=0.0
var death_active:=false
func _ready() -> void:
    add_child(gesture)
    appearance.model_changed.connect(_bind_model)
    _bind_model(appearance.current_model)
func _bind_model(model: Node3D) -> void:
    animation=model.get_node("AnimationPlayer");rig=model.get_node("metarig")
    animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    gesture.bind(model);death_active=false
    for clip in [IDLE,WALK,RUN]:animation.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
    var library: AnimationLibrary=animation.get_animation_library(&"")
    if death_animation and not library.has_animation(DEATH):library.add_animation(DEATH,death_animation)
    animation.play(IDLE)
func apply_pose(data: Dictionary) -> void:
    latest=data.duplicate(true);packet_age=0
    appearance.set_skin(str(data.get("skin","classic")),Color(str(data["skin_color"])) if data.has("skin_color") else Color.TRANSPARENT)
    player_name.text=str(data.get("name","Игрок"))
    var maximum: float=float(data.get("max_health",Network.match_state.get("max_health",100)))
    var health: float=clampf(float(data.get("health",100)),0,maximum)
    var bars: int=clampi(ceili(health/maximum*10),0,10)
    health_bar.text="▰".repeat(bars)+"▱".repeat(10-bars)+"  %.1f/%d"%[health,int(maximum)]
    health_bar.modulate=Color("#a7e28b") if health>maximum*.3 else Color("#ff967e")
func _process(delta: float) -> void:
    if latest.is_empty() or not animation:return
    packet_age+=delta
    var death_time: float=float(latest.get("death",-1))
    gesture.clear()
    $Nameplate/CastInfo.hide();$Nameplate/CastIcon.hide()
    if death_time>=0:
        if animation.has_animation(DEATH):_play_at(DEATH,minf(death_time+packet_age,animation.get_animation(DEATH).length))
        else:
            _play_at(IDLE,0);rig.rotation.z=smoothstep(0,.35,death_time+packet_age)*PI*.5
        death_active=true;return
    if death_active:death_active=false;rig.rotation.z=0
    var cast: Dictionary=latest.get("casting",{})
    var phase: String=cast.get("phase","")
    var elapsed: float=float(cast.get("elapsed",0))+packet_age
    var duration: float=maxf(.01,float(cast.get("duration",1)))
    if phase in ["casting","channel","released"] and elapsed<=duration+.05:
        var progress: float=clampf(elapsed/duration,0,1)
        var skill: String=cast.get("ability","shove")
        var release: bool=phase=="released"
        _play_at(SHOVE,1.3+.36*progress if release else 1.3*progress)
        gesture.apply(skill,progress,release)
        if not release:
            var definition: Dictionary=Network.ability_catalog.get(skill,{})
            var filled: int=int(progress*12)
            $Nameplate/CastInfo.text=str(definition.get("name",skill))+"\n"+"━".repeat(filled)+"─".repeat(12-filled)
            $Nameplate/CastInfo.modulate=Color(cast.get("color","#ffffff"))
            $Nameplate/CastInfo.show()
            var icon: String=str(definition.get("icon",""))
            if not icon.is_empty():$Nameplate/CastIcon.texture=load("res://Art/Abilities/%s.png"%icon);$Nameplate/CastIcon.show()
        return
    var clip: StringName={"walk":WALK,"run":RUN}.get(latest.get("gait",""),IDLE)
    if animation.current_animation!=clip:animation.play(clip,.12)
    animation.advance(delta)
func _play_at(clip: StringName,time: float) -> void:
    if animation.current_animation!=clip:animation.play(clip,0,0)
    animation.seek(time,true)
