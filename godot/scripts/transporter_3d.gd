extends Node3D

const INITIAL_POSITION := Vector3(0.08, 0.0, 0.248)
const INITIAL_YAW := PI * 0.5

# power 20で0.105m/s。実機の周回時間に合わせた値（docs/physical_model.md）。
const MOTOR_SPEED_SCALE := 0.00525
# モーターの速さが指令値へ近づく時定数（秒）。実機の振れの周期に合わせた値。
const MOTOR_TIME_CONSTANT := 0.20
const WHEEL_DISTANCE := 0.118

# 車輪の回転表示。車輪と一緒に回る部品は、タイヤ、ホイール、車軸、白い目印。
const WHEEL_RADIUS := 0.028
const LEFT_WHEEL_PARTS: Array[String] = [
	"41897_dat_001",
	"56908_dat_001",
	"55013_dat_001",
	"41669_dat_001",
]
const RIGHT_WHEEL_PARTS: Array[String] = [
	"41897_dat",
	"56908_dat",
	"55013_dat",
	"41669_dat",
]

var motor_power_a := 0
var motor_power_c := 0
var left_speed := 0.0
var right_speed := 0.0
var yaw := INITIAL_YAW

var left_wheel: Node3D
var right_wheel: Node3D


func _ready() -> void:
	left_wheel = create_wheel("LeftWheel", LEFT_WHEEL_PARTS)
	right_wheel = create_wheel("RightWheel", RIGHT_WHEEL_PARTS)
	reset_robot()


func _physics_process(delta: float) -> void:
	update_robot(delta)


func reset_robot() -> void:
	position = INITIAL_POSITION
	yaw = INITIAL_YAW
	left_speed = 0.0
	right_speed = 0.0
	rotation = Vector3(0.0, yaw, 0.0)
	left_wheel.rotation.x = 0.0
	right_wheel.rotation.x = 0.0


# 車軸の中心に回転用のノードを作り、車輪の部品をまとめて移す。
func create_wheel(
	wheel_name: String,
	part_names: Array[String]
) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = wheel_name
	add_child(wheel)
	wheel.position = Vector3(0.0, WHEEL_RADIUS, 0.0)

	for part_name in part_names:
		var part := find_child(part_name, true, false)
		if part == null:
			push_error("Wheel part was not found: " + part_name)
			continue
		part.reparent(wheel)

	return wheel


# 前進（-Z方向）するとき、車輪はX軸まわりに負の向きへ回る。
func rotate_wheel(wheel: Node3D, distance: float) -> void:
	wheel.rotation.x = wrapf(
		wheel.rotation.x - distance / WHEEL_RADIUS,
		-PI,
		PI
	)


func update_robot(delta: float) -> void:
	# 指令値へ一次遅れで近づける。
	var response := 1.0 - exp(-delta / MOTOR_TIME_CONSTANT)
	left_speed += (
		float(motor_power_a) * MOTOR_SPEED_SCALE - left_speed
	) * response
	right_speed += (
		float(motor_power_c) * MOTOR_SPEED_SCALE - right_speed
	) * response

	var linear_speed := (left_speed + right_speed) * 0.5
	# GodotのY軸まわりの回転は、上から見て左旋回が正。
	var angular_speed := (
		right_speed - left_speed
	) / WHEEL_DISTANCE

	yaw += angular_speed * delta
	rotation.y = yaw

	var forward := -global_transform.basis.z
	position += forward * linear_speed * delta

	rotate_wheel(left_wheel, left_speed * delta)
	rotate_wheel(right_wheel, right_speed * delta)


func set_motor_power(
	power_a: int,
	power_c: int
) -> void:
	motor_power_a = power_a
	motor_power_c = power_c


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_SPACE
	):
		reset_robot()
