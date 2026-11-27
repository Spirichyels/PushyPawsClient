extends Node
var process_id: int=-1
var token:=""
var starting:=false
var ready_path:=""
func executable_candidates(base: String,windows: bool) -> Array[String]:
    var result: Array[String]=[]
    for folder in ["server","", "pushy-paws-server"]:
        for filename in (["pushy-paws-server.exe","Pushy Paws Server.exe"] if windows else ["pushy-paws-server.x86_64","Pushy Paws Server.x86_64"]):result.append(base.path_join(folder).path_join(filename))
    return result
func start(port: int,map_id: String,rounds: int) -> bool:
    if starting or OS.has_feature("android") or OS.has_feature("web"):return false
    stop();starting=true
    token=Crypto.new().generate_random_bytes(8).hex_encode()
    ready_path=ProjectSettings.globalize_path("user://server-ready-"+token+".json")
    var executable: String=""
    var args:=PackedStringArray(["--headless","--","--port",str(port),"--map",map_id,"--rounds",str(rounds),"--player-hosted","--room-token",token,"--ready-file",ready_path])
    args.append_array(["--map-dir",ProjectSettings.globalize_path("user://custom_maps")])
    if OS.has_feature("editor"):
        executable=OS.get_executable_path()
        var root: String=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir().path_join("pushy-paws-server")
        args=PackedStringArray(["--headless","--path",root])+args.slice(1)
    else:
        for path in executable_candidates(OS.get_executable_path().get_base_dir(),OS.has_feature("windows")):
            if FileAccess.file_exists(path):executable=path;break
    if executable.is_empty():
        starting=false;Network.show_notice("Не найден сервер. Положи Pushy Paws Server.exe или pushy-paws-server.exe в папку server рядом с клиентом.")
        return false
    process_id=OS.create_process(executable,args)
    var started: int=process_id
    var deadline: int=Time.get_ticks_msec()+15000
    while started>0 and process_id==started and Time.get_ticks_msec()<deadline and OS.is_process_running(started):
        if FileAccess.file_exists(ready_path):
            var state: Variant=JSON.parse_string(FileAccess.get_file_as_string(ready_path))
            if state is Dictionary and str(state.get("room_token",""))==token:
                DirAccess.remove_absolute(ready_path);starting=false;return true
        await get_tree().create_timer(.05).timeout
    if process_id==started:stop()
    starting=false;Network.show_notice("Сервер не запустился. Проверь свободен ли порт и импортирован ли проект сервера в Godot.")
    return false
func stop() -> void:
    if process_id>0 and OS.is_process_running(process_id):OS.kill(process_id)
    process_id=-1
    if not ready_path.is_empty() and FileAccess.file_exists(ready_path):DirAccess.remove_absolute(ready_path)
func _exit_tree() -> void:stop()
