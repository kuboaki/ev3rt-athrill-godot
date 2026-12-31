extends Node

const BODY_OFFSET := 32
const MOTOR_OFFSET := 4
const POWER_A_OFFSET := BODY_OFFSET + MOTOR_OFFSET
const POWER_C_OFFSET := BODY_OFFSET + MOTOR_OFFSET + 2 * 4
const SENSOR_OFFSET := 4
const REFLECT_INDEX := 2
const ULTRASONIC_INDEX := 21
const TOUCH_0_INDEX := 27
const TOUCH_1_INDEX := 30

var rx_path := ""
const CARRIER_ON_RATIO := 0.5

var cargo_loaded := false

@export var transporter: Node3D
@export var cargo: Node3D

var tx_path := ""
var last_power_a := 999
var last_power_c := 999

const COURSE_HORIZONTAL_STRAIGHT := 0.300
const COURSE_VERTICAL_STRAIGHT := 0.094
const COURSE_CORNER_RADIUS := 0.145
const COURSE_ARC_SEGMENTS := 24

const LINE_HALF_WIDTH := 0.026 * 0.5
const REFLECT_ON_LINE := 5
const REFLECT_OFF_LINE := 50

var color_sensor_point: Node3D
var course_points := PackedVector2Array()
var reflect_value := REFLECT_ON_LINE

const ULTRASONIC_NO_DETECTION_MM := 2550
const ULTRASONIC_MAX_DISTANCE_M := 2.55

@export var delivery_wall: MeshInstance3D

var ultrasonic_origin: Node3D
var ultrasonic_distance_mm := ULTRASONIC_NO_DETECTION_MM

@export var ultrasonic_ray: MeshInstance3D

# 後退量がこの割合に達したら、タッチセンサーをONにする（暫定値）。
const BUMPER_ON_RATIO := 0.5
const BUMPER_MIN_FACING := 0.2
const BUMPER_MAX_DEPTH_M := 0.05
const BUMPER_SAMPLES_PER_SEGMENT := 20
const GARAGE_WALL_WIDTH_M := 0.120
const WALL_HALF_THICKNESS_M := 0.005 * 0.5

@export var garage_wall: MeshInstance3D

var bumper_point: Node3D
var bumper_pressed := false

const BUMPER_LEFT_SHOULDER_OFFSET := Vector3(
	-0.0811,
	0.0,
	0.02117
)
const BUMPER_LEFT_NOSE_OFFSET := Vector3(
	-0.0650,
	0.0,
	0.0
)
const BUMPER_RIGHT_NOSE_OFFSET := Vector3(
	0.0651,
	0.0,
	0.0
)
const BUMPER_RIGHT_SHOULDER_OFFSET := Vector3(
	0.0816,
	0.0,
	0.02117
)

# 環境変数EV3RT_TIMING_LOG=1のときだけ、Athrillとのやりとりの遅れを表示する。
const TIMING_LOG_INTERVAL_US := 5_000_000
const MICON_SIMTIME_OFFSET := 8

var timing_log_enabled := false
var timing_log_start_us := 0
var timing_log_start_micon_us := 0
var timing_frames := 0
var timing_last_frame_us := 0
var timing_max_frame_us := 0
var timing_last_micon_us := 0
var timing_last_micon_change_us := 0
var timing_max_micon_stall_us := 0
var timing_expected_line := -1
var timing_waiting := false
var timing_wait_start_us := 0
var timing_reaction_count := 0
var timing_reaction_total_us := 0
var timing_reaction_max_us := 0

var ultrasonic_ray_mesh: CylinderMesh
var ultrasonic_ray_material: StandardMaterial3D

func _ready() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	var default_vdev_dir := project_dir.path_join(
		"../../ev3rt-athrill-v850e2m/"
		+ "sdk/uml_seminar_ev3/sample04-01-stm"
	).simplify_path()

	var vdev_dir := OS.get_environment("EV3RT_VDEV_DIR")
	if vdev_dir.is_empty():
		vdev_dir = default_vdev_dir

	tx_path = vdev_dir.path_join("athrill_mmap.bin")
	rx_path = vdev_dir.path_join("unity_mmap.bin")
	
	if transporter != null:
		color_sensor_point = transporter.find_child(
			"ColorSensorPoint",
			true,
			false
		) as Node3D
		ultrasonic_origin = transporter.find_child(
			"UltrasonicSensorOrigin",
			true,
			false
		) as Node3D
		bumper_point = transporter.find_child(
			"BumperFrontExtreme",
			true,
			false
		) as Node3D

	build_course_points()

	if color_sensor_point == null:
		push_error("ColorSensorPoint was not found")
	if ultrasonic_origin == null:
		push_error("UltrasonicSensorOrigin was not found")
	if delivery_wall == null:
		push_error("DeliveryWall was not assigned")
	if bumper_point == null:
		push_error("BumperCompatibilityPoint was not found")
	if garage_wall == null:
		push_error("GarageWall was not assigned")
		
	setup_ultrasonic_ray_visual()
	update_cargo_visibility()
	timing_log_enabled = OS.get_environment("EV3RT_TIMING_LOG") == "1"

func _process(_delta: float) -> void:
	if timing_log_enabled:
		update_timing_frame()

func _physics_process(_delta: float) -> void:
	if transporter != null:
		transporter.cargo_on_carrier = cargo_loaded

	update_color_sensor()
	update_ultrasonic_sensor()
	update_bumper_sensor()
	update_ultrasonic_ray_visual()
	write_vdev_rx()
	read_vdev_tx()


func read_vdev_tx() -> void:
	if not FileAccess.file_exists(tx_path):
		return

	var file := FileAccess.open(tx_path, FileAccess.READ)
	if file == null:
		return

	var data := file.get_buffer(64)
	file.close()

	if data.size() < 48:
		return

	if data.slice(0, 4).get_string_from_ascii() != "ETTX":
		return

	var power_a := data.decode_s32(POWER_A_OFFSET)
	var power_c := data.decode_s32(POWER_C_OFFSET)

	if timing_log_enabled:
		update_timing_exchange(
			data.decode_u64(MICON_SIMTIME_OFFSET),
			power_a,
			power_c
		)

	if transporter != null:
		transporter.set_motor_power(power_a, power_c)

	if (
		power_a != last_power_a
		or power_c != last_power_c
	):
		print(
			"Motor changed: A=",
			power_a,
			" C=",
			power_c
		)
		last_power_a = power_a
		last_power_c = power_c
		
# 描画の間隔を記録し、一定時間ごとに集計を表示する。
func update_timing_frame() -> void:
	var now := Time.get_ticks_usec()
	if timing_last_frame_us > 0:
		timing_max_frame_us = maxi(
			timing_max_frame_us,
			now - timing_last_frame_us
		)
	timing_last_frame_us = now
	timing_frames += 1

	if timing_log_start_us == 0:
		reset_timing_log(now)
		return

	var elapsed := now - timing_log_start_us
	if elapsed < TIMING_LOG_INTERVAL_US:
		return

	var reaction_average := 0.0
	if timing_reaction_count > 0:
		reaction_average = (
			timing_reaction_total_us / 1000.0 / timing_reaction_count
		)

	print(
		"[timing] fps=%.0f frame_max=%.0fms athrill_speed=%.2f "
		% [
			timing_frames * 1_000_000.0 / elapsed,
			timing_max_frame_us / 1000.0,
			float(timing_last_micon_us - timing_log_start_micon_us)
				/ elapsed,
		]
		+ "athrill_stall_max=%.0fms reaction_avg=%.0fms reaction_max=%.0fms n=%d"
		% [
			timing_max_micon_stall_us / 1000.0,
			reaction_average,
			timing_reaction_max_us / 1000.0,
			timing_reaction_count,
		]
	)
	reset_timing_log(now)


func reset_timing_log(now: int) -> void:
	timing_log_start_us = now
	timing_log_start_micon_us = timing_last_micon_us
	timing_frames = 0
	timing_max_frame_us = 0
	timing_max_micon_stall_us = 0
	timing_reaction_count = 0
	timing_reaction_total_us = 0
	timing_reaction_max_us = 0


# Athrillの時計が止まった時間と、反射値が変わってからモーターの指令が
# 変わるまでの時間を記録する。
func update_timing_exchange(
	micon_us: int,
	power_a: int,
	power_c: int
) -> void:
	var now := Time.get_ticks_usec()
	if timing_last_micon_change_us > 0:
		timing_max_micon_stall_us = maxi(
			timing_max_micon_stall_us,
			now - timing_last_micon_change_us
		)
	if micon_us != timing_last_micon_us:
		timing_last_micon_us = micon_us
		timing_last_micon_change_us = now

	var running := (power_a != 0) != (power_c != 0)
	var line := 1 if reflect_value == REFLECT_ON_LINE else 0
	if not running:
		timing_waiting = false
		timing_expected_line = line
		return

	if line != timing_expected_line:
		timing_expected_line = line
		timing_waiting = true
		timing_wait_start_us = now

	# ライン上なら左を止め、ライン外なら右を止める。
	if timing_waiting and (power_a == 0) == (line == 1):
		var reaction := now - timing_wait_start_us
		timing_waiting = false
		timing_reaction_count += 1
		timing_reaction_total_us += reaction
		timing_reaction_max_us = maxi(timing_reaction_max_us, reaction)


func sensor_file_offset(index: int) -> int:
	return BODY_OFFSET + SENSOR_OFFSET + index * 4


func write_vdev_rx() -> void:
	if not FileAccess.file_exists(rx_path):
		return

	var file := FileAccess.open(rx_path, FileAccess.READ_WRITE)
	if file == null:
		return

	file.seek(0)
	file.store_buffer("ETRX".to_ascii_buffer())
	file.store_32(1)
	file.store_64(0)
	file.store_64(0)
	file.store_32(512)
	file.store_32(512)

	# 第1段階では安全な固定値。
	file.seek(sensor_file_offset(REFLECT_INDEX))
	file.store_32(reflect_value)

	file.seek(sensor_file_offset(ULTRASONIC_INDEX))
	file.store_32(ultrasonic_distance_mm)

	file.seek(sensor_file_offset(TOUCH_0_INDEX))
	file.store_32(4095 if bumper_pressed else 0)

	file.seek(sensor_file_offset(TOUCH_1_INDEX))
	file.store_32(4095 if is_carrier_pressed() else 0)

	file.flush()
	file.close()
	
func _unhandled_input(event: InputEvent) -> void:
	if not (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):
		return

	if (
		event.keycode == KEY_L
		or event.physical_keycode == KEY_L
	):
		cargo_loaded = not cargo_loaded
		update_cargo_visibility()
		print("Cargo loaded: ", cargo_loaded)

func build_course_points() -> void:
	course_points.clear()

	var corner_x := COURSE_HORIZONTAL_STRAIGHT * 0.5
	var corner_z := COURSE_VERTICAL_STRAIGHT * 0.5

	append_course_arc(
		Vector2(corner_x, -corner_z),
		-PI * 0.5
	)
	append_course_arc(
		Vector2(corner_x, corner_z),
		0.0
	)
	append_course_arc(
		Vector2(-corner_x, corner_z),
		PI * 0.5
	)
	append_course_arc(
		Vector2(-corner_x, -corner_z),
		PI
	)

	if not course_points.is_empty():
		course_points.append(course_points[0])


func append_course_arc(
	center: Vector2,
	start_angle: float
) -> void:
	for step in range(COURSE_ARC_SEGMENTS + 1):
		var ratio := float(step) / float(COURSE_ARC_SEGMENTS)
		var angle := start_angle + ratio * PI * 0.5

		course_points.append(
			center
			+ Vector2(cos(angle), sin(angle))
			* COURSE_CORNER_RADIUS
		)


func distance_to_course(point: Vector2) -> float:
	var minimum_distance := INF

	for index in range(course_points.size() - 1):
		var closest := Geometry2D.get_closest_point_to_segment(
			point,
			course_points[index],
			course_points[index + 1]
		)
		minimum_distance = min(
			minimum_distance,
			point.distance_to(closest)
		)

	return minimum_distance


func update_color_sensor() -> void:
	if color_sensor_point == null:
		reflect_value = REFLECT_OFF_LINE
		return

	var sensor_world := color_sensor_point.global_position
	var sensor_on_course := Vector2(
		sensor_world.x,
		sensor_world.z
	)

	reflect_value = (
		REFLECT_ON_LINE
		if distance_to_course(sensor_on_course)
			<= LINE_HALF_WIDTH
		else REFLECT_OFF_LINE
	)

# Stage 1 compatibility model:
# Use one center ray to match the verified 2D implementation.
# A future physical model may replace this with a conical field of view.
func update_ultrasonic_sensor() -> void:
	ultrasonic_distance_mm = ULTRASONIC_NO_DETECTION_MM

	if (
		ultrasonic_origin == null
		or delivery_wall == null
	):
		return

	var ray_start_3d := ultrasonic_origin.global_position
	var ray_direction_3d := (
		ultrasonic_origin.global_transform.basis.x
	).normalized()

	var ray_start := Vector2(
		ray_start_3d.x,
		ray_start_3d.z
	)
	var ray_end := ray_start + Vector2(
		ray_direction_3d.x,
		ray_direction_3d.z
	) * ULTRASONIC_MAX_DISTANCE_M

	var wall_half_width := 0.080 * 0.5
	var wall_center := Vector2(
		delivery_wall.global_position.x,
		delivery_wall.global_position.z
	)
	var wall_start := wall_center + Vector2(
		-wall_half_width,
		0.0
	)
	var wall_end := wall_center + Vector2(
		wall_half_width,
		0.0
	)

	var hit = Geometry2D.segment_intersects_segment(
		ray_start,
		ray_end,
		wall_start,
		wall_end
	)

	if hit != null:
		ultrasonic_distance_mm = int(
			ray_start.distance_to(hit) * 1000.0
		)
		

func setup_ultrasonic_ray_visual() -> void:
	if ultrasonic_ray == null:
		push_error("UltrasonicRay was not assigned")
		return

	ultrasonic_ray_mesh = CylinderMesh.new()
	ultrasonic_ray_mesh.top_radius = 0.0015
	ultrasonic_ray_mesh.bottom_radius = 0.0015
	ultrasonic_ray_mesh.height = 0.40

	ultrasonic_ray_material = StandardMaterial3D.new()
	ultrasonic_ray_material.shading_mode = (
		BaseMaterial3D.SHADING_MODE_UNSHADED
	)
	ultrasonic_ray_material.albedo_color = Color(
		0.15,
		0.8,
		1.0
	)

	ultrasonic_ray_mesh.material = ultrasonic_ray_material
	ultrasonic_ray.mesh = ultrasonic_ray_mesh
	
func update_ultrasonic_ray_visual() -> void:
	if (
		ultrasonic_ray == null
		or ultrasonic_origin == null
		or ultrasonic_ray_mesh == null
		or ultrasonic_ray_material == null
	):
		return

	var detected := (
		ultrasonic_distance_mm
		< ULTRASONIC_NO_DETECTION_MM
	)
	var length_m := (
		float(ultrasonic_distance_mm) / 1000.0
		if detected
		else 0.40
	)

	ultrasonic_ray_mesh.height = length_m
	ultrasonic_ray_material.albedo_color = (
		Color(1.0, 0.25, 0.15)
		if detected
		else Color(0.15, 0.8, 1.0)
	)

	var start := ultrasonic_origin.global_position
	var direction := (
		ultrasonic_origin.global_transform.basis.x
	).normalized()
	var midpoint := start + direction * length_m * 0.5

	ultrasonic_ray.global_position = midpoint

	var up := Vector3.UP
	var axis := up.cross(direction)
	var dot: float = clampf(
		up.dot(direction),
		-1.0,
		1.0
	)

	if axis.length_squared() > 0.000001:
		ultrasonic_ray.global_basis = Basis(
			axis.normalized(),
			acos(dot)
		)


# 車庫壁に当たった分だけバンパーを後退させ、途中でセンサーをONにする。
# 後退しきった後は、壁が車体を止める。
func update_bumper_sensor() -> void:
	bumper_pressed = false

	if (
		bumper_point == null
		or garage_wall == null
		or transporter == null
	):
		return

	var wall_center := Vector2(
		garage_wall.global_position.x,
		garage_wall.global_position.z
	)
	var lateral_3d := garage_wall.global_transform.basis.x
	var lateral := Vector2(lateral_3d.x, lateral_3d.z).normalized()
	# 壁から見て、走行体のいる側を正とする法線。
	var normal := Vector2(-lateral.y, lateral.x)
	var robot := Vector2(
		transporter.global_position.x,
		transporter.global_position.z
	)
	if normal.dot(robot - wall_center) < 0.0:
		normal = -normal

	# バンパーが後退する向き（車体の後方）と、壁の法線との傾き。
	var backward_3d := transporter.global_transform.basis.z
	var backward := Vector2(backward_3d.x, backward_3d.z).normalized()
	var facing := backward.dot(normal)

	var retraction := 0.0
	if facing > BUMPER_MIN_FACING:
		retraction = (
			bumper_penetration(wall_center, lateral, normal) / facing
		)

	var limit: float = transporter.BUMPER_MAX_RETRACTION
	if retraction > limit:
		var correction := normal * (retraction - limit) * facing
		transporter.block_motion(
			Vector3(correction.x, 0.0, correction.y)
		)
		retraction = limit

	transporter.set_bumper_retraction(retraction)
	bumper_pressed = retraction >= limit * BUMPER_ON_RATIO


# 解放時のバンパー前面が、壁の手前の面を越えている深さ（m）を求める。
func bumper_penetration(
	wall_center: Vector2,
	lateral: Vector2,
	normal: Vector2
) -> float:
	var outline := [
		bumper_outline_point(BUMPER_LEFT_SHOULDER_OFFSET),
		bumper_outline_point(BUMPER_LEFT_NOSE_OFFSET),
		bumper_outline_point(BUMPER_RIGHT_NOSE_OFFSET),
		bumper_outline_point(BUMPER_RIGHT_SHOULDER_OFFSET),
	]
	var deepest := 0.0

	for index in range(outline.size() - 1):
		for step in range(BUMPER_SAMPLES_PER_SEGMENT + 1):
			var point: Vector2 = outline[index].lerp(
				outline[index + 1],
				float(step) / BUMPER_SAMPLES_PER_SEGMENT
			)
			var offset := point - wall_center
			if absf(offset.dot(lateral)) > GARAGE_WALL_WIDTH_M * 0.5:
				continue
			var depth := WALL_HALF_THICKNESS_M - offset.dot(normal)
			# 壁の向こう側にいるときは、当たっているとみなさない。
			if depth < BUMPER_MAX_DEPTH_M:
				deepest = maxf(deepest, depth)

	return deepest


func bumper_outline_point(offset: Vector3) -> Vector2:
	var point_3d := bumper_point.to_global(offset)
	return Vector2(point_3d.x, point_3d.z)

func update_cargo_visibility() -> void:
	if cargo != null:
		cargo.visible = cargo_loaded


# 荷台が荷物の重さで半分以上傾いたら、タッチセンサーをONにする。
# 荷台の自重で押される分は遊びなので、ONにしない。
func is_carrier_pressed() -> bool:
	if transporter == null:
		return cargo_loaded

	return transporter.carrier_load_ratio() >= CARRIER_ON_RATIO
