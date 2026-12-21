extends RefCounted
## Only menu copy uses this catalog. User text, route IDs, asset keys and
## saved model names must never go through a global translator.
const ZH = preload("res://locales/zh_CN.gd")
const EN = preload("res://locales/en.gd")
var locale := "zh_CN"

func select(value: Variant) -> void:
	locale = "en" if value is String and value == "en" else "zh_CN"

func text(key: String) -> String:
	if locale == "en" and EN.MESSAGES.has(key):
		return EN.MESSAGES[key]
	return ZH.MESSAGES.get(key, key)

func title(route: String) -> String:
	if locale == "en" and EN.TITLES.has(route):
		return EN.TITLES[route]
	return ZH.TITLES.get(route, route)

func hint(route: String) -> String:
	if locale == "en" and EN.HINTS.has(route):
		return EN.HINTS[route]
	return ZH.HINTS.get(route, "")
