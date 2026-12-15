class_name OpeningScene
extends Node3D
## Opening cutscene, before the climb:
##   1. A black helicopter flies in to where Kong clings to the base of the burning tower.
##   2. Professor Isaac leans out of the open door: "Kong! I'll be waiting for you on the rooftop!"
##   3. Kong roars back.
##   4. The helicopter climbs away up the side of the building toward the roof.
## Space / E / Enter skips it. main.gd reads `letterbox` and `subtitle` for the HUD.

signal finished

var letterbox := true
var subtitle := ""

var tuning: Tuning
var grid: TowerGrid
var kong: Kong
var sfx: Sfx
var _cam: Camera3D
var _chopper: Node3D
var _rotor: Node3D
var _isaac: IsaacBoss
var _spot: SpotLight3D
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _follow_chopper := false
var _skip := false
var _done := false


func setup(p_tuning: Tuning, p_grid: TowerGrid, p_kong: Kong, p_sfx: Sfx, roof_y: float) -> void:
	tuning = p_tuning
	grid = p_grid
	kong = p_kong
	sfx = p_sfx
	var n := TowerGrid.side_normal(kong.side)
	var t := TowerGrid.side_tangent(kong.side)
	var k := kong.global_position

	_build_chopper()
	var hover := k + n * 11.0 + Vector3.UP * 3.5 + t * 2.0
	_chopper.global_position = hover + n * 70.0 + Vector3.UP * 35.0 + t * 50.0
	# Nose along the wall, open door facing Kong.
	_chopper.global_rotation = Vector3(0.0, atan2(-t.x, -t.z), 0.0)

	_cam = Camera3D.new()
	_cam.fov = 60.0
	add_child(_cam)
	_cam_pos = k + n * 24.0 + Vector3.UP * 7.0 - t * 10.0
	_cam_look = k + Vector3.UP * 2.0
	_cam.global_position = _cam_pos + Vector3.UP * 10.0
	_cam.current = true
	_run(hover, roof_y)


func _process(delta: float) -> void:
	if not _done and (Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept")):
		_skip = true
	if _rotor:
		_rotor.rotate_y(30.0 * delta)
	if _isaac:
		_isaac.animate(delta, false, 0.0)
	if _spot and _spot.global_position.distance_to(kong.global_position) > 0.5:
		_spot.look_at(kong.global_position + Vector3.UP, Vector3.UP)
	if _follow_chopper:
		_cam_look = _chopper.global_position
	_cam.global_position = _cam.global_position.lerp(_cam_pos, 1.0 - exp(-2.5 * delta))
	_cam.look_at(_cam_look, Vector3.UP)


func _run(hover: Vector3, roof_y: float) -> void:
	var n := TowerGrid.side_normal(kong.side)
	var t := TowerGrid.side_tangent(kong.side)
	# 1. The helicopter flies in.
	subtitle = ""
	var fly_in := create_tween()
	fly_in.tween_property(_chopper, "global_position", hover, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if await _wait(3.4):
		_finish()
		return

	# 2. Close on Isaac in the doorway.
	var isaac_pos := _isaac.global_position
	_cam_pos = isaac_pos - n * 4.5 + Vector3.UP * 1.2 + t * 2.5
	_cam_look = isaac_pos + Vector3.UP * 2.0
	_isaac.talking = true
	subtitle = "PROFESSOR ISAAC:  Kong! I'll be waiting for you on the rooftop!"
	sfx.play("talk_isaac_4", 2.0)
	if await _wait(2.6):
		_finish()
		return
	sfx.play("laugh", 0.0)
	if await _wait(1.6):
		_finish()
		return
	_isaac.talking = false

	# 3. Kong roars back.
	subtitle = ""
	_cam_pos = kong.global_position + n * 9.0 + Vector3.UP * 2.0 + t * 3.0
	_cam_look = kong.global_position + Vector3.UP * 1.0
	sfx.play("roar")
	if await _wait(1.8):
		_finish()
		return

	# 4. The helicopter climbs away to the roof.
	_cam_pos = kong.global_position + n * 26.0 + Vector3.UP * 4.0 - t * 6.0
	_follow_chopper = true
	var up := create_tween()
	up.tween_property(_chopper, "global_position", n * (grid.half_width + 25.0) + Vector3.UP * (roof_y + 30.0), 4.0) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	subtitle = "Climb to the rooftop!"
	if await _wait(3.2):
		_finish()
		return
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	letterbox = false
	subtitle = ""
	finished.emit()
	queue_free()


func _wait(seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if _skip or not is_inside_tree():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return _skip


## A sleek black helicopter with a yellow stripe and an open side door, Isaac standing in it.
func _build_chopper() -> void:
	_chopper = Node3D.new()
	add_child(_chopper)
	var black := _mat(Color(0.08, 0.08, 0.1))
	black.metallic = 0.6
	black.roughness = 0.35
	var yellow := _mat(Color(1.0, 0.8, 0.1))
	var glass := _mat(Color(0.3, 0.45, 0.6))
	glass.metallic = 0.5
	glass.roughness = 0.1
	var body := _part(_capsule(1.3, 5.0), black, _chopper, Vector3.ZERO)
	body.rotation_degrees.x = 90.0 # nose is -Z
	_part(_box(Vector3(2.65, 0.3, 3.0)), yellow, _chopper, Vector3(0.0, -0.1, 0.2)) # stripe
	var canopy := _part(_sphere(1.0), glass, _chopper, Vector3(0.0, 0.25, -1.9))
	canopy.scale = Vector3(1.1, 0.9, 1.0)
	_part(_box(Vector3(0.35, 0.45, 4.5)), black, _chopper, Vector3(0.0, 0.4, 4.4)) # tail boom
	_part(_box(Vector3(0.15, 1.5, 0.9)), yellow, _chopper, Vector3(0.0, 1.0, 6.4)) # fin
	for x in [-0.9, 0.9]:
		_part(_box(Vector3(0.1, 0.1, 3.2)), black, _chopper, Vector3(x, -1.55, 0.0)) # skids
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.97, 0.9)
	_spot.light_energy = 14.0
	_spot.spot_range = 90.0
	_spot.spot_angle = 10.0
	_spot.light_volumetric_fog_energy = 4.0
	_spot.position = Vector3(0.0, -1.2, -2.2)
	_chopper.add_child(_spot)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0.0, 1.5, 0.0)
	_chopper.add_child(_rotor)
	for a in [0.0, 90.0]:
		var blade := _part(_box(Vector3(10.0, 0.06, 0.35)), black, _rotor, Vector3.ZERO)
		blade.rotation_degrees.y = a
	var loop := Sfx.load_loop("rotor")
	if loop != null:
		var snd := AudioStreamPlayer3D.new()
		snd.stream = loop
		snd.unit_size = 25.0
		_chopper.add_child(snd)
		snd.play()
	# Professor Isaac standing in the open door on the side facing the building (-X).
	_isaac = IsaacBoss.new()
	_chopper.add_child(_isaac)
	_isaac.setup(100.0)
	_isaac.position = Vector3(-1.1, -1.3, -0.2)
	_isaac.rotation.y = PI * 0.5 # turned to look out of the door, toward Kong
	var tag := _isaac.get_node("NameTag") as Label3D
	tag.visible = false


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


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m
