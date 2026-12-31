extends Node3D

# 荷物の置き場所、載せる・下ろす動き、操作キーを受け持つ。
# キーは、EV3RTの状態から見て意味のあるときだけ受け付ける。
# 荷物は、積み込み場所、荷台、配達先のどこかに必ず見えている。

enum Place { GROUND, MOVING, CARRIER }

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

# 荷物を置く場所。どちらもコースの内側で、走行体の通り道から外れている。
const LOADING_POSITION := Vector3(0.0, 0.003, 0.100)
const DELIVERY_POSITION := Vector3(-0.040, 0.003, -0.090)
# 運搬中に下ろしたとき（荷ずれ）は、走行体のすぐ後ろに、斜めに置く。
# 位置は走行体の座標（+Zが後方）。後端とのすき間は約2cm。
const SHIFTED_OFFSET := Vector3(-0.020, 0.0, 0.170)
const SHIFTED_ANGLE := deg_to_rad(25.0)

# 走行体や壁に当たらない高さまで持ち上げてから、横へ動かす。
const LIFT_HEIGHT := 0.24
const LIFT_TIME := 0.35
const CARRY_TIME := 0.6
const PAD_SIZE := Vector2(0.070, 0.054)

@export var transporter: Node3D
@export var cargo: Node3D
@export var vdev_adapter: Node
@export var athrill_state: Node

var place := Place.GROUND
var cargo_anchor: Node3D
var move_elapsed := 0.0
var move_start: Transform3D
var ground_target: Transform3D
var moving_to_carrier := false


func _ready() -> void:
	cargo_anchor = cargo.get_parent() as Node3D
	cargo.visible = true
	add_pad(LOADING_POSITION, Color(0.93, 0.75, 0.35))
	add_pad(DELIVERY_POSITION, Color(0.55, 0.80, 0.84))
	put_on_ground(Transform3D(Basis(), LOADING_POSITION))
	athrill_state.state_changed.connect(on_state_changed)


func _physics_process(delta: float) -> void:
	if place == Place.MOVING:
		update_move(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):
		return

	if event.keycode == KEY_L or event.physical_keycode == KEY_L:
		toggle_cargo()
	elif event.keycode == KEY_SPACE and can_reset():
		reset_scene()


func can_load() -> bool:
	return (
		place == Place.GROUND
		and athrill_state.current_state in LOAD_STATES
	)


func can_unload() -> bool:
	return (
		place == Place.CARRIER
		and athrill_state.current_state in UNLOAD_STATES
	)


func can_reset() -> bool:
	return athrill_state.current_state in RESET_STATES


# 走行体を最初の位置へ、荷物を積み込み場所へ戻す。
func reset_scene() -> void:
	vdev_adapter.cargo_loaded = false
	put_on_ground(Transform3D(Basis(), LOADING_POSITION))
	transporter.reset_robot()


# 荷物が地面にあれば荷台へ載せ、荷台にあれば下ろす。
func toggle_cargo() -> void:
	if not (can_load() or can_unload()):
		return

	moving_to_carrier = place == Place.GROUND
	if not moving_to_carrier:
		vdev_adapter.cargo_loaded = false
		ground_target = unloading_transform()

	cargo.reparent(self)
	move_start = cargo.global_transform
	move_elapsed = 0.0
	place = Place.MOVING


func update_move(delta: float) -> void:
	move_elapsed += delta
	var target := (
		cargo_anchor.global_transform
		if moving_to_carrier
		else ground_target
	)
	var total := LIFT_TIME * 2.0 + CARRY_TIME

	if move_elapsed >= total:
		if moving_to_carrier:
			cargo.reparent(cargo_anchor)
			cargo.transform = Transform3D()
			place = Place.CARRIER
			vdev_adapter.cargo_loaded = true
		else:
			put_on_ground(ground_target)
		return

	var start_position := move_start.origin
	var end_position := target.origin
	var across := smoothstep(
		LIFT_TIME, LIFT_TIME + CARRY_TIME, move_elapsed
	)
	var next_position := start_position.lerp(end_position, across)
	if move_elapsed < LIFT_TIME + CARRY_TIME:
		next_position.y = lerpf(
			start_position.y,
			LIFT_HEIGHT,
			smoothstep(0.0, LIFT_TIME, move_elapsed)
		)
	else:
		next_position.y = lerpf(
			LIFT_HEIGHT,
			end_position.y,
			smoothstep(LIFT_TIME + CARRY_TIME, total, move_elapsed)
		)

	var next_rotation := move_start.basis.get_rotation_quaternion().slerp(
		target.basis.get_rotation_quaternion(), across
	)
	cargo.global_transform = Transform3D(
		Basis(next_rotation), next_position
	)


func put_on_ground(ground_transform: Transform3D) -> void:
	if cargo.get_parent() != self:
		cargo.reparent(self)
	cargo.global_transform = ground_transform
	place = Place.GROUND


# 下ろす場所を、EV3RTの状態から決める。
func unloading_transform() -> Transform3D:
	if athrill_state.current_state == "P_WAIT_FOR_UNLOADING":
		return Transform3D(Basis(), DELIVERY_POSITION)

	# 状態がわからない場合は、配達先の壁の前にいるかどうかで決める。
	var robot := transporter.global_position
	if athrill_state.current_state.is_empty() and robot.z < -0.2:
		return Transform3D(Basis(), DELIVERY_POSITION)

	var shifted := transporter.to_global(SHIFTED_OFFSET)
	shifted.y = LOADING_POSITION.y
	return Transform3D(
		Basis(Vector3.UP, transporter.rotation.y + SHIFTED_ANGLE),
		shifted
	)


# Athrillを起動し直したら、走行体と荷物を最初の状態へ戻す。
func on_state_changed(state: String) -> void:
	if state == "P_INIT":
		reset_scene()


# 荷物を置く場所の目印を、床に描く。
func add_pad(pad_position: Vector3, color: Color) -> void:
	var pad := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = PAD_SIZE
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	mesh.material = material
	pad.mesh = mesh
	add_child(pad)
	pad.global_position = Vector3(pad_position.x, 0.0025, pad_position.z)
