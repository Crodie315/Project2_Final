class_name FallingPerson
extends Node3D
## Someone who loses their grip higher up and drops straight down one column.
##   1. WARN  a flashing red strip marks the column on the wall, with "! FALLING !"
##            where they'll drop from (main.gd also shows a banner on screen)
##   2. FALL  they drop down the column; if Kong is in that column when they pass
##            his row, he catches them (main.gd checks with passes_cell())
##   3. GONE  caught, or they reach the base and disappear
## They use the same three kinds (and rewards) as trapped people.

signal dropped(person: FallingPerson) ## warning over, now falling
signal finished(person: FallingPerson, caught: bool)

enum State { WARN, FALL, DONE }

var kind: TrappedPerson.Kind = TrappedPerson.Kind.CHILD
var side := 0
var column := 0
var row := 0.0 ## current height in rows (float while falling)
var start_row := 0
var state := State.WARN

var grid: TowerGrid
var tuning: Tuning
var _time := 0.0
var _last_row := 0.0
var _strip_mat: StandardMaterial3D
var _strip: MeshInstance3D
var _sign: Label3D
var _body: Node3D


func setup(p_grid: TowerGrid, p_tuning: Tuning, p_side: int, p_column: int, p_row: int, p_kind: TrappedPerson.Kind) -> void:
	grid = p_grid
	tuning = p_tuning
	side = p_side
	column = p_column
	start_row = p_row
	row = p_row
	_last_row = row
	kind = p_kind
	_build_warning()
	_build_body()
	_place_body()


func get_kind_name() -> String:
	return TrappedPerson.KIND_NAMES[kind]


func get_kind_color() -> Color:
	return TrappedPerson.KIND_COLORS[kind]


## 0 when the warning starts, 1 when they let go.
func get_warning_progress() -> float:
	return clampf(_time / tuning.faller_warning_time, 0.0, 1.0) if state == State.WARN else 1.0


## True if this frame's fall passed through the given cell.
func passes_cell(s: int, c: int, r: int) -> bool:
	if state != State.FALL or s != side or c != column:
		return false
	return r <= _last_row + 0.5 and r >= row - 0.5


func _voice() -> String:
	match kind:
		TrappedPerson.Kind.CHILD:
			return "child"
		TrappedPerson.Kind.SPOTTER:
			return "woman"
	return "man"


func catch() -> void:
	_finish(true)


func _process(delta: float) -> void:
	_time += delta
	match state:
		State.WARN:
			var k := get_warning_progress()
			if _time - delta <= 0.3 and _time > 0.3: # one cry as they lose their grip
				Sfx.play_at(_body, "help_%s_3" % _voice(), 8.0, 1.1, 45.0, 10.0)
			# Flash faster as the drop gets closer; the person sways on the ledge.
			_strip_mat.albedo_color.a = 0.15 + 0.3 * (0.5 + 0.5 * sin(_time * lerpf(6.0, 22.0, k)))
			_body.rotation.z = sin(_time * 9.0) * lerpf(0.1, 0.35, k)
			if _time >= tuning.faller_warning_time:
				state = State.FALL
				_time = 0.0
				_sign.text = "AAAH!"
				Sfx.play_at(_body, "scream_" + _voice(), 8.0, randf_range(0.95, 1.08), 45.0, 10.0)
				dropped.emit(self)
		State.FALL:
			_last_row = row
			row -= tuning.faller_fall_speed * delta
			_place_body()
			_body.rotation.z += 8.0 * delta # tumbling
			_strip_mat.albedo_color.a = 0.25
			if grid.row_height(row) < grid.base_height:
				_finish(false)


func _finish(caught: bool) -> void:
	if state == State.DONE:
		return
	state = State.DONE
	_strip.visible = false
	_sign.visible = false
	finished.emit(self, caught)
	if caught:
		queue_free()
	else:
		var tween := create_tween()
		tween.tween_property(_body, "scale", Vector3.ONE * 0.01, 0.3)
		tween.tween_callback(queue_free)


func _place_body() -> void:
	_body.position = grid.cell_to_world(side, column, row, 0.6)
	_sign.position = grid.cell_to_world(side, column, start_row + 1.2, 0.8)


## Red strip on the wall from the drop point down to the base: the column to stand in.
func _build_warning() -> void:
	_strip_mat = StandardMaterial3D.new()
	_strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_strip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_strip_mat.albedo_color = Color(1.0, 0.15, 0.1, 0.3)
	var top_y := grid.row_height(start_row)
	var bottom_y := grid.base_height
	var quad := QuadMesh.new()
	quad.size = Vector2(grid.cell * 0.7, top_y - bottom_y)
	_strip = MeshInstance3D.new()
	_strip.mesh = quad
	_strip.material_override = _strip_mat
	add_child(_strip)
	var on_wall := grid.cell_to_world(side, column, 0.0, 0.33)
	_strip.position = Vector3(on_wall.x, (top_y + bottom_y) * 0.5, on_wall.z)
	_strip.rotation.y = TowerGrid.side_yaw(side)

	_sign = Label3D.new()
	_sign.text = "! FALLING !"
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.no_depth_test = true
	_sign.font_size = 72
	_sign.outline_size = 16
	_sign.pixel_size = 0.012
	_sign.modulate = Color(1.0, 0.25, 0.15)
	add_child(_sign)


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = get_kind_color()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.65, 0.5)
	var s := 0.7 if kind == TrappedPerson.Kind.CHILD else 1.0
	var torso := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.2 * s
	capsule.height = 0.8 * s
	torso.mesh = capsule
	torso.material_override = mat
	_body.add_child(torso)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15 * s
	sphere.height = 0.3 * s
	head.mesh = sphere
	head.material_override = skin
	head.position.y = 0.5 * s
	_body.add_child(head)
	for x in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.45, 0.08) * s
		arm.mesh = box
		arm.material_override = mat
		arm.position = Vector3(x * 0.26 * s, 0.35 * s, 0.0)
		arm.rotation_degrees.z = -x * 40.0
		_body.add_child(arm)
