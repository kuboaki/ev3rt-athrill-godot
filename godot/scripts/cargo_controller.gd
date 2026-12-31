extends Node3D

# 荷物の置き場所と、載せる・下ろす動きを受け持つ。
# 荷物は、積み込み場所、荷台、配達先のどこかに必ず見えている。

enum Place { GROUND, MOVING, CARRIER }

# 荷物を置く場所。どちらもコースの内側で、走行体の通り道から外れている。
const LOADING_POSITION := Vector3(0.0, 0.003, 0.100)
const DELIVERY_POSITION := Vector3(-0.040, 0.003, -0.090)
# 運搬中に下ろしたとき（荷ずれ）は、走行体からコースの内側へ離して置く。
const SHIFTED_DISTANCE := 0.28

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
	put_on_ground(LOADING_POSITION)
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
	elif event.keycode == KEY_SPACE and place == Place.GROUND:
		put_on_ground(LOADING_POSITION)


# 荷物が地面にあれば荷台へ載せ、荷台にあれば下ろす。移動中は受け付けない。
func toggle_cargo() -> void:
	if place == Place.MOVING:
		return

	moving_to_carrier = place == Place.GROUND
	if not moving_to_carrier:
		vdev_adapter.cargo_loaded = false
		ground_target = Transform3D(Basis(), unloading_position())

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
			put_on_ground(ground_target.origin)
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


func put_on_ground(ground_position: Vector3) -> void:
	if cargo.get_parent() != self:
		cargo.reparent(self)
	cargo.global_transform = Transform3D(Basis(), ground_position)
	place = Place.GROUND


# 下ろす場所を、EV3RTの状態から決める。
func unloading_position() -> Vector3:
	match athrill_state.current_state:
		"P_WAIT_FOR_UNLOADING":
			return DELIVERY_POSITION
		"P_INIT", "P_WAIT_FOR_LOADING", "P_TIMEDOUT":
			return LOADING_POSITION

	# 状態がわからない場合は、配達先の壁の前にいるかどうかで決める。
	var robot := transporter.global_position
	if athrill_state.current_state.is_empty() and robot.z < -0.2:
		return DELIVERY_POSITION

	var inward := Vector3(-robot.x, 0.0, -robot.z).normalized()
	var shifted := robot + inward * SHIFTED_DISTANCE
	shifted.y = LOADING_POSITION.y
	return shifted


# Athrillを起動し直したら、地面の荷物を積み込み場所へ戻す。
func on_state_changed(state: String) -> void:
	if state == "P_INIT" and place == Place.GROUND:
		put_on_ground(LOADING_POSITION)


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
