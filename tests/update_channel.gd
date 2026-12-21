extends "res://app/updates.gd"
## Test transport. No DNS lookup or network request, even when explicitly enabled.
## The fixture was signed once in memory. Only its public verification key is kept.
const TEST_CHANNEL={
	"base_url":"https://updates.example.invalid/sample/",
	"package_name":"org.example.island.test",
	"apk_name":"Example.apk",
	"public_key":"""-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAmysBNFNNJTAuE1//tCMa
a5LfdMArc3kQif0s2AWvxOMcZPPuLjy3eqsnjNoE3a/5bK0UJX/npRkVOPew4eAs
AHWU9yPWvn+vlQSixgiZrbmOmDGMmKB3lDlQ9JZ5VV9uu/sqBwzC7nIi4GixvOHg
AlVaYv9d3fINetRdQsuN3WEWLUs2mu3K7dLY2ujWhPJq680YvBKmAgTjaFWJfz1Q
zydzdxX0umgDm9zopXijsqmJZK8kSN7F2SfTzI6+xGHfLRziLpqRn6LsIHBxiYaY
uwYbdFzG35yoeTjXY0ZVIGrMV82IcuTtTgtPm+Nrf1jf4OigUmhumK6WXdCSF9ni
mwIDAQAB
-----END PUBLIC KEY-----
"""
}
var requests:=0
var last_url:=""

func _send(url:String)->Error:
	requests+=1
	last_url=url
	return OK
