class_name WaterBomber
extends Node3D
## A firefighting water-bomber plane that makes one pass across a whole side of the tower,
## spraying a horizontal band of the wall. They come in pairs (main.gd spawns two, on two
## different bands). A flashing blue band marks the wall first; to dodge, climb out of the
## band or round the corner. If the spray reaches Kong while he's in the band, it washes him
## down the wall (main.gd handles the hit).

signal hit_kong(plane: WaterBomber)

var grid: TowerGrid
var tuning: Tuning
var kong: Kong
var side := 0
var row0 := 0
var row1 := 0
var direction := 1.0 ## +1 flies "right" along the side, -1 "left"

var _along := 0.0 ## plane position along the side (0 = middle of the wall)
var _warn_left := 0.0
var _hit_done := false
var _band: MeshInstance3D
var _band_mat: StandardMaterial3D
var _plane: Node3D
var _props: Array = []
var _spray: CPUParticles3D
var _time := 0.0


func setup(p_grid: TowerGrid, p_tuning: Tuning, p_kong: Kong, p_side: int, center_row: int, p_direction: float, extra_warning: float) -> void:
	grid = p_grid
	tuning = p_tuning
	kong = p_kong
	side = p_side
	direction = p_direction
	var half_rows := int(tuning.bomber_band_rows / 2.0)
	row0 = clampi(center_row - half_rows, 0, grid.rows - 1)
	row1 = clampi(row0 + tuning.bomber_band_rows - 1, 0, grid.rows - 1)
	_warn_left = tuning.bomber_warning_time + extra_warning
	_along = -direction * (grid.half_width + 70.0)
	_build_band()
	_build_plane()
	_place_plane()


func _process(delta: float) -> void:
	_time += delta
	for p in _props:
		(p as Node3D).rotate_z(40.0 * delta)
	if _warn_left > 0.0:
		_warn_left -= delta
		# Flash faster as the plane gets close; it is already flying in.
		_band_mat.albedo_color.a = 0.2 + 0.3 * (0.5 + 0.5 * sin(_time * lerpf(8.0, 24.0, 1.0 - clampf(_warn_left / 2.0, 0.0, 1.0))))
	var speed := tuning.bomber_speed
	if _warn_left > 0.0:
		# Approach so the plane reaches the wall just as the warning ends.
		var to_edge := -direction * (grid.half_width + 4.0) - _along
		speed = minf(speed, absf(to_edge) / maxf(_warn_left, 0.05))
	_along += direction * speed * delta
	_place_plane()

	var over_wall := absf(_along) < grid.half_width + 3.0 and _warn_left <= 0.0
	_spray.emitting = over_wall
	if over_wall and not _hit_done and kong.side == side and kong.row >= row0 and kong.row <= row1:
		var kong_along := (kong.column - (grid.columns - 1) * 0.5) * grid.cell
		if absf(kong_along - _along) < grid.cell * 0.8:
			_hit_done = true
			hit_kong.emit(self)
	if _along * direction > grid.half_width + 80.0:
		queue_free()
	if _warn_left <= 0.0 and _along * direction > grid.half_width:
		_band.visible = false


func _place_plane() -> void:
	var n := TowerGrid.side_normal(side)
	var t := TowerGrid.side_tangent(side)
	var mid_row := (row0 + row1) * 0.5
	_plane.global_position = n * (grid.half_width + tuning.bomber_distance) + t * _along \
		+ Vector3.UP * (grid.row_height(mid_row) + 7.0)
	var fwd := t * direction
	_plane.global_rotation = Vector3(0.0, atan2(-fwd.x, -fwd.z), 0.0) # nose (-Z) along the flight path
	# Spray goes from the plane's belly toward the band on the wall.
	_spray.global_position = _plane.global_position + Vector3.DOWN * 1.2
	var target := n * grid.half_width + t * _along + Vector3.UP * grid.row_height(mid_row)
	_spray.direction = (target - _spray.global_position).normalized()


## Flashing blue band across the whole side of the wall.
func _build_band() -> void:
	_band_mat = StandardMaterial3D.new()
	_band_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_band_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_band_mat.albedo_color = Color(0.25, 0.55, 1.0, 0.35)
	var quad := QuadMesh.new()
	quad.size = Vector2(grid.half_width * 2.0, (row1 - row0 + 1) * grid.cell)
	_band = MeshInstance3D.new()
	_band.mesh = quad
	_band.material_override = _band_mat
	_band.top_level = true
	add_child(_band)
	var mid := grid.cell_to_world(side, (grid.columns - 1) * 0.5, (row0 + row1) * 0.5, 0.34)
	_band.global_position = mid
	_band.global_rotation = Vector3(0.0, TowerGrid.side_yaw(side), 0.0)
	var label := Label3D.new()
	label.text = "WATER BOMBER!"
	label.font_size = 96
	label.outline_size = 18
	label.pixel_size = 0.02
	label.modulate = Color(0.5, 0.8, 1.0)
	label.position = Vector3(0.0, 0.0, 0.05)
	_band.add_child(label)


func _build_plane() -> void:
	_plane = Node3D.new()
	_plane.top_level = true
	add_child(_plane)
	var yellow := _mat(Color(1.0, 0.8, 0.1))
	var red := _mat(Color(0.85, 0.12, 0.08))
	var dark := _mat(Color(0.12, 0.12, 0.14))
	var body := _part(_capsule(0.9, 9.0), yellow, _plane, Vector3.ZERO)
	body.rotation_degrees.x = 90.0 # along Z; nose is -Z
	_part(_box(Vector3(1.86, 0.15, 8.0)), red, _plane, Vector3.ZERO) # red stripe
	_part(_box(Vector3(16.0, 0.25, 2.2)), yellow, _plane, Vector3(0.0, 0.5, -0.5)) # high wing
	_part(_box(Vector3(5.0, 0.2, 1.2)), yellow, _plane, Vector3(0.0, 0.3, 4.0)) # tailplane
	_part(_box(Vector3(0.2, 2.2, 1.4)), red, _plane, Vector3(0.0, 1.3, 4.0)) # fin
	_part(_box(Vector3(1.2, 0.5, 1.6)), _mat(Color(0.2, 0.3, 0.4)), _plane, Vector3(0.0, 0.6, -3.0)) # cockpit
	for x in [-3.5, 3.5]:
		var engine := _part(_capsule(0.4, 2.2), dark, _plane, Vector3(x, 0.3, -1.2))
		engine.rotation_degrees.x = 90.0
		var prop := Node3D.new()
		prop.position = Vector3(x, 0.3, -2.4)
		_plane.add_child(prop)
		_part(_box(Vector3(2.6, 0.2, 0.05)), dark, prop, Vector3.ZERO)
		_props.append(prop)
	# Bright nose light pointing ahead and down at the wall (night look).
	var nose_light := SpotLight3D.new()
	nose_light.light_color = Color(1.0, 0.95, 0.85)
	nose_light.light_energy = 10.0
	nose_light.spot_range = 50.0
	nose_light.spot_angle = 20.0
	nose_light.light_volumetric_fog_energy = 3.0
	nose_light.position = Vector3(0.0, -0.3, -4.5)
	nose_light.rotation_degrees.x = -25.0
	_plane.add_child(nose_light)
	# Engine drone, heard from where the plane is.
	var loop := Sfx.load_loop("plane")
	if loop != null:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = loop
		snd.unit_size = 30.0
		snd.max_db = 6.0
		snd.volume_db = 2.0
		_plane.add_child(snd)
		snd.play()
	# Water spray from the belly.
	var drop := SphereMesh.new()
	drop.radius = 0.2
	drop.height = 0.4
	drop.radial_segments = 6
	drop.rings = 3
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.5, 0.75, 1.0, 0.7)
	drop.material = wm
	_spray = CPUParticles3D.new()
	_spray.top_level = true
	_spray.mesh = drop
	_spray.amount = 300
	_spray.lifetime = 0.8
	_spray.spread = 25.0
	_spray.initial_velocity_min = 14.0
	_spray.initial_velocity_max = 20.0
	_spray.gravity = Vector3(0.0, -9.8, 0.0)
	_spray.scale_amount_min = 0.6
	_spray.scale_amount_max = 1.8
	_spray.local_coords = false
	_spray.emitting = false
	add_child(_spray)


func _part(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.0)
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m
