class_name CameraRig
extends Camera3D
## Third-person camera. Its angle is set by the side Kong is on, and it eases
## (never snaps) toward the next side when he rounds a corner. Height follows his row.

var kong: Kong
var tuning: Tuning
var target_yaw := 0.0
var yaw := 0.0
var focus := Vector3.ZERO
var _shake_left := 0.0
var _shake_strength := 0.0


func setup(p_kong: Kong, p_tuning: Tuning) -> void:
	kong = p_kong
	tuning = p_tuning
	kong.turned_corner.connect(_on_turned_corner)
	target_yaw = kong.facing_yaw
	yaw = target_yaw
	focus = kong.position
	_place(0.0)


func shake(seconds: float, strength: float = 0.35) -> void:
	_shake_left = seconds
	_shake_strength = strength


func _on_turned_corner(direction: int) -> void:
	target_yaw += direction * PI * 0.5


func _process(delta: float) -> void:
	_place(delta)


func _place(delta: float) -> void:
	# Frame-rate independent easing.
	var turn_w := 1.0 - exp(-tuning.camera_turn_speed * delta)
	var follow_w := 1.0 - exp(-tuning.camera_follow_speed * delta)
	yaw = lerpf(yaw, target_yaw, turn_w)
	focus = focus.lerp(kong.position, follow_w)
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	position = focus + back * tuning.camera_distance + Vector3.UP * tuning.camera_height_offset
	look_at(focus + Vector3.UP * tuning.camera_look_up, Vector3.UP)
	if _shake_left > 0.0:
		_shake_left -= delta
		var k := _shake_strength * clampf(_shake_left * 3.0, 0.0, 1.0)
		position += Vector3(randf_range(-k, k), randf_range(-k, k), 0.0)
