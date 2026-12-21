extends RefCounted
## Display the notices shipped with this build, even on devices without a browser.
const TOPICS = {
	"积木奇想岛·社区版  /  项目署名": "NOTICE",
	"游戏代码与工具  /  Apache 2.0": "LICENSE",
	"插画、模型图集与文档  /  CC BY 4.0": "LICENSE-ASSETS.md",
	"名称与品牌": "TRADEMARK.md",
	"第三方资源": "THIRD_PARTY_NOTICES.md",
	"中文字体  /  SIL OFL 1.1": "assets/NOTO-LICENSE.txt",
	"Godot Engine  /  MIT": "@engine",
	"Godot 组件署名": "@components",
	"Godot 组件许可": "@licenses"
}

static func read(index:int)->String:
	var source:String=TOPICS.values()[index]
	match source:
		"@engine": return Engine.get_license_text()
		"@components":
			var lines:=PackedStringArray()
			for component in Engine.get_copyright_info():
				lines.append(component.name)
				for part in component.parts:
					lines.append("    "+part.license)
					lines.append_array(part.copyright)
				lines.append("")
			return "\n".join(lines)
		"@licenses":
			var terms:=Engine.get_license_info()
			var lines:=PackedStringArray()
			for key in terms:
				lines.append(key+"\n"+terms[key])
			return "\n\n".join(lines)
	return FileAccess.get_file_as_string("res://"+source)
