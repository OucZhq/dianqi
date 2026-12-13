## 跨场景联机入口：主菜单点「局域网联机」后，目标页面自动打开联机面板
class_name LanEntry
extends RefCounted

static var pending := false

static func request() -> void:
	pending = true

static func consume() -> bool:
	var v := pending
	pending = false
	return v
