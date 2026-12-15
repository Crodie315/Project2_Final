class_name EmergencyScene
extends Node3D
## Street level around the burning tower: fire trucks with ladders and police cars,
## parked on all four sides with their emergency lights flashing (red / white / blue),
## lighting up the smoke and the base of the building.

var _flashers: Array = [] ## [OmniLight3D, StandardMaterial3D, StandardMaterial3D, phase, colour a, colour b]
var _time := 0.0


## base_half: half the width of the building's base, so the vehicles park just outside it.
func setup(base_half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var r := base_half + 3.2
	for s in 4:
		var n := TowerGrid.side_normal(s)
		var t := TowerGrid.side_tangent(s)
		var yaw := TowerGrid.side_yaw(s) + PI * 0.5 # parked along the street
		var spots := [-14.0, -5.0, 6.0, 15.0]
		for i in spots.size():
			var along: float = spots[i] + rng.randf_range(-1.5, 1.5)
			var pos := n * (r + rng.randf_range(-0.5, 0.8)) + t * along
			if i % 2 == 0:
				_fire_truck(pos, yaw + rng.randf_range(-0.15, 0.15), rng.randf() * TAU)
			else:
				_police_car(pos, yaw + rng.randf_range(-0.3, 0.3), rng.randf() * TAU)


func _process(delta: float) -> void:
	_time += delta
	for f in _flashers:
		var light: OmniLight3D = f[0]
		var phase: float = f[3]
		var on_a := fmod(_time * 3.0 + phase, 1.0) < 0.5
		light.light_color = f[4] if on_a else f[5]
		var mat_a: StandardMaterial3D = f[1]
		var mat_b: StandardMaterial3D = f[2]
		mat_a.emission_energy_multiplier = 8.0 if on_a else 0.5
		mat_b.emission_energy_multiplier = 0.5 if on_a else 8.0


func _fire_truck(pos: Vector3, yaw: float, phase: float) -> void:
	var truck := Node3D.new()
	add_child(truck)
	truck.position = pos
	truck.rotation.y = yaw
	var red := _mat(Color(0.6, 0.04, 0.03))
	red.metallic = 0.3
	red.roughness = 0.35
	var chrome := _mat(Color(0.6, 0.6, 0.62))
	chrome.metallic = 0.9
	var black := _mat(Color(0.03, 0.03, 0.03))
	_box(truck, Vector3(2.5, 2.4, 6.5), Vector3(0.0, 1.6, 0.8), red) # body
	_box(truck, Vector3(2.5, 2.0, 2.4), Vector3(0.0, 1.4, -3.6), red) # cab
	_box(truck, Vector3(2.3, 0.8, 0.05), Vector3(0.0, 1.8, -4.82), _glass()) # windscreen
	_box(truck, Vector3(0.5, 0.3, 7.0), Vector3(0.6, 3.0, 0.6), chrome) # ladder rails
	_box(truck, Vector3(0.5, 0.3, 7.0), Vector3(-0.6, 3.0, 0.6), chrome)
	for z in [-3.4, 0.2, 2.8]:
		for x in [-1.25, 1.25]:
			var wheel := _box(truck, Vector3(0.4, 1.1, 1.1), Vector3(x, 0.55, z), black)
			wheel.rotation_degrees.x = 45.0
	_light_bar(truck, Vector3(0.0, 2.55, -3.6), Color(1.0, 0.05, 0.02), Color(1.0, 0.95, 0.9), phase)


func _police_car(pos: Vector3, yaw: float, phase: float) -> void:
	var car := Node3D.new()
	add_child(car)
	car.position = pos
	car.rotation.y = yaw
	var white := _mat(Color(0.85, 0.85, 0.86))
	white.roughness = 0.3
	var dark := _mat(Color(0.05, 0.06, 0.1))
	var black := _mat(Color(0.03, 0.03, 0.03))
	_box(car, Vector3(1.9, 0.75, 4.6), Vector3(0.0, 0.75, 0.0), dark) # body
	_box(car, Vector3(1.92, 0.3, 2.0), Vector3(0.0, 0.85, 0.0), white) # door panels
	_box(car, Vector3(1.7, 0.6, 2.2), Vector3(0.0, 1.4, 0.2), _glass()) # cabin
	for z in [-1.4, 1.4]:
		for x in [-0.95, 0.95]:
			var wheel := _box(car, Vector3(0.3, 0.7, 0.7), Vector3(x, 0.35, z), black)
			wheel.rotation_degrees.x = 45.0
	_light_bar(car, Vector3(0.0, 1.78, 0.2), Color(1.0, 0.05, 0.05), Color(0.1, 0.3, 1.0), phase)


## Two-colour light bar plus a light that flashes between the colours.
func _light_bar(parent: Node3D, pos: Vector3, a: Color, b: Color, phase: float) -> void:
	var mat_a := _mat(a)
	mat_a.emission_enabled = true
	mat_a.emission = a
	var mat_b := _mat(b)
	mat_b.emission_enabled = true
	mat_b.emission = b
	_box(parent, Vector3(0.6, 0.18, 0.3), pos + Vector3(-0.35, 0.0, 0.0), mat_a)
	_box(parent, Vector3(0.6, 0.18, 0.3), pos + Vector3(0.35, 0.0, 0.0), mat_b)
	var light := OmniLight3D.new()
	light.light_energy = 6.0
	light.omni_range = 14.0
	light.light_volumetric_fog_energy = 2.0 # lights up the smoke
	light.position = pos + Vector3.UP * 0.6
	parent.add_child(light)
	_flashers.append([light, mat_a, mat_b, phase, a, b])


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _glass() -> StandardMaterial3D:
	var m := _mat(Color(0.05, 0.08, 0.12))
	m.metallic = 0.6
	m.roughness = 0.1
	return m
