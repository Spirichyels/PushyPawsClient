extends RefCounted
const CHUNK=16000
const LIMIT=2097152
var sequence:=0
var pending: Dictionary={}
func encode(data: PackedByteArray) -> Array[PackedByteArray]:
    sequence+=1
    var compressed: PackedByteArray=data.compress(FileAccess.COMPRESSION_GZIP)
    var count: int=maxi(1,ceili(compressed.size()/float(CHUNK)))
    var out: Array[PackedByteArray]=[]
    for index in range(count):
        var chunk: PackedByteArray=compressed.slice(index*CHUNK,mini(compressed.size(),(index+1)*CHUNK))
        out.append(JSON.stringify({"m":sequence,"i":index,"n":count,"d":Marshalls.raw_to_base64(chunk)}).to_utf8_buffer())
    return out
func feed(peer: int,packet: PackedByteArray) -> PackedByteArray:
    if packet.size()>24000:return PackedByteArray()
    var value: Variant=JSON.parse_string(packet.get_string_from_utf8())
    if value is not Dictionary:return PackedByteArray()
    var count: int=int(value.get("n",0));var index: int=int(value.get("i",-1))
    if count<1 or count>128 or index<0 or index>=count or not value.get("d",null) is String:return PackedByteArray()
    var key: String=str(peer)+":"+str(value.get("m",-1))
    for old in pending.keys():
        if Time.get_ticks_msec()-int(pending[old]["time"])>5000:pending.erase(old)
    if not pending.has(key):
        if pending.size()>128:return PackedByteArray()
        pending[key]={"count":count,"time":Time.get_ticks_msec(),"chunks":{}}
    var record: Dictionary=pending[key]
    if count!=int(record["count"]):pending.erase(key);return PackedByteArray()
    record["chunks"][index]=Marshalls.base64_to_raw(value["d"])
    if record["chunks"].size()!=count:return PackedByteArray()
    var joined:=PackedByteArray()
    for n in range(count):
        joined.append_array(record["chunks"][n])
        if joined.size()>LIMIT:pending.erase(key);return PackedByteArray()
    pending.erase(key)
    return joined.decompress_dynamic(LIMIT,FileAccess.COMPRESSION_GZIP)
