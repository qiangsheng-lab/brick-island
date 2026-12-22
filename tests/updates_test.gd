extends SceneTree
## Exercise the real verifier and completion signal without making any requests.
const Updates=preload("res://app/updates.gd")
const TestClient=preload("res://tests/update_channel.gd")
const CHANNEL=TestClient.TEST_CHANNEL
const FIXTURE="res://tests/stable.fixture"
var checks:=0
var errors:=0

func _initialize():
	call_deferred("_run")

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		push_error(description)
		errors+=1

func _run():
	_schedule()
	check(FileAccess.file_exists(FIXTURE),"Signed update fixture is present")
	if errors: quit(1);return
	var body:=FileAccess.get_file_as_bytes(FIXTURE)
	_offline(body)
	check(CHANNEL.base_url.begins_with("https://") and ".invalid/" in CHANNEL.base_url,"Reserved test origin")
	check(Updates.MANIFEST==Updates.BASE+"updates/stable.json" and Updates.BASE.begins_with("https://"),"Stable HTTPS manifest")
	var original:=FileAccess.get_file_as_bytes("res://tests/official.fixture")
	check(not Updates.parse(original).is_empty(),"Default channel accepts a signed 1.1.0 release")
	check(Updates.parse(original,CHANNEL).is_empty(),"Test builds cannot mix trust roots")
	_verify_channel(original,Updates.CHANNEL)
	_verify_channel(body,CHANNEL)
	print("Update checks: ",checks," / failures: ",errors)
	quit(1 if errors else 0)

func _verify_channel(body:PackedByteArray,channel:Dictionary):
	var release:=Updates.parse(body,channel)
	check(not release.is_empty(),"Authentic stable manifest passes signature verification")
	if not release.is_empty():
		_manifest(release,channel)
		_responses(body,release,channel)

func _offline(body:PackedByteArray):
	var client:=TestClient.new({})
	root.add_child(client)
	check(not client.supported(),"Explicit offline provider")
	check(client.manifest_url().is_empty() and client.download_url().is_empty(),"An empty channel has no URLs")
	check(Updates.parse(body).is_empty(),"Reject foreign manifests on release channel")
	client.check()
	check(client.requests==0 and not client.busy,"Direct call never contacts a service")
	client.free()
	for field in CHANNEL:
		var config:=CHANNEL.duplicate()
		config.erase(field)
		client=TestClient.new(config)
		client.check()
		check(not client.supported() and client.requests==0,"Missing "+field+" blocks checks")
		client.free()
	for change in [{"base_url":"http://updates.invalid/"},{"base_url":"https://a.invalid/?u="},
			{"package_name":"a/b"},{"apk_name":"../sample.apk"},{"public_key":""}]:
		var config:=CHANNEL.duplicate()
		config.merge(change,true)
		client=TestClient.new(config)
		client.check()
		check(not client.supported() and client.requests==0,"Reject invalid local "+str(change.keys()[0]))
		client.free()
	var config:=CHANNEL.duplicate()
	client=TestClient.new(config)
	config.base_url="https://elsewhere.invalid/"
	root.add_child(client)
	client.check()
	client.check()
	check(client.requests==1 and client.last_url==CHANNEL.base_url+"updates/stable.json","Bound HTTPS channel and a single request in flight")
	client.free()

func _schedule():
	var day:="2026-12-19"
	check(not Updates.due({},day),"Old saves remain offline by default")
	check(not Updates.due({"auto_update":"yes"},day),"A damaged preference does not opt in")
	check(not Updates.due({"auto_update":false,"last_check":"2026-12-18"},day),"Opt-out overrides the date")
	check(Updates.due({"auto_update":true},day),"First opted-in launch is due")
	check(Updates.due({"auto_update":true,"last_check":42},day),"A malformed date is treated as missing")
	var store:={"auto_update":true,"last_check":day}
	check(not Updates.due(store,day),"No repeat on the same day")
	check(Updates.due(store,"2026-12-20"),"A new day permits a check")

func _manifest(m:Dictionary,channel:Dictionary):
	check(m.versionCode==2 and m.versionName=="1.1.0","Expected test release")
	check(m.versionCode is int and m["size"] is int,"Numeric fields are normalized to integers")
	check(Updates.is_newer(m,1),"An older installation is offered this release")
	check(not Updates.is_newer(m,2),"Reinstalling the same version is skipped")
	check(not Updates.is_newer(m,3),"Downgrades are skipped")
	check(Updates.is_newer({"versionCode":10,"versionName":"1.10.0"},9),"Version codes are compared numerically")
	check(not Updates.is_newer({},1),"An invalid manifest is never an update")
	check(Updates.version_code()>=2 and not Updates.version().is_empty(),"Project includes an installed version")
	check(m.url==channel.base_url+"1.1.0/"+m.sha256+"/"+channel.apk_name,"Download stays on the exact test path")
	var host:String=channel.base_url.split("/")[2]
	# Reformatting a manifest preserves its signed fields.
	check(Updates.parse(JSON.stringify(m,"  ").to_utf8_buffer(),channel)==m,"Canonical signed data survives JSON reformatting")
	for field in m:
		var partial:=m.duplicate()
		partial.erase(field)
		check(Updates.parse(JSON.stringify(partial).to_utf8_buffer(),channel).is_empty(),"Missing "+field+" rejected")
		partial[field]=[]
		check(Updates.parse(JSON.stringify(partial).to_utf8_buffer(),channel).is_empty(),"Invalid type for "+field+" rejected")
	var forged:=("B" if m.signature.begins_with("A") else "A")+str(m.signature).substr(1)
	var changes:={
		"schema":[2,"1"], "packageName":["org.example.other",7], "channel":["beta",true],
		"versionCode":[3,0,-1,2.5,"2",2100000001], "versionName":["1.1","1.1.0/..","1.1.000000"],
		"size":[m["size"]+1,0,536870913,null], "sha256":["0".repeat(63),str(m.sha256).to_upper()],
		"notes":["Edited release notes","",false,"x".repeat(181),"1\n2\n3\n4","a\rb"],
		"signature":[forged,"","%%%"],
		"url":[m.url.replace("https://","http://"),m.url.replace(host,host+".evil.invalid"),
			m.url.replace(channel.base_url,channel.base_url+"releases/"),m.url+"?redirect=1",m.url+"#fragment"],
		"extra":[true]
	}
	for field in changes:
		for value in changes[field]:
			var altered:=m.duplicate()
			altered[field]=value
			check(Updates.parse(JSON.stringify(altered).to_utf8_buffer(),channel).is_empty(),"Reject altered "+field)
	for invalid in ["","{","[]","null","<html>offline</html>",JSON.stringify(m)+" ".repeat(Updates.MAX_BODY)]:
		check(Updates.parse(invalid.to_utf8_buffer(),channel).is_empty(),"Reject invalid or oversized response")

func _responses(body:PackedByteArray,m:Dictionary,channel:Dictionary):
	var client:=TestClient.new(channel)
	root.add_child(client)
	check(client.timeout>0 and client.max_redirects==0 and client.body_size_limit==Updates.MAX_BODY,"Request bounds and redirect policy")
	var replies:=[]
	client.checked.connect(func(release,problem): replies.append([release,problem]))
	client.busy=true
	client.cancel()
	client.request_completed.emit(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),body)
	check(not client.busy and replies.is_empty(),"Ignore a late result after cancellation")
	for failure in [
		[HTTPRequest.RESULT_TIMEOUT,0,body],
		[HTTPRequest.RESULT_CANT_CONNECT,0,body],
		[HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR,0,body],
		[HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED,200,body],
		[HTTPRequest.RESULT_SUCCESS,302,body],
		[HTTPRequest.RESULT_SUCCESS,404,body],
		[HTTPRequest.RESULT_SUCCESS,503,body],
		[HTTPRequest.RESULT_SUCCESS,200,"{}".to_utf8_buffer()]
	]:
		client.busy=true
		client.request_completed.emit(failure[0],failure[1],PackedStringArray(),failure[2])
		check(not client.busy and replies.size()==1 and replies[0][0].is_empty() and not replies[0][1].is_empty(),"One failure, ready for retry")
		replies.clear()
	client.busy=true
	client.request_completed.emit(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),body)
	check(not client.busy and replies==[[m,""]],"Retry accepts a valid response")
	check(client.available.is_empty(),"The installed build never offers an equal or older release")
	client.free()
