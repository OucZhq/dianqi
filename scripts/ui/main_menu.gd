## 主菜单：地形主玩法 + 特殊形状棋盘（三角 / 六边，页内切换）
extends Control

var _room_bar: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	var bg := ColorRect.new()
	bg.color = UiKit.PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root := UiKit.mk_vbox(22)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var kicker := UiKit.mk_label("地形围棋 · 规则沙盒", 13, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	root.add_child(kicker)
	var title := UiKit.mk_label("点棋", 56, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.theme_type_variation = "TitleLabel"
	root.add_child(title)
	var sub := UiKit.mk_label("在棋盘上点出地形，用规则下棋", 17, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	root.add_child(sub)
	var feat := UiKit.mk_label("可调方盘 3–49 × 自定义地形模板　|　特殊形状棋盘：三角 / 六边纯对局", 13, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	root.add_child(feat)

	var cards := UiKit.mk_hbox(20)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(cards)

	_add_card(cards, "地形对局", "方盘 · 4 邻接 · 3–49", "模板库 · 布阵盖章 · 地形判定链\n地形盘可调大小", UiKit.GREEN,
		func(): get_tree().change_scene_to_file("res://scenes/terrain_screen.tscn"))
	_add_card(cards, "特殊形状棋盘", "三角形 6 邻接 · 六边形 3 邻接", "娱乐对局，无地形\n进页后可在右侧切换形状与层数", UiKit.CLAY,
		func(): FreeGameLauncher.launch("triangle", 6); get_tree().change_scene_to_file("res://scenes/free_game.tscn"))
	_add_card(cards, "局域网联机", "同一 WiFi / 局域网 · 两台电脑", "地形对局 / 特殊形状棋盘\n房主执黑先手，客机执白", UiKit.BLUE,
		_open_lan_chooser)

	var foot := UiKit.mk_label("左键落子 / 盖章 · 拖拽平移 · 滚轮缩放 · 联机：进页后点「联机」", 12, UiKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	root.add_child(foot)

	var links := UiKit.mk_hbox(10)
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(links)
	var fb := UiKit.mk_button("反馈 / 建议", _open_feedback, "mini")
	fb.tooltip_text = "复制一段带版本与当前布阵分享码的反馈，直接发给开发者"
	links.add_child(fb)

	# 房间是全局的：回到菜单也不断线，这里常驻显示，进任意对局页即可接着玩
	_room_bar = UiKit.mk_label("", 12, UiKit.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true)
	root.add_child(_room_bar)
	LanNet.changed.connect(_update_room_bar)
	_update_room_bar()

func _open_feedback() -> void:
	Feedback.open(self, "主菜单", _feedback_payload())

## 主菜单没有正在进行的对局：带上已保存的布阵，方便玩家说“这套地形有问题”。
func _feedback_payload() -> Dictionary:
	var saved := TemplateStore.load_data()
	var tpls := TemplateStore.build_library(saved.get("templates", []), bool(saved.get("ok", false)))
	var n := clampi(int(saved.get("boardSize", 13)), 3, 49)
	var insts := TemplateStore.restore_instances(saved.get("instances", []), tpls, n)
	if insts.is_empty():
		return {}
	return TerrainIO.setup_payload(n, insts, tpls)

func _update_room_bar() -> void:
	if _room_bar == null:
		return
	if not LanNet.active():
		_room_bar.text = ""
		_room_bar.visible = false
		return
	var who := "房主 · 端口 " + str(LanNet.port) if LanNet.is_host() else "客机 · 房主 " + LanNet.host_ip + ":" + str(LanNet.port)
	var peer := "对手在线" if LanNet.linked() else "等对手"
	_room_bar.text = "联机房间仍在（" + who + " · " + peer + "）· 进任意对局页继续，或在联机面板里「断开联机」"
	_room_bar.visible = true

func _open_lan_chooser() -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.09, 0.08, 0.06, 0.45)
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var card := UiKit.mk_card()
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	var v := UiKit.mk_vbox(12)
	card.add_child(v)
	v.add_child(UiKit.mk_h2("局域网联机"))
	var tip := UiKit.mk_label("两台电脑连同一个 WiFi / 局域网：一台开房（房主，执黑），另一台填房主 IP 加入（客机，执白）。端口默认 7777。", 13, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(tip)
	var row := UiKit.mk_hbox(10)
	v.add_child(row)
	var b1 := UiKit.mk_button("地形对局联机", Callable(), "primary")
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.pressed.connect(func():
		layer.queue_free()
		_enter_lan("res://scenes/terrain_screen.tscn")
	)
	row.add_child(b1)
	var b2 := UiKit.mk_button("特殊形状棋盘联机")
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.pressed.connect(func():
		layer.queue_free()
		FreeGameLauncher.launch("triangle", 6)
		_enter_lan("res://scenes/free_game.tscn")
	)
	row.add_child(b2)
	var foot := UiKit.mk_hbox(10)
	v.add_child(foot)
	foot.add_child(UiKit.mk_muted("首次开房若系统询问防火墙，请允许「专用网络」。", 12))
	foot.add_child(UiKit.spacer())
	foot.add_child(UiKit.mk_button("取消", func(): layer.queue_free()))

func _enter_lan(scene_path: String) -> void:
	LanEntry.request()
	get_tree().change_scene_to_file(scene_path)

func _add_card(parent: HBoxContainer, title: String, meta: String, desc: String, accent: Color, cb: Callable) -> void:
	var card := UiKit.mk_button("", cb, "card")
	card.custom_minimum_size = Vector2(320, 250)
	var v := UiKit.mk_vbox(10)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 22
	v.offset_right = -22
	v.offset_top = 18
	v.offset_bottom = -18
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	var chip := ColorRect.new()
	chip.color = accent
	chip.custom_minimum_size = Vector2(0, 6)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(chip)

	var t := UiKit.mk_label(title, 20, UiKit.INK)
	t.theme_type_variation = "H2Label"
	v.add_child(t)
	var m := UiKit.mk_label(meta, 12, accent)
	v.add_child(m)
	var d := UiKit.mk_label(desc, 13, UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(d)
	v.add_child(UiKit.spacer())
	var enter := UiKit.mk_label("进入 →", 14, accent)
	enter.theme_type_variation = "AccentLabel"
	enter.add_theme_color_override("font_color", accent)
	v.add_child(enter)
	parent.add_child(card)
