class_name Helicopter
extends Node3D
## A firefighting helicopter that makes one spray run, then leaves.
##   1. ARRIVE  flies in and hovers off the side Kong is on
##   2. WARN    marks the target area on the wall (blue = water, white = CO2)
##   3. SPRAY   sprays the area; while it lands, main.gd checks every frame if Kong is in it
##   4. LEAVE   flies away and deletes itself
## The body is a placeholder; swap _build_placeholder() for your Maya model later.

signal finished(heli: Helicopter) ## gone; main.gd can send the next one
signal warned(heli: Helicopter) ## the target area just lit up
signal spray_started(heli: Helicopter)

enum State { ARRIVE, WARN, SPRAY, LEAVE }

const WATER_COLOR := Color(0.3, 0.6, 1.0)
const CO2_COLOR := Color(0.92, 0.95, 1.0)
const NOZZLE := Vector3(0.0, -0.7, -1.9) ## local position the spray comes out of

var is_co2 := false
var side := 0
var col0 := 0
var col1 := 0
var row0 := 0
var row1 := 0

var grid: TowerGrid
var tuning: Tuning
var kong: Kong
var state := State.ARRIVE
var _time := 0.0
var hit_kong := false ## set by main.gd so each run hits Kong at most once
var _rotor: Node3D
var _warning: MeshInstance3D
var _warning_mat: StandardMaterial3D
var _spray: CPUParticles3D
var _rotor_sound: AudioStreamPlayer3D
var _searchlight: SpotLight3D


func setup(p_grid: TowerGrid, p_tuning: Tuning, p_kong: Kong, p_side: int, p_is_co2: bool) -> void:
	grid = p_grid
	tuning = p_tuning
	kong = p_kong
	side = p_side
	is_co2 = p_is_co2
	_build_placeholder()
	# Searchlight sweeping onto Kong (night look).
	_searchlight = SpotLight3D.new()
	_searchlight.light_color = Color(1.0, 0.97, 0.9)
	_searchlight.light_energy = 12.0
	_searchlight.spot_range = 70.0
	_searchlight.spot_angle = 12.0
	_searchlight.light_volumetric_fog_energy = 4.0 # a visible beam through the smoke
	_searchlight.position = Vector3(0.0, -0.9, -1.2)
	add_child(_searchlight)
	var loop := Sfx.load_loop("rotor")
	if loop != null:
		_rotor_sound = AudioStreamPlayer3D.new()
		_rotor_sound.stream = loop
		_rotor_sound.unit_size = 18.0
		_rotor_sound.volume_db = -4.0
		add_child(_rotor_sound)
		_rotor_sound.play()

	# Hover off to one side and above Kong so it doesn't block the camera.
	var n := TowerGrid.side_normal(side)
	var t := TowerGrid.side_tangent(side)
	var lateral := (grid.half_width + 3.0) * (1.0 if randf() < 0.5 else -1.0)
	var hover := n * (grid.half_width + tuning.heli_distance) + t * lateral \
		+ Vector3.UP * (grid.row_height(kong.row) + tuning.heli_height_above_kong)
	position = hover + n * 35.0 + t * lateral * 3.0 + Vector3.UP * 15.0
	_face_building()

	var tween := create_tween()
	tween.tween_property(self, "position", hover, tuning.heli_arrive_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_begin_warning)


## True while the spray is actually reaching the wall.
func is_landing() -> bool:
	return state == State.SPRAY and _time >= _spray.lifetime


## True if this cell is inside the spray area.
func zone_has(s: int, c: int, r: int) -> bool:
	return s == side and c >= col0 and c <= col1 and r >= row0 and r <= row1


func _process(delta: float) -> void:
	_rotor.rotate_y(28.0 * delta)
	if is_instance_valid(kong) and _searchlight.global_position.distance_to(kong.global_position) > 0.5:
		_searchlight.look_at(kong.global_position, Vector3.UP)
	_time += delta
	match state:
		State.ARRIVE:
			_face_building()
		State.WARN:
			# Flash faster as the spray gets closer.
			var k := _time / tuning.spray_warning_time
			var a := 0.25 + 0.35 * (0.5 + 0.5 * sin(_time * lerpf(8.0, 25.0, k)))
			_warning_mat.albedo_color.a = a
			if _time >= tuning.spray_warning_time:
				_begin_spray()
		State.SPRAY:
			if _time >= tuning.spray_duration:
				_begin_leave()


func _begin_warning() -> void:
	# Aim at Kong's area if he's still on this side; otherwise a random spot.
	var cols := mini(tuning.spray_zone_columns, grid.columns)
	var rows := mini(tuning.spray_zone_rows, grid.rows)
	if kong.side == side:
		col0 = clampi(kong.column - randi_range(0, cols - 1), 0, grid.columns - cols)
	else:
		col0 = randi_range(0, grid.columns - cols)
	col1 = col0 + cols - 1
	row0 = clampi(kong.row - 1, 0, grid.rows - rows)
	row1 = row0 + rows - 1

	_warning_mat = StandardMaterial3D.new()
	_warning_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warning_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_warning_mat.albedo_color = CO2_COLOR if is_co2 else WATER_COLOR
	var quad := QuadMesh.new()
	quad.size = Vector2(cols * grid.cell, rows * grid.cell)
	_warning = MeshInstance3D.new()
	_warning.mesh = quad
	_warning.material_override = _warning_mat
	_warning.top_level = true
	add_child(_warning)
	_warning.global_position = _zone_center(0.06)
	_warning.global_rotation = Vector3(0.0, TowerGrid.side_yaw(side), 0.0)

	var label := Label3D.new()
	label.text = "CO2" if is_co2 else "WATER"
	label.font_size = 64
	label.outline_size = 14
	label.pixel_size = 0.012
	label.modulate = _warning_mat.albedo_color
	label.position = Vector3(0.0, 0.0, 0.05)
	_warning.add_child(label)

	_set_state(State.WARN)
	warned.emit(self)


func _begin_spray() -> void:
	_warning_mat.albedo_color.a = 0.6
	var nozzle := to_global(NOZZLE)
	var target := _zone_center(0.0)
	var dist := nozzle.distance_to(target)
	var speed := 30.0
	var half_size := maxf(tuning.spray_zone_columns, tuning.spray_zone_rows) * grid.cell * 0.5

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(CO2_COLOR, 0.55) if is_co2 else Color(WATER_COLOR, 0.8)
	var drop := SphereMesh.new()
	drop.radius = 0.25 if is_co2 else 0.12
	drop.height = drop.radius * 2.0
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = mat

	_spray = CPUParticles3D.new()
	_spray.top_level = true
	add_child(_spray)
	_spray.global_position = nozzle
	_spray.mesh = drop
	_spray.amount = 220
	_spray.lifetime = dist / speed
	_spray.direction = (target - nozzle).normalized()
	_spray.spread = rad_to_deg(atan2(half_size, dist))
	_spray.initial_velocity_min = speed * 0.9
	_spray.initial_velocity_max = speed
	_spray.gravity = Vector3(0.0, -3.0, 0.0)
	_spray.scale_amount_min = 0.6
	_spray.scale_amount_max = 1.6
	_spray.emitting = true
	_set_state(State.SPRAY)
	spray_started.emit(self)


func _begin_leave() -> void:
	_spray.emitting = false
	_warning.queue_free()
	_set_state(State.LEAVE)
	var away := position + TowerGrid.side_normal(side) * 40.0 + Vector3.UP * 20.0
	var tween := create_tween()
	tween.tween_property(self, "position", away, 2.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_on_gone)


func _on_gone() -> void:
	finished.emit(self)
	queue_free()


func _set_state(s: State) -> void:
	state = s
	_time = 0.0


func _zone_center(out: float) -> Vector3:
	return grid.cell_to_world(side, (col0 + col1) * 0.5, (row0 + row1) * 0.5, out)


func _face_building() -> void:
	var target := Vector3(0.0, position.y, 0.0)
	if position.distance_to(target) > 0.1:
		look_at(target, Vector3.UP)


func _build_placeholder() -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.8, 0.12, 0.1)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.14)

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.9
	capsule.height = 3.6
	body.mesh = capsule
	body.material_override = red
	body.rotation_degrees.x = 90.0 # lie along Z; -Z is the nose
	add_child(body)

	var tail := MeshInstance3D.new()
	var tail_box := BoxMesh.new()
	tail_box.size = Vector3(0.25, 0.3, 3.2)
	tail.mesh = tail_box
	tail.material_override = red
	tail.position = Vector3(0.0, 0.3, 3.0)
	add_child(tail)

	var fin := MeshInstance3D.new()
	var fin_box := BoxMesh.new()
	fin_box.size = Vector3(0.1, 1.0, 0.6)
	fin.mesh = fin_box
	fin.material_override = red
	fin.position = Vector3(0.0, 0.7, 4.4)
	add_child(fin)

	_rotor = Node3D.new()
	_rotor.position = Vector3(0.0, 1.05, 0.0)
	add_child(_rotor)
	for angle in [0.0, 90.0]:
		var blade := MeshInstance3D.new()
		var blade_box := BoxMesh.new()
		blade_box.size = Vector3(7.0, 0.05, 0.3)
		blade.mesh = blade_box
		blade.material_override = dark
		blade.rotation_degrees.y = angle
		_rotor.add_child(blade)

	var nozzle := MeshInstance3D.new()
	var nozzle_mesh := CylinderMesh.new()
	nozzle_mesh.top_radius = 0.12
	nozzle_mesh.bottom_radius = 0.18
	nozzle_mesh.height = 0.8
	nozzle.mesh = nozzle_mesh
	nozzle.material_override = dark
	nozzle.position = NOZZLE + Vector3(0.0, 0.0, 0.4)
	nozzle.rotation_degrees.x = 90.0
	add_child(nozzle)
