extends CanvasLayer

# EV3RTの状態と、そのとき使える操作キーを画面に表示する。
# 2D版（Main.tscn）と3D版（Main3D.tscn）の両方で使う。

const STOPPED_AFTER := 1.5
const STATE_DESCRIPTIONS := {
	"P_INIT": "準備中",
	"P_WAIT_FOR_LOADING": "荷物の積み込み待ち",
	"P_TRANSPORTING": "配達先へ運搬中",
	"P_TIMEDOUT": "積み込み待ちの時間切れ",
	"P_CARGO_SHIFTING": "荷ずれを検出",
	"P_WAIT_FOR_UNLOADING": "荷下ろし待ち",
	"P_RETURNING": "車庫へ回送中",
	"P_ARRIVED": "車庫に到着",
}

@export var vdev_adapter: Node
@export var athrill_state: Node
@export var cargo_controller: Node

var state_label: Label
var description_label: Label
var key_panel: PanelContainer
var load_label: Label
var reset_label: Label
var restart_label: Label
var last_simtime := -1
var simtime_unchanged := 0.0


func _ready() -> void:
	var state_box := add_panel(Control.PRESET_TOP_LEFT)
	state_label = add_label(state_box, 30, Color.WHITE)
	description_label = add_label(state_box, 18, Color(0.85, 0.85, 0.85))

	var key_box := add_panel(Control.PRESET_BOTTOM_LEFT)
	load_label = add_label(key_box, 18, Color.WHITE)
	reset_label = add_label(key_box, 18, Color.WHITE)
	reset_label.text = "[Space]  最初の位置へ戻す"
	restart_label = add_label(key_box, 18, Color(0.85, 0.85, 0.85))
	restart_label.text = "もう一度運ぶには、Athrillを起動し直してください"
	key_panel = key_box.get_parent() as PanelContainer


func _process(delta: float) -> void:
	if vdev_adapter.micon_simtime != last_simtime:
		last_simtime = vdev_adapter.micon_simtime
		simtime_unchanged = 0.0
	else:
		simtime_unchanged += delta

	update_state_text()
	update_key_text()


func update_state_text() -> void:
	var state: String = athrill_state.current_state
	if simtime_unchanged > STOPPED_AFTER:
		state_label.text = "Athrill 停止中"
		description_label.text = "Athrillを起動してください"
	elif state.is_empty():
		state_label.text = "状態不明"
		description_label.text = "Athrillの出力ファイルを読めません"
	else:
		state_label.text = state
		description_label.text = STATE_DESCRIPTIONS.get(state, "")


# 使えないキーは表示しない。
func update_key_text() -> void:
	load_label.visible = true
	if cargo_controller.place == cargo_controller.Place.MOVING:
		load_label.text = "荷物を移動中…"
	elif cargo_controller.can_load():
		load_label.text = "[L]  荷物を載せる"
	elif cargo_controller.can_unload():
		load_label.text = "[L]  荷物を下ろす"
	else:
		load_label.visible = false

	reset_label.visible = cargo_controller.can_reset()
	restart_label.visible = athrill_state.current_state == "P_ARRIVED"
	key_panel.visible = (
		load_label.visible
		or reset_label.visible
		or restart_label.visible
	)
	# 行数が変わっても、画面の下端からの位置をそろえる。
	key_panel.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16
	)


func add_panel(preset: Control.LayoutPreset) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12.0)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(
		preset, Control.PRESET_MODE_MINSIZE, 16
	)
	if preset == Control.PRESET_BOTTOM_LEFT:
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	return box


func add_label(
	box: VBoxContainer,
	font_size: int,
	color: Color
) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
	return label
