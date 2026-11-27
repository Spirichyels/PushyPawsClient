extends Node

const MapDocument = preload("res://Maps/Authored/map_document.gd")
const SkinCatalog = preload("res://Skins/skin_catalog.gd")
const Catalog = preload("res://Shared/catalog.gd")
const PLAYER_SCENE := preload("res://scenes/Player/player.tscn")
const SERVER_URL := "ws://127.0.0.1:8000/ws"
const PROTOCOL := 21
var BUILD := "Paws %s" % ProjectSettings.get_setting("application/config/version")
const Address=preload("res://Client/connection_address.gd")
var bot_difficulty:="normal"
var bot_batch:=1

var ws := WebSocketPeer.new()
var spectator: Node
var match_flow: Node
var room_menu: Node
var touch_controls: Node
var steam_rooms: Node
var connection_enabled:=false
var expected_host_token:=""
var ping_ms:=0
var ping_clock:=0.0
var latest_snapshot: Dictionary={}
var received_map_id := ""
var received_map: Dictionary = {}
var server_build := ""
var last_connection_error := ""
var connected := false
var my_id := -1
var my_uid := ""
var players: Dictionary[int, Node3D] = {}
var local_player: Node3D
var window_id := "default"
var player_name := ""
var match_state := {}
var hud: CanvasLayer
var ability_ui: CanvasLayer
var cast_presentation: Node
var effects_view: Node3D
var ability_catalog := Catalog.abilities()
var game_config := Catalog.game()
var skin_catalog := SkinCatalog.all()
var skin_config := SkinCatalog.config()
var server_url := SERVER_URL
var retry_remaining := 0.0
var closed_reported := false
var compatibility_error := false
var auto_ready := false
var connection_elapsed := 0.0

func _ready() -> void:
	call_deferred("_setup_game")

func _setup_game() -> void:
	await get_tree().process_frame
	var scene := get_tree().current_scene
	if scene == null or not scene.has_node("AbilityHUD"):
		get_tree().change_scene_to_file("res://scenes/Game/Game.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		scene = get_tree().current_scene
	if scene == null or not scene.has_node("AbilityHUD"):
		push_error("Game scene is missing AbilityHUD")
		return
	spectator=scene.get_node("Spectator")
	match_flow=scene.get_node("MatchFlow")
	room_menu=scene.get_node("RoomMenu")
	touch_controls=scene.get_node("TouchControls")
	steam_rooms=scene.get_node("SteamRooms")
	hud = scene.get_node("MatchHud")
	ability_ui = scene.get_node("AbilityHUD")
	effects_view = scene.get_node("AbilityEffects")
	cast_presentation=scene.get_node("CastPresentation")
	hud.ready_requested.connect(send_ready)
	ability_ui.show_snapshot({})
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	window_id = _argument(args, "--window-id", "default")
	player_name = _argument(args, "--name", Preferences.player_name)
	server_url = _argument(args, "--server-url", SERVER_URL)
	auto_ready = "--auto-ready" in args
	if not FileAccess.file_exists(_uid_path()):
		for legacy in ["Pushy Paws Client - Skins r6", "Pushy Paws Client - Arena r7"]:
			var old_path := OS.get_user_data_dir().get_base_dir().path_join(legacy).path_join(_uid_path().get_file())
			if FileAccess.file_exists(old_path):
				DirAccess.copy_absolute(old_path, ProjectSettings.globalize_path(_uid_path()))
				break
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_title("Pushy Paws Client — "+BUILD)
	var file := FileAccess.open(_uid_path(), FileAccess.READ)
	if file:
		my_uid = file.get_as_text().strip_edges()
	room_menu.initialize()
	if auto_ready or "--server-url" in args:
		connection_enabled=true
		_connect_to_server()
	else:room_menu.show_launcher()

func _connect_to_server() -> void:
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size=8388608;ws.outbound_buffer_size=262144
	closed_reported = false
	connection_elapsed = 0.0
	last_connection_error = ""
	hud.show_connection_status("Подключение к %s · %s…" % [server_url, BUILD])
	var err := ws.connect_to_url(server_url)
	if err != OK:
		last_connection_error = "Не удалось открыть соединение: %s" % error_string(err)
		_connection_closed()

func _connection_closed() -> void:
	connection_enabled=false
	if connected:
		connected=false
		_clear_session()
	if room_menu:room_menu.show_launcher()
	if not closed_reported:
		closed_reported=true
		if not compatibility_error:
			hud.show_connection_status("Соединение с %s закрыто.\n%sНажми «Подключиться», когда сервер будет готов." % [server_url,last_connection_error+". " if not last_connection_error.is_empty() else ""])

func _process(delta: float) -> void:
	if not hud or compatibility_error or not connection_enabled:
		return
	if steam_rooms and steam_rooms.is_client():
		steam_rooms.poll_client()
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not connected:
				connected = true
				_send_action({"type": "new", "name": player_name} if my_uid.is_empty() else {"type": "restore", "uid": my_uid, "name": player_name})
			ping_clock+=delta
			if ping_clock>1:
				ping_clock=0
				_send_action({"type":"ping","stamp":Time.get_ticks_msec()})
			while ws.get_available_packet_count() > 0:
				var packet := ws.get_packet()
				var parser := JSON.new()
				if parser.parse(packet.get_string_from_utf8()) != OK or parser.data is not Dictionary:
					continue
				_handle_packet(parser.data)
		WebSocketPeer.STATE_CLOSED:
			_connection_closed()

		WebSocketPeer.STATE_CONNECTING:
			connection_elapsed += delta
			if connection_elapsed > 8.0:
				last_connection_error = "Сервер не ответил за 8 секунд"
				ws.close()
				_connection_closed()

func _handle_packet(msg: Dictionary) -> void:
	match msg.get("type"):
		"kicked":
			disconnect_room()
			show_notice(str(msg.get("message","Хост исключил тебя из комнаты.")))
		"pong":
			ping_ms=maxi(0,Time.get_ticks_msec()-int(msg.get("stamp",Time.get_ticks_msec())))
		"notice":
			show_notice(str(msg.get("message","")))
		"host_left":
			disconnect_room()
			show_notice("Хост вышел. Матч завершён.")
		"assign_id":
			if not expected_host_token.is_empty() and str(msg.get("room_token",""))!=expected_host_token:
				disconnect_room()
				show_notice("Порт уже используется другой комнатой. Выбери другой порт.")
				return
			server_build = str(msg.get("build", "неизвестная сборка"))
			if int(msg.get("protocol", 0)) != PROTOCOL:
				compatibility_error = true
				ws.close()
				hud.show_connection_status("Версии не совпадают: клиент %s (протокол %d), сервер %s (протокол %d).\nЗапусти клиент и сервер из одного архива." % [BUILD, PROTOCOL, server_build, int(msg.get("protocol", 0))])
				return
			ability_catalog = msg.get("catalog", {})
			game_config = msg.get("game_config", {})
			skin_catalog = msg.get("skin_catalog", SkinCatalog.all())
			skin_config = msg.get("skin_config", SkinCatalog.config())
			_assign_player(int(msg["id"]), msg["uid"])
			print(BUILD+": connected to ",server_url,"; server=",server_build,"; protocol=",PROTOCOL,"; abilities=", ability_catalog.size())
		"map_definition":
			if my_id == -1 or compatibility_error or msg.get("document") is not Dictionary:
				return
			var id := str(msg.get("id",""))
			var data := MapDocument.definition(id,msg["document"])
			if not data.is_empty():
				received_map_id = id
				received_map = data
		"state":
			if my_id == -1 or compatibility_error:
				return
			var previous_phase: String = match_state.get("phase", "")
			latest_snapshot=msg
			match_state = msg.get("match", {})
			if previous_phase != match_state.get("phase", ""):
				print(BUILD+": ", msg.get("map", ""), "; phase=", match_state.get("phase", ""))
			var scene := get_tree().current_scene
			if scene == null or not scene.has_node("ArenaMap"):
				return
			var arena := scene.get_node("ArenaMap")
			var id := str(msg.get("map","GrassLava"))
			if MapDocument.valid_id(id):
				if received_map_id != id:
					return
				if arena.map_id != id or not is_same(arena.definition.get("document"),received_map["document"]):
					arena.load_map(id,received_map)
					received_map["document"] = arena.definition["document"]
			else:
				received_map_id = ""
				received_map = {}
				arena.load_map(id,msg.get("map_data",{}))
			arena.apply_state(msg.get("arena",{}))
			_update_players(msg["players"])
			hud.show_match(match_state, my_id)
			ability_ui.show_snapshot(msg)
			effects_view.update_snapshot(msg)
			scene.get_node("CombatPresentation").update_snapshot(msg)
			cast_presentation.receive(msg,my_id)
			room_menu.show_snapshot(msg)
			match_flow.show_snapshot(msg)
			spectator.update_snapshot(msg)
			if auto_ready and not match_state.get("match_over",false) and match_state.get("phase") in ["waiting","results"]:
				send_ready(true)

func _argument(args: PackedStringArray, flag: String, fallback: String = "") -> String:
	var index := args.find(flag)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		send_ready()

func _uid_path() -> String:
	return "user://player_uid_%s.txt" % window_id


func _assign_player(id: int, uid: String) -> void:
	my_id = id
	my_uid = uid
	var file := FileAccess.open(_uid_path(), FileAccess.WRITE)
	if file:
		file.store_string(my_uid)
		file.close()


func _update_players(state: Dictionary) -> void:
	var previous_local := local_player
	local_player = null
	var current_scene := get_tree().current_scene
	for id in players.keys():
		if not state.has(str(id)):
			players[id].queue_free()
			players.erase(id)

	for key in state:
		var id := int(key)
		var data: Dictionary = state[key]
		if not players.has(id):
			var avatar := PLAYER_SCENE.instantiate() as Node3D
			players[id] = avatar
			avatar.get_node("TargetBody").set_meta("player_id",id)
			current_scene.add_child(avatar)
		var avatar := players[id]
		if id == my_id and match_state.get("phase") in ["playing","countdown"] and data.get("death", -1.0) < 0.0:
			local_player = avatar
		avatar.apply_server_state(data)

	if local_player != previous_local:
		if local_player:
			local_player.activate_camera()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Preferences.touch_enabled() or ability_ui.shop_open else Input.MOUSE_MODE_CAPTURED
		else:
			if is_instance_valid(previous_local) and is_instance_valid(match_flow) and not match_state.is_empty():
				match_flow.freeze_camera(previous_local.camera_3d)
			else:(current_scene.get_node("OverviewCamera") as Camera3D).make_current()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func can_play() -> bool:
	return local_player != null and match_state.get("phase") == "playing"


func send_ready(from_intermission: bool=false) -> void:
	if not from_intermission and ability_ui and (ability_ui.shop.visible or ability_ui.skin_menu.visible or ability_ui.player_table.visible):
		return
	if my_id != -1 and not match_state.is_empty() and match_state.get("phase") in ["waiting","results"] and bool(match_state.get("can_ready",true)):
		_send_action({"type": "ready", "round": match_state["round"]})


func cancel_cast() -> void:
	_send_action({"type":"cast_cancel"})

func send_cast(ability: String, target: Vector3,target_id: int=-1,direction: Vector3=Vector3.ZERO) -> void:
	if can_play():
		var command:={"type": "cast", "ability": ability, "target": [target.x, target.y, target.z]}
		if target_id!=-1:command["target_id"]=target_id
		if not direction.is_zero_approx():command["direction"]=[direction.x,direction.y,direction.z]
		_send_action(command)

func add_bot(difficulty: String="") -> void:
	_send_action({"type":"bot_add","difficulty":bot_difficulty if difficulty.is_empty() else difficulty,"count":bot_batch})
func remove_bot() -> void:
	_send_action({"type":"bot_remove"})

func buy_skin(skin: String) -> void:
	_send_action({"type": "skin_buy", "skin": skin})

func equip_skin(skin: String) -> void:
	_send_action({"type": "skin_equip", "skin": skin})

func buy_ability(ability: String, branch: String = "") -> void:
	_send_action({"type": "buy", "ability": ability, "branch":branch})

func equip_ability(ability: String, slot: int) -> void:
	_send_action({"type": "equip", "ability": ability, "slot": slot})

func send_input(move_x: float, move_z: float, sprint: bool = true) -> void:
	if can_play():
		_send_action({"type": "move", "x": move_x, "z": move_z, "sprint": sprint})


func send_attack(rot: float,pitch: float=0) -> void:
	if can_play():
		_send_action({"type": "attack", "yaw": rot,"pitch":pitch})


func send_rotation(rot: float,pitch: float=0.0) -> void:
	if can_play():
		_send_action({"type": "rotate", "yaw": rot,"pitch":pitch})


func send_jump() -> void:
	if can_play():
		_send_action({"type": "jump"})


func _send_action(msg: Dictionary) -> void:
	if steam_rooms and steam_rooms.is_client():
		steam_rooms.send_action(msg)
	elif ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(msg))

func connect_address(address: String,port: int,host_token: String="") -> void:
	if connection_enabled:disconnect_room(false)
	Preferences.address=address;Preferences.port=port;Preferences.save()
	var resolved: Dictionary=Address.resolve(address,port,Address.secure_browser())
	if resolved.has("error"):
		show_notice(resolved["error"]);return
	server_url=resolved["url"]
	expected_host_token=host_token
	server_build="";last_connection_error=""
	compatibility_error=false;my_id=-1;connection_enabled=true
	_connect_to_server()
func disconnect_room(stop_server: bool=true) -> void:
	connection_enabled=false
	if steam_rooms:steam_rooms.leave_room()
	ws.close();connected=false
	_clear_session()
	if room_menu:room_menu.show_launcher()
	if stop_server and room_menu:room_menu.get_node("LocalServer").stop()

func _clear_session() -> void:
	received_map_id = ""
	received_map = {}
	my_id=-1;server_build="";match_state.clear();latest_snapshot.clear()
	_update_players({})
	if match_flow:match_flow.reset()
	if spectator:spectator.update_snapshot({})
	if touch_controls:touch_controls.reset_input()
	if ability_ui:ability_ui.disconnected()
	if effects_view:effects_view.update_snapshot({})
	if cast_presentation:cast_presentation.receive({},-1)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func configure_room(map_id: String,rounds: int) -> void:_send_action({"type":"room_config","map":map_id,"rounds":rounds})
func new_match(rounds: int=0) -> void:_send_action({"type":"new_match","rounds":rounds})
func rename_player(value: String) -> void:
	player_name=value.strip_edges().substr(0,24)
	if player_name.is_empty():return
	Preferences.player_name=player_name;Preferences.save()
	_send_action({"type":"rename","name":player_name})
func show_notice(message: String) -> void:
	if room_menu:room_menu.set_status(message)
	if ability_ui:ability_ui.show_notice(message)

func kick_player(id: int) -> void:_send_action({"type":"kick","player_id":id})
