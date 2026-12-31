extends Node

# Athrillのコンソール出力（EV3のLCD表示）から、EV3RTアプリの状態名を読み取る。
# 出力は、scripts/run_sample04_stm.shがVDEVファイルと同じ場所へ保存する。

signal state_changed(state: String)

const CONSOLE_FILE := "athrill_console.log"
const POLL_INTERVAL := 0.1
const STATE_NAMES: Array[String] = [
	"P_INIT",
	"P_WAIT_FOR_LOADING",
	"P_TRANSPORTING",
	"P_TIMEDOUT",
	"P_CARGO_SHIFTING",
	"P_WAIT_FOR_UNLOADING",
	"P_RETURNING",
	"P_ARRIVED",
]

# 荷物を載せる・下ろす操作と、最初の位置へ戻す操作を受け付ける状態。
# 空文字は、状態を読み取れない場合。
const LOAD_STATES: Array[String] = [
	"",
	"P_WAIT_FOR_LOADING",
	"P_TIMEDOUT",
	"P_CARGO_SHIFTING",
]
const UNLOAD_STATES: Array[String] = [
	"",
	"P_TRANSPORTING",
	"P_WAIT_FOR_UNLOADING",
]
const RESET_STATES: Array[String] = ["", "P_ARRIVED"]

var current_state := ""
var console_path := ""
var read_position := 0
var pending_text := ""
var poll_elapsed := POLL_INTERVAL


func _ready() -> void:
	var vdev_dir := OS.get_environment("EV3RT_VDEV_DIR")
	if vdev_dir.is_empty():
		vdev_dir = ProjectSettings.globalize_path("res://").path_join(
			"../../ev3rt-athrill-v850e2m/"
			+ "sdk/uml_seminar_ev3/sample04-01-stm"
		).simplify_path()
	console_path = vdev_dir.path_join(CONSOLE_FILE)


func _process(delta: float) -> void:
	poll_elapsed += delta
	if poll_elapsed < POLL_INTERVAL:
		return
	poll_elapsed = 0.0
	read_console()


func accepts_load() -> bool:
	return current_state in LOAD_STATES


func accepts_unload() -> bool:
	return current_state in UNLOAD_STATES


func accepts_reset() -> bool:
	return current_state in RESET_STATES


func read_console() -> void:
	if not FileAccess.file_exists(console_path):
		return

	var file := FileAccess.open(console_path, FileAccess.READ)
	if file == null:
		return

	# Athrillを起動し直すと、ファイルは空から始まる。
	if file.get_length() < read_position:
		read_position = 0
		pending_text = ""
		change_state("")

	if file.get_length() == read_position:
		return

	file.seek(read_position)
	var data := file.get_buffer(file.get_length() - read_position)
	read_position = file.get_position()
	pending_text += data.get_string_from_utf8()

	var lines := pending_text.split("\n")
	pending_text = lines[lines.size() - 1]
	for index in range(lines.size() - 1):
		var line := lines[index].strip_edges()
		if line in STATE_NAMES:
			change_state(line)


func change_state(state: String) -> void:
	if state == current_state:
		return
	current_state = state
	state_changed.emit(state)
