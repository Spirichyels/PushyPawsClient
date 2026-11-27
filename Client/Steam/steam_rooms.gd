extends Node
const CODEC=preload("res://Client/Steam/packet_codec.gd")
var steam: Object
var codec: RefCounted=CODEC.new()
var initialized:=false
var lobby_id:=0
var remote_host:=0
var hosting:=false
var bridges: Dictionary={}
var ping_timer:=0.0
var last_packet:=0
func initialize() -> bool:
    if initialized:return true
    if not Engine.has_singleton("Steam"):
        Network.show_notice("Steam-модуль недоступен в этом запуске. Используй готовую ПК-сборку или подключение по IP.")
        return false
    steam=Engine.get_singleton("Steam")
    var app_id: int=int(OS.get_environment("SteamAppId")) if not OS.get_environment("SteamAppId").is_empty() else 480
    var result: Dictionary=steam.call("steamInitEx",app_id,true)
    if int(result.get("status",-1))!=0:
        Network.show_notice("Steam не инициализирован: запусти Steam и войди в аккаунт. "+str(result.get("verbal","")))
        return false
    initialized=true
    _connect_signal("lobby_created",_created)
    _connect_signal("lobby_joined",_joined)
    _connect_signal("lobby_match_list",_listed)
    _connect_signal("join_requested",_join_requested)
    _connect_signal("p2p_session_request",_session_request)
    _connect_signal("lobby_chat_update",_member_update)
    Network.room_menu.content.get_node("SteamStatus").text="Steam: "+str(steam.call("getPersonaName"))+" • тестовый AppID "+str(app_id)
    return true
func _connect_signal(name: String,callback: Callable) -> void:
    if steam.has_signal(name) and not steam.is_connected(name,callback):steam.connect(name,callback)
func create(public: bool) -> void:
    if not initialize():return
    hosting=true;remote_host=0
    steam.call("createLobby",2 if public else 0,16)
func browse() -> void:
    if not initialize():return
    steam.call("addRequestLobbyListStringFilter","pp_game","pushy_paws",0)
    steam.call("addRequestLobbyListStringFilter","pp_protocol",str(Network.PROTOCOL),0)
    steam.call("addRequestLobbyListDistanceFilter",3)
    steam.call("requestLobbyList")
func join(id: int) -> void:
    if not initialize():return
    Network.disconnect_room()
    steam.call("joinLobby",id)
func invite() -> void:
    if initialize() and lobby_id>0:steam.call("activateGameOverlayInviteDialog",lobby_id)
func _created(result: int,id: int) -> void:
    if result!=1:Network.show_notice("Не удалось создать Steam-комнату: "+str(result));return
    lobby_id=id;hosting=true
    steam.call("setLobbyData",id,"pp_game","pushy_paws")
    steam.call("setLobbyData",id,"pp_protocol",str(Network.PROTOCOL))
    steam.call("setLobbyData",id,"name",Network.player_name+" • Pushy Paws")
    steam.call("setLobbyJoinable",id,true)
    Network.show_notice("Steam-комната создана. Можно приглашать друзей.")
func _joined(id: int,_permissions: int,_locked: bool,response: int) -> void:
    if response!=1:Network.show_notice("Не удалось войти в Steam-комнату: "+str(response));return
    lobby_id=id
    var owner: int=int(steam.call("getLobbyOwner",id))
    var own: int=int(steam.call("getSteamID"))
    if owner==own:hosting=true;return
    if str(steam.call("getLobbyData",id,"pp_protocol"))!=str(Network.PROTOCOL):Network.show_notice("Другая версия игры в комнате");leave_room();return
    hosting=false;remote_host=owner;last_packet=Time.get_ticks_msec()
    Network.connection_enabled=true;Network.compatibility_error=false;Network.connected=true;Network.my_id=-1;Network.expected_host_token=""
    var message: Dictionary={"type":"new","name":Network.player_name} if Network.my_uid.is_empty() else {"type":"restore","uid":Network.my_uid,"name":Network.player_name}
    send_action(message)
func _listed(ids: Array) -> void:
    var names: Array=[]
    for id in ids:names.append(str(steam.call("getLobbyData",int(id),"name")))
    Network.room_menu.show_lobbies(ids,names)
func _join_requested(id: int,_friend: int) -> void:join(id)
func _member(id: int) -> bool:
    if lobby_id<=0:return false
    for index in range(int(steam.call("getNumLobbyMembers",lobby_id))):
        if int(steam.call("getLobbyMemberByIndex",lobby_id,index))==id:return true
    return false
func _session_request(id: int) -> void:
    if (hosting and _member(id)) or id==remote_host:steam.call("acceptP2PSessionWithUser",id)
func _member_update(_lobby: int,changed: int,_acting: int,state: int) -> void:
    if state&30:
        if changed==remote_host:
            Network.disconnect_room();Network.show_notice("Хост вышел из Steam-комнаты.")
        if bridges.has(changed):bridges[changed]["peer"].close();bridges.erase(changed)
func is_client() -> bool:return initialized and remote_host>0 and not hosting
func poll_client() -> void:pass
func send_action(message: Dictionary) -> void:
    if is_client():_send(remote_host,JSON.stringify(message).to_utf8_buffer())
func _send(id: int,data: PackedByteArray) -> void:
    for packet in codec.encode(data):steam.call("sendP2PPacket",id,packet,2,0)
func _process(delta: float) -> void:
    if not initialized:return
    steam.call("run_callbacks")
    var packet_size: int=int(steam.call("getAvailableP2PPacketSize",0))
    var count:=0
    while packet_size>0 and count<256:
        var packet: Dictionary=steam.call("readP2PPacket",packet_size,0)
        var peer: int=int(packet.get("remote_steam_id",0))
        var allowed: bool=(hosting and _member(peer)) or peer==remote_host
        if allowed:
            var data: PackedByteArray=codec.feed(peer,packet.get("data",PackedByteArray()))
            if not data.is_empty():_received(peer,data)
        count+=1;packet_size=int(steam.call("getAvailableP2PPacketSize",0))
    for id in bridges.keys():
        var bridge: Dictionary=bridges[id]
        var ws: WebSocketPeer=bridge["peer"];ws.poll()
        if ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
            for message in bridge["queued"]:ws.send_text(message)
            bridge["queued"].clear()
            while ws.get_available_packet_count()>0:_send(int(id),ws.get_packet())
        elif ws.get_ready_state()==WebSocketPeer.STATE_CLOSED:
            _send(int(id),JSON.stringify({"type":"host_left"}).to_utf8_buffer());bridges.erase(id)
    if is_client():
        ping_timer+=delta
        if ping_timer>1:ping_timer=0;send_action({"type":"ping","stamp":Time.get_ticks_msec()})
        if Time.get_ticks_msec()-last_packet>15000:
            Network.disconnect_room();Network.show_notice("Связь с хостом Steam потеряна.")
func _received(id: int,data: PackedByteArray) -> void:
    if hosting:
        if not bridges.has(id):
            var peer:=WebSocketPeer.new()
            peer.inbound_buffer_size=8388608
            peer.connect_to_url(Network.server_url)
            bridges[id]={"peer":peer,"queued":[]}
        if data.size()<=65536:
            var text: String=data.get_string_from_utf8()
            var message: Variant=JSON.parse_string(text)
            if message is Dictionary and message.get("type","") in ["new","restore"]:
                message["relay_identity"]=str(id)
                message["relay_token"]=Network.expected_host_token
                text=JSON.stringify(message)
            bridges[id]["queued"].append(text)
    elif id==remote_host:
        last_packet=Time.get_ticks_msec()
        var message: Variant=JSON.parse_string(data.get_string_from_utf8())
        if message is Dictionary:Network._handle_packet(message)
func leave_room() -> void:
    for bridge in bridges.values():bridge["peer"].close()
    bridges.clear()
    if initialized and lobby_id>0:steam.call("leaveLobby",lobby_id)
    lobby_id=0;remote_host=0;hosting=false
