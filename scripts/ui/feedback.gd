## 反馈弹窗：主菜单与对局页共用
## 不依赖服务器：把版本 / 平台 / 场景 / 可选的局面分享码整理成一段文本，玩家一键复制发出来。
## 配好在线表单后，把 FORM_URL 换成表单链接，「打开反馈表单」按钮就会亮起。
class_name Feedback
extends RefCounted

## 例：腾讯问卷 / 金数据 / 飞书表单的分享链接。留空则只提供“复制反馈内容”。
const FORM_URL := ""
## QQ 反馈群：群号固定显示；二维码图片放在 assets/feedback/ 下，换群时替换图片即可。
const QQ_GROUP_NUMBER := "1138626996"
const QQ_GROUP_QR := "res://assets/feedback/qq_group.png"
## 入群问题答案：放在弹窗里可点击复制，免得玩家卡在验证问题上。
const QQ_GROUP_ANSWER := "上三角，上石青下石绿"

static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.0.0"))

static func platform() -> String:
	var name := OS.get_name()
	match name:
		"Windows": return "Windows"
		"Android": return "Android"
		"Web": return "Web"
		"macOS": return "macOS"
		"Linux": return "Linux"
	return name

## payload 为空表示没有可附带的局面；有 payload 时生成分享码并默认勾选。
static func open(host: Control, scene_label: String, payload: Dictionary = {}) -> void:
	if host == null:
		return
	var share_code := ""
	if not payload.is_empty():
		var enc := ShareCode.encode(payload)
		if bool(enc["ok"]):
			share_code = str(enc["code"])
	var layer := ColorRect.new()
	layer.color = Color(0.09, 0.08, 0.06, 0.45)
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var card := UiKit.mk_card()
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var v := UiKit.mk_vbox(10)
	card.add_child(v)
	v.add_child(UiKit.mk_h2("反馈 / 建议"))
	var tip := UiKit.mk_label("不用注册。写下你卡住的那一步，复制后直接发给我；带上局面分享码，我能把这盘棋原样摆出来。", 13, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(tip)

	var body := TextEdit.new()
	body.placeholder_text = "例：第 3 分钟不知道下一步该点哪；「马」这个地形没看懂；……"
	body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	body.custom_minimum_size = Vector2(0, 100)
	v.add_child(body)

	var row := UiKit.mk_hbox(10)
	v.add_child(row)
	var cb_meta := CheckBox.new()
	cb_meta.text = "附带版本 / 平台 / 时间"
	cb_meta.button_pressed = true
	row.add_child(cb_meta)
	var cb_code: CheckBox = null
	if share_code != "":
		cb_code = CheckBox.new()
		cb_code.text = "附带当前局面分享码"
		cb_code.button_pressed = true
		row.add_child(cb_code)
	row.add_child(UiKit.spacer())
	var copied := UiKit.mk_label("", 12, UiKit.GREEN)
	row.add_child(copied)

	var actions := UiKit.mk_hbox(8)
	v.add_child(actions)
	actions.add_child(UiKit.spacer())
	if FORM_URL.strip_edges() != "":
		actions.add_child(UiKit.mk_button("打开反馈表单", func(): OS.shell_open(FORM_URL)))
	var copy_btn := UiKit.mk_button("复制反馈内容", Callable(), "primary")
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_compose(body.text, scene_label, share_code, cb_meta.button_pressed, cb_code != null and cb_code.button_pressed))
		copied.text = "已复制，进群后直接粘贴"
	)
	actions.add_child(copy_btn)
	actions.add_child(UiKit.mk_button("关闭", func(): layer.queue_free()))

	# QQ 反馈群：复制完内容，进群粘贴即可
	v.add_child(HSeparator.new())
	var group_row := UiKit.mk_hbox(12)
	v.add_child(group_row)
	var group_left := UiKit.mk_vbox(6)
	group_row.add_child(group_left)
	group_left.add_child(UiKit.mk_label("QQ 反馈群", 14, UiKit.GREEN))
	group_left.add_child(UiKit.mk_label("群号 " + QQ_GROUP_NUMBER, 16, UiKit.INK))
	var group_tip := UiKit.mk_label("加群后把上面复制的内容贴进群里；带分享码的话，我能把这盘棋原样摆出来。", 12, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	group_tip.custom_minimum_size = Vector2(340, 0)
	group_left.add_child(group_tip)
	var answer := LinkButton.new()
	answer.text = "入群答案：" + QQ_GROUP_ANSWER + "（点击复制）"
	answer.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	answer.tooltip_text = "点击复制入群问题答案"
	answer.add_theme_font_size_override("font_size", 13)
	answer.add_theme_color_override("font_color", UiKit.GREEN)
	answer.add_theme_color_override("font_hover_color", UiKit.INK)
	answer.pressed.connect(func():
		DisplayServer.clipboard_set(QQ_GROUP_ANSWER)
		copied.text = "入群答案已复制"
	)
	group_left.add_child(answer)
	var copy_group := UiKit.mk_button("复制群号", Callable(), "mini")
	copy_group.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	copy_group.pressed.connect(func():
		DisplayServer.clipboard_set(QQ_GROUP_NUMBER)
		copied.text = "群号已复制"
	)
	group_left.add_child(copy_group)
	group_row.add_child(UiKit.spacer())
	var qr_tex = load(QQ_GROUP_QR)
	if qr_tex != null:
		var qr := TextureRect.new()
		qr.texture = qr_tex
		qr.custom_minimum_size = Vector2(160, 200)
		qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		qr.tooltip_text = "手机 QQ 扫码加群"
		group_row.add_child(qr)

static func _compose(text: String, scene_label: String, share_code: String, with_meta: bool, with_code: bool) -> String:
	var lines: Array[String] = ["【点棋反馈】"]
	if with_meta:
		lines.append("版本：" + version())
		lines.append("平台：" + platform())
		lines.append("场景：" + scene_label)
		lines.append("时间：" + Time.get_datetime_string_from_system())
	lines.append("")
	lines.append("内容：")
	lines.append(text.strip_edges() if text.strip_edges() != "" else "（还没有填写）")
	if with_code and share_code != "":
		lines.append("")
		lines.append("当前局面分享码（粘贴到游戏里可原样还原）：")
		lines.append(share_code)
	return "\n".join(lines)
