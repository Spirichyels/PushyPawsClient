extends RefCounted
# A full URL owns its port and path; the separate port is used for bare hosts.
static func resolve(address: String,port: int,secure_page: bool=false) -> Dictionary:
    var value: String=address.strip_edges()
    if value.is_empty() or port<1 or port>65535:return {"error":"Укажи адрес и порт 1–65535."}
    for character in value:
        if character.unicode_at(0)<=32:return {"error":"Адрес не должен содержать пробелы."}
    var url: String=value
    if "://" not in value:
        if "/" in value or "?" in value or "#" in value:return {"error":"Для адреса с путём используй ws:// или wss://."}
        var host: String=value
        if value.begins_with("[") and value.ends_with("]"):host=value.substr(1,value.length()-2)
        if ":" in host:
            if not host.is_valid_ip_address():return {"error":"Для адреса с портом используй полный ws:// или wss:// URL."}
            host="["+host+"]"
        url=("wss://" if secure_page else "ws://")+host+":"+str(port)+"/ws"
    if not (url.begins_with("ws://") or url.begins_with("wss://")):return {"error":"Поддерживаются только ws:// и wss://."}
    if secure_page and not url.begins_with("wss://"):return {"error":"Страница HTTPS требует защищённый адрес wss://."}
    var scheme_end: int=url.find("://")+3
    var authority: String=url.substr(scheme_end).split("/")[0]
    if authority.is_empty() or "@" in authority or "?" in authority or "#" in authority:return {"error":"Некорректный адрес сервера."}
    var hostname: String=authority
    var port_text: String=""
    if authority.begins_with("["):
        var close: int=authority.find("]")
        if close<0 or not authority.substr(1,close-1).is_valid_ip_address():return {"error":"Некорректный IPv6."}
        var tail: String=authority.substr(close+1)
        if not tail.is_empty():
            if not tail.begins_with(":"):return {"error":"Некорректный порт."}
            port_text=tail.substr(1)
        hostname=authority.substr(1,close-1)
    elif ":" in authority:
        if authority.count(":")!=1:return {"error":"IPv6 в URL нужно заключить в []."}
        hostname=authority.get_slice(":",0);port_text=authority.get_slice(":",1)
    if hostname.is_empty():return {"error":"Не указан хост."}
    for character in hostname:
        if not (character.to_lower() in "abcdefghijklmnopqrstuvwxyz0123456789.-:" or character=="_"):return {"error":"Используй IP или домен латиницей."}
    if authority.ends_with(":") or (not port_text.is_empty() and (not port_text.is_valid_int() or int(port_text)<1 or int(port_text)>65535)):return {"error":"Некорректный порт."}
    if "/" not in url.substr(scheme_end):url+="/ws"
    return {"url":url}
static func browser_origin() -> String:
    if not OS.has_feature("web"):return ""
    return str(JavaScriptBridge.eval("window.location.origin",true))
static func secure_browser() -> bool:return browser_origin().begins_with("https://")
static func browser_endpoint() -> String:
    return browser_origin().replace("https://","wss://").replace("http://","ws://")+"/ws"
