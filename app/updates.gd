extends HTTPRequest
## Only the signed, stable Android release is eligible for download.
signal checked(release:Dictionary, problem:String)

# Only the built-in stable channel can serve updates.
const BASE="https://pub-672fc2f648304be28372393659437524.r2.dev/brick-commander/"
const MANIFEST=BASE+"updates/stable.json"
const PACKAGE="org.brickisland.commander"
const PUBLIC_KEY="""-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA2GTIHHL1jYP0fxZke7mA
t29beQFoENmVAYJOGVvk9AShyMqbuVStsOBhvRWkWMUv45C0dAUplObfjYVu8CRS
KnpGb+S6Y9sKG8BgoHaoCs/o6GY+uSH5bRZQy+KuIoEFXpJIdcKkxNNJfTnCz3fO
68YKMjAZicUJkt8rELhU+ubmd5kTBQHBLetEbacicbWiozuYZlGwtas8762wVHyp
BzoTvoLOzPjneptKteA4O4ZpPkmIa4uXd0mrkzYiJ+kE8UnWo7In7FkYy8OYEJw/
jJ+AWEGywH+JhUl3+iL29o3KwGmel0gErnDly8WLHi1FIaj5CiBg4jrFgVp+qt0k
awIDAQAB
-----END PUBLIC KEY-----
"""

const CHANNEL:Dictionary={
	"base_url":BASE, "package_name":PACKAGE,
	"apk_name":"BrickCommander.apk", "public_key":PUBLIC_KEY,
}
const MAX_BODY=16384
var _channel:Dictionary={}

var busy:=false
var available:Dictionary={}

func _init(channel:Dictionary=CHANNEL):
	if not OS.has_feature("web") and _channel_valid(channel):
		_channel=channel.duplicate()
	_channel.make_read_only()

static func _channel_valid(channel:Dictionary)->bool:
	for field in ["base_url","package_name","apk_name","public_key"]:
		if not channel.get(field) is String: return false
	if not _matches(channel.base_url,"\\Ahttps://[A-Za-z0-9.-]+(?:/[A-Za-z0-9._-]+)*/\\z"): return false
	if not _matches(channel.package_name,"\\A[A-Za-z]\\w*(?:\\.[A-Za-z]\\w*)+\\z"): return false
	if not _matches(channel.apk_name,"\\A[A-Za-z0-9_-][A-Za-z0-9_.-]*\\.apk\\z"): return false
	if not channel.public_key.begins_with("-----BEGIN PUBLIC KEY-----"): return false
	return CryptoKey.new().load_from_string(channel.public_key,true)==OK

func supported()->bool:
	return not _channel.is_empty()

func manifest_url()->String:
	return _channel.base_url+"updates/stable.json" if supported() else ""

func download_url()->String:
	if not supported() or available.is_empty(): return ""
	# Validate the cached result again before handing it to another application.
	var release:=parse(JSON.stringify(available).to_utf8_buffer(),_channel)
	return release.url if is_newer(release,version_code()) else ""

static func version()->String:
	return ProjectSettings.get_setting("application/config/version")

static func version_code()->int:
	return ProjectSettings.get_setting("application/config/version_code")

# The stored preference alone never enables a channel.
static func enabled(store:Dictionary)->bool:
	return store.get("auto_update") is bool and store.auto_update

static func due(store:Dictionary,today:String)->bool:
	return enabled(store) and (not store.get("last_check") is String or store.last_check!=today)

func _ready():
	timeout=12
	max_redirects=0
	body_size_limit=MAX_BODY
	accept_gzip=false
	request_completed.connect(_response)

func check():
	if not supported() or busy: return
	busy=true
	var err:=_send(manifest_url())
	if err!=OK: _finish({},"无法连接更新服务，请检查网络后再试。")

func _send(url:String)->Error:
	return request(url,PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))

func cancel():
	if busy:
		busy=false
		cancel_request()

func _response(result:int,status:int,_headers:PackedStringArray,body:PackedByteArray):
	if not supported() or not busy: return
	if result==RESULT_TIMEOUT:
		_finish({},"连接超时，请稍后再试。")
	elif result!=RESULT_SUCCESS or status!=200:
		_finish({},"无法连接更新服务，请检查网络后再试。")
	else:
		var release:=parse(body,_channel)
		if release.is_empty():
			_finish({},"更新信息没有通过验证，请稍后再试。")
		else:
			_finish(release,"")

func _finish(release:Dictionary,problem:String):
	busy=false
	if problem.is_empty():
		available=release if is_newer(release,version_code()) else {}
	checked.emit(release,problem)

static func is_newer(release:Dictionary,installed:int)->bool:
	return not release.is_empty() and release.versionCode>installed

static func _positive_integer(value:Variant)->bool:
	return typeof(value) in [TYPE_FLOAT,TYPE_INT] and value>=1 and value<=2100000000 and value==int(value)

static func _matches(s:String,pattern:String)->bool:
	return RegEx.create_from_string(pattern).search(s)!=null

static func parse(body:PackedByteArray,channel:Dictionary=CHANNEL)->Dictionary:
	if body.is_empty() or body.size()>MAX_BODY or not _channel_valid(channel): return {}
	var json:=JSON.new()
	if json.parse(body.get_string_from_utf8())!=OK or not json.data is Dictionary: return {}
	var m:Dictionary=json.data
	if m.size()!=10 or not _positive_integer(m.get("schema")) or m.schema!=1: return {}
	if not _positive_integer(m.get("versionCode")) or not _positive_integer(m.get("size")) or m["size"]>536870912: return {}
	for field in ["packageName","channel","versionName","sha256","notes","signature","url"]:
		if not m.get(field) is String: return {}
	if m.packageName!=channel.package_name or m.channel!="stable": return {}
	if not _matches(m.versionName,"\\A[0-9]{1,5}(\\.[0-9]{1,5}){2}\\z"): return {}
	if not _matches(m.sha256,"\\A[0-9a-f]{64}\\z"): return {}
	if m.url!=channel.base_url+m.versionName+"/"+m.sha256+"/"+channel.apk_name: return {}
	if m.notes.is_empty() or m.notes.strip_edges()!=m.notes or m.notes.length()>180 or m.notes.count("\n")>2: return {}
	if _matches(m.notes,"[\\x00-\\x09\\x0b-\\x1f\\x7f-\\x9f]"): return {}
	if not _matches(m.signature,"\\A[A-Za-z0-9+/]{342}==\\z"): return {}
	m.versionCode=int(m.versionCode)
	m["size"]=int(m["size"])
	# Canonical field order. Only the final field may contain line breaks.
	var payload:="\n".join(["1",channel.package_name,"stable",str(m.versionCode),m.versionName,str(m["size"]),m.sha256,m.url,m.notes])
	var key:=CryptoKey.new()
	if key.load_from_string(channel.public_key,true)!=OK: return {}
	var signature:=Marshalls.base64_to_raw(m.signature)
	if Marshalls.raw_to_base64(signature)!=m.signature: return {}
	if not Crypto.new().verify(HashingContext.HASH_SHA256,payload.sha256_buffer(),signature,key): return {}
	return m
