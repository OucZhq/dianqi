## 跨场景启动参数承载（纯盘娱乐玩法入口）
class_name FreeGameLauncher
extends RefCounted

static var board_type := "triangle"
static var board_size := 6

static func launch(type: String, size: int) -> void:
	board_type = type
	board_size = size
