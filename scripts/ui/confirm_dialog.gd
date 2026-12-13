## 轻量确认弹窗：一层压暗遮罩 + 居中卡片 + 两个按钮
## 用于联机悔棋这种「必须对方点头」的动作，避免一方单方面回退。
class_name ConfirmDialog
extends Control

signal answered(ok: bool)

var _title: Label
var _body: Label
var _yes: Button
var _no: Button

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120

func _ready() -> void:
	theme = UiKit.theme()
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
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)
	var v := UiKit.mk_vbox(12)
	card.add_child(v)

	_title = UiKit.mk_h2("悔棋")
	v.add_child(_title)
	_body = UiKit.mk_label("", 14, UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_body.custom_minimum_size = Vector2(470, 0)
	v.add_child(_body)

	var row := UiKit.mk_hbox(10)
	v.add_child(row)
	row.add_child(UiKit.spacer())
	_no = UiKit.mk_button("拒绝", func(): _answer(false))
	row.add_child(_no)
	_yes = UiKit.mk_button("同意", func(): _answer(true), "primary")
	row.add_child(_yes)

func ask(title: String, body: String, yes_text: String = "同意", no_text: String = "拒绝") -> void:
	_title.text = title
	_body.text = body
	_yes.text = yes_text
	_no.text = no_text
	_yes.grab_focus()

func _answer(ok: bool) -> void:
	answered.emit(ok)
	queue_free()
