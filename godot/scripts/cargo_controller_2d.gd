extends Node2D

# 2D版で、荷物の置き場所、載せる・下ろす動き、操作キーを受け持つ。
# 動きと条件は3D版（cargo_controller.gd）に合わせている。
# 座標は、親（vdev_monitor.gd）の画面座標。5ピクセルが1cm。

enum Place { GROUND, MOVING, CARRIER }

const CARGO_TEXTURE: Texture2D = preload("res://assets/cargo_top.png")
const CARGO_SIZE := Vector2(18.6, 26.5)
const CARGO_CONTENT_SIZE := Vector2(11.8, 18.8)
const CARGO_COLOR := Color(0.95, 0.65, 0.15)

# 荷物を置く場所。3D版と同じ位置で、コースの中心から決める。
const LOADING_OFFSET := Vector2(0.0, 50.0)
const DELIVERY_OFFSET := Vector2(-20.0, -45.0)
const PAD_SIZE := Vector2(35.0, 27.0)
const LOADING_COLOR := Color(0.93, 0.75, 0.35)
const DELIVERY_COLOR := Color(0.55, 0.80, 0.84)

# 走行体から見た荷台の位置と、荷ずれのときに置く位置（+xが前方、+yが右）。
const CARRIER_OFFSET := Vector2(-23.5, -29.5)
const SHIFTED_OFFSET := Vector2(-85.0, -10.0)
const SHIFTED_ANGLE := deg_to_rad(-25.0)

const MOVE_TIME := 1.3

@export var monitor: Label
@export var athrill_state: Node

var place := Place.GROUND
var cargo_position := Vector2.ZERO
var cargo_angle := 0.0
var move_elapsed := 0.0
var move_start_position := Vector2.ZERO
var move_start_angle := 0.0
var ground_position := Vector2.ZERO
var ground_angle := 0.0
var moving_to_carrier := false


func _ready() -> void:
	put_on_ground(loading_position(), 0.0)
	athrill_state.state_changed.connect(on_state_changed)


func _physics_process(delta: float) -> void:
	if place == Place.MOVING:
		update_move(delta)
	elif place == Place.CARRIER:
		cargo_position = carrier_position()
		cargo_angle = monitor.robot_angle
	queue_redraw()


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
	return place == Place.GROUND and athrill_state.accepts_load()


func can_unload() -> bool:
	return place == Place.CARRIER and athrill_state.accepts_unload()


func can_reset() -> bool:
	return athrill_state.accepts_reset()


# 走行体を最初の位置へ、荷物を積み込み場所へ戻す。
func reset_scene() -> void:
	monitor.cargo_loaded = false
	put_on_ground(loading_position(), 0.0)
	monitor.reset_robot()


# 荷物が地面にあれば荷台へ載せ、荷台にあれば下ろす。
func toggle_cargo() -> void:
	if not (can_load() or can_unload()):
		return

	moving_to_carrier = place == Place.GROUND
	if not moving_to_carrier:
		monitor.cargo_loaded = false
		choose_unloading_place()

	move_start_position = cargo_position
	move_start_angle = cargo_angle
	move_elapsed = 0.0
	place = Place.MOVING


func update_move(delta: float) -> void:
	move_elapsed += delta
	var target_position := ground_position
	var target_angle := ground_angle
	if moving_to_carrier:
		target_position = carrier_position()
		target_angle = monitor.robot_angle

	if move_elapsed >= MOVE_TIME:
		if moving_to_carrier:
			cargo_position = target_position
			cargo_angle = target_angle
			place = Place.CARRIER
			monitor.cargo_loaded = true
		else:
			put_on_ground(ground_position, ground_angle)
		return

	var ratio := smoothstep(0.0, MOVE_TIME, move_elapsed)
	cargo_position = move_start_position.lerp(target_position, ratio)
	# 荷物は前後対称なので、180度以内の近い向きへ回す。
	var turn := wrapf(
		target_angle - move_start_angle, -PI * 0.5, PI * 0.5
	)
	cargo_angle = move_start_angle + turn * ratio


func put_on_ground(new_position: Vector2, new_angle: float) -> void:
	cargo_position = new_position
	cargo_angle = new_angle
	place = Place.GROUND


# 下ろす場所を、EV3RTの状態から決める。
func choose_unloading_place() -> void:
	var state: String = athrill_state.current_state
	# 状態がわからない場合は、配達先の壁の前にいるかどうかで決める。
	var at_delivery: bool = state == "P_WAIT_FOR_UNLOADING" or (
		state.is_empty()
		and monitor.robot_position.y < monitor.COURSE_CENTER.y - 100.0
	)
	if at_delivery:
		ground_position = delivery_position()
		ground_angle = 0.0
	else:
		ground_position = from_robot(SHIFTED_OFFSET)
		ground_angle = monitor.robot_angle + SHIFTED_ANGLE


# Athrillを起動し直したら、走行体と荷物を最初の状態へ戻す。
func on_state_changed(state: String) -> void:
	if state == "P_INIT":
		reset_scene()


func loading_position() -> Vector2:
	return monitor.COURSE_CENTER + LOADING_OFFSET


func delivery_position() -> Vector2:
	return monitor.COURSE_CENTER + DELIVERY_OFFSET


func carrier_position() -> Vector2:
	return from_robot(CARRIER_OFFSET)


func from_robot(offset: Vector2) -> Vector2:
	return monitor.robot_position + offset.rotated(monitor.robot_angle)


# 画像は長いほうが縦なので、進行方向（+x）に合わせて90度回す。
func _draw() -> void:
	draw_set_transform(cargo_position, cargo_angle + PI * 0.5)
	# 上から見ると枠だけで目立たないため、中を塗って見分けやすくする。
	draw_rect(
		Rect2(-CARGO_CONTENT_SIZE * 0.5, CARGO_CONTENT_SIZE),
		CARGO_COLOR
	)
	draw_texture_rect(
		CARGO_TEXTURE, Rect2(-CARGO_SIZE * 0.5, CARGO_SIZE), false
	)
