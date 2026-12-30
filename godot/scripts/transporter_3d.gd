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

# バンパーの後退表示。上のヒンジ（3749）を中心に、下側が後ろへ回る。
const BUMPER_HINGE_POSITION := Vector3(0.0, 0.0828, -0.0907)
# ヒンジから前端までの長さと、解放時に前へ傾いている角度。
const BUMPER_ARM_LENGTH := 0.0646
const BUMPER_REST_ANGLE := deg_to_rad(26.5)
# 解放時から、押し切ったときまでの回転角（CADの309度から323度まで）。
const BUMPER_MAX_ROTATION := deg_to_rad(14.0)
# 押し切ったときの前端の後退量（約15mm）。
const BUMPER_MAX_RETRACTION := 0.0148
const BUMPER_PARTS: Array[String] = [
	"40490_dat",
	"40490_dat_001",
	"32140_dat_004",
	"32523_dat_002",
	"4519_dat_002",
	"6558_dat_008",
	"6558_dat_009",
	"6558_dat_010",
	"43093_dat_012",
	"43093_dat_013",
	"63869_dat",
	"63869_dat_001",
	"2780_dat_018",
	"2780_dat_019",
	"2780_dat_020",
	"2780_dat_021",
	"32073_dat_002",
	"33299_dat",
	"3708_dat",
	"42003_dat",
	"42003_dat_001",
	"32525_dat",
	"59443_dat_002",
	"32348_dat_002",
	"32348_dat_003",
]

# バンパー用タッチセンサーの赤い爪。押し切ると本体の中へ4mm入る。
const BUMPER_SENSOR_PART := "95648_dat"
const TOUCH_CLAW_SURFACE := 3
const TOUCH_CLAW_TRAVEL := 0.004

var motor_power_a := 0
var motor_power_c := 0
var left_speed := 0.0
var right_speed := 0.0
var yaw := INITIAL_YAW

var left_wheel: Node3D
var right_wheel: Node3D
var bumper: Node3D
var bumper_claw: Node3D


func _ready() -> void:
	var axle_position := Vector3(0.0, WHEEL_RADIUS, 0.0)
	left_wheel = create_pivot(
		"LeftWheel", axle_position, LEFT_WHEEL_PARTS
	)
	right_wheel = create_pivot(
		"RightWheel", axle_position, RIGHT_WHEEL_PARTS
	)
	bumper = create_pivot(
		"MovingBumper", BUMPER_HINGE_POSITION, BUMPER_PARTS
	)
	bumper_claw = split_touch_claw(BUMPER_SENSOR_PART)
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
	set_bumper_retraction(0.0)


# 回転の中心にノードを作り、一緒に動く部品をまとめて移す。
func create_pivot(
	pivot_name: String,
	pivot_position: Vector3,
	part_names: Array[String]
) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	add_child(pivot)
	pivot.position = pivot_position

	for part_name in part_names:
		var part := find_child(part_name, true, false)
		if part == null:
			push_error("Moving part was not found: " + part_name)
			continue
		part.reparent(pivot)

	return pivot


# タッチセンサーのメッシュを、本体と赤い爪に分ける。
# 返すノードを動かすと、爪だけが車体の座標で動く。
func split_touch_claw(sensor_name: String) -> Node3D:
	var claw_pivot := Node3D.new()
	claw_pivot.name = "TouchClaw_" + sensor_name
	add_child(claw_pivot)

	var sensor := find_child(
		sensor_name, true, false
	) as MeshInstance3D
	if (
		sensor == null
		or sensor.mesh.get_surface_count() <= TOUCH_CLAW_SURFACE
	):
		push_error("Touch sensor claw was not found: " + sensor_name)
		return claw_pivot

	var source := sensor.mesh
	var body_mesh := ArrayMesh.new()
	var claw_mesh := ArrayMesh.new()
	for index in range(source.get_surface_count()):
		var target := (
			claw_mesh if index == TOUCH_CLAW_SURFACE else body_mesh
		)
		target.add_surface_from_arrays(
			Mesh.PRIMITIVE_TRIANGLES,
			source.surface_get_arrays(index)
		)
		target.surface_set_material(
			target.get_surface_count() - 1,
			source.surface_get_material(index)
		)

	var claw := MeshInstance3D.new()
	claw.mesh = claw_mesh
	claw_pivot.add_child(claw)
	claw.global_transform = sensor.global_transform
	sensor.mesh = body_mesh
	return claw_pivot


# バンパー前端の後退量（m）を、ヒンジまわりの角度と爪の位置へ反映する。
func set_bumper_retraction(retraction: float) -> void:
	var rotation_angle := BUMPER_REST_ANGLE - asin(
		sin(BUMPER_REST_ANGLE)
		- clampf(retraction, 0.0, BUMPER_MAX_RETRACTION)
			/ BUMPER_ARM_LENGTH
	)
	bumper.rotation.x = -rotation_angle
	bumper_claw.position.z = (
		TOUCH_CLAW_TRAVEL * rotation_angle / BUMPER_MAX_ROTATION
	)


# バンパーを押し切った後は、壁が車体を止める。
func block_motion(correction: Vector3) -> void:
	global_position += correction
	left_speed = 0.0
	right_speed = 0.0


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
