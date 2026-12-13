## 局域网联机面板：开房 / 加入 / 状态显示，盖在任意对局页上
## 只负责界面与调用 LanNet，对局同步由各页面自己处理。
class_name LanPanel
extends Control

signal closed

var _port_spin: SpinBox
var _ip_edit: LineEdit
var _host_btn: Button
var _join_btn: Button
var _leave_btn: Button
var _status: Label
var _addr: Label

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100

func _ready() -> void:
	theme = UiKit.theme()
	_build()
	LanNet.changed.connect(_refresh)
	_refresh()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.08, 0.06, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := UiKit.mk_card()
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var v := UiKit.mk_vbox(12)
	card.add_child(v)

	var top := UiKit.mk_hbox(10)
	v.add_child(top)
	top.add_child(UiKit.mk_h2("局域网联机"))
	top.add_child(UiKit.mk_muted("同一 WiFi / 局域网内两台电脑", 12))
	top.add_child(UiKit.spacer())
	top.add_child(UiKit.mk_button("✕", _close, "mini"))

	var tip := UiKit.mk_label("房主执黑先手，客机执白；棋盘、玩法、地形布阵都由房主决定，客机自动同步。同一台电脑双开测试时，加入方填 127.0.0.1。首次开房若系统弹出防火墙提示，请允许「专用网络」。", 13, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(tip)

	var host_group := UiKit.mk_group("开房（房主）", v)
	var host_row := UiKit.mk_hbox(8)
	host_group.add_child(host_row)
	host_row.add_child(UiKit.mk_muted("端口", 13))
	_port_spin = SpinBox.new()
	_port_spin.min_value = 1024
	_port_spin.max_value = 65535
	_port_spin.value = LanNet.DEFAULT_PORT
	_port_spin.custom_minimum_size = Vector2(110, 0)
	host_row.add_child(_port_spin)
	_host_btn = UiKit.mk_button("创建房间", _on_host, "primary")
	host_row.add_child(_host_btn)
	host_row.add_child(UiKit.mk_muted("两端端口要一致", 12))
	_addr = UiKit.mk_muted("", 12)
	_addr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host_group.add_child(_addr)

	var join_group := UiKit.mk_group("加入（客机）", v)
	var join_row := UiKit.mk_hbox(8)
	join_group.add_child(join_row)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "房主 IP，例如 192.168.1.5"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.text = ""
	join_row.add_child(_ip_edit)
	_join_btn = UiKit.mk_button("加入房间", _on_join)
	join_row.add_child(_join_btn)

	var status_card := PanelContainer.new()
	status_card.theme_type_variation = "GroupPanel"
	v.add_child(status_card)
	var status_row := UiKit.mk_hbox(8)
	status_card.add_child(status_row)
	status_row.add_child(UiKit.mk_label("状态", 13, UiKit.GREEN))
	_status = UiKit.mk_label(LanNet.status, 14, UiKit.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(_status)

	var foot := UiKit.mk_hbox(10)
	v.add_child(foot)
	_leave_btn = UiKit.mk_button("断开联机", _on_leave, "mini")
	foot.add_child(_leave_btn)
	foot.add_child(UiKit.spacer())
	foot.add_child(UiKit.mk_button("关闭", _close))

func _refresh() -> void:
	if not is_inside_tree():
		return
	var linked := LanNet.linked()
	_host_btn.disabled = LanNet.active()
	_join_btn.disabled = LanNet.active()
	_port_spin.editable = not LanNet.active()
	_ip_edit.editable = not LanNet.active()
	_leave_btn.visible = LanNet.active()
	_status.text = LanNet.status
	_status.add_theme_color_override("font_color", UiKit.GREEN if linked else (UiKit.CLAY if LanNet.active() else UiKit.MUTED))
	if LanNet.is_host():
		var addrs := LanNet.local_addresses()
		if addrs.is_empty():
			_addr.text = "本机地址：未取到局域网 IP。可在命令行 ipconfig 查看后告诉对方。"
		else:
			var parts: Array = []
			for a in addrs:
				parts.append(str(a) + ":" + str(LanNet.port))
			_addr.text = "本机地址（让对方填这个）：" + UiKit.join(parts, "　")
	elif LanNet.is_client():
		_addr.text = "房主：" + LanNet.host_ip + ":" + str(LanNet.port)
	else:
		_addr.text = ""

func _on_host() -> void:
	var r := LanNet.host_room(int(_port_spin.value))
	if not r["ok"]:
		_status.text = str(r["error"])
		_status.add_theme_color_override("font_color", UiKit.RED)
		return
	_refresh()

func _on_join() -> void:
	var r := LanNet.join_room(_ip_edit.text, int(_port_spin.value))
	if not r["ok"]:
		_status.text = str(r["error"])
		_status.add_theme_color_override("font_color", UiKit.RED)
		return
	_refresh()

func _on_leave() -> void:
	LanNet.leave("已断开，回到单机对局")
	_refresh()

func _close() -> void:
	closed.emit()
	queue_free()
