class_name FireFx
extends Node3D
## The look of the fire. It rides the fire line on all four walls:
##   flames licking upward, smoke columns, rising embers, a glowing burnt zone below
##   the line, and flickering orange light. Gameplay only uses main.gd's fire_row;
##   this script is visuals only.

var grid: TowerGrid
var tuning: Tuning
var _rigs: Array[Node3D] = []
var _emitters: Array[GPUParticles3D] = [] ## every emitter whose box width follows the wall
var _lights: Array[OmniLight3D] = []
var _burn: MeshInstance3D
var _burn_mat: StandardMaterial3D
var _time := 0.0


func setup(p_grid: TowerGrid, p_tuning: Tuning) -> void:
	grid = p_grid
	tuning = p_tuning
	var soft := _soft_dot()

	for s in 4:
		# One rig per wall, turned to face out of it: local X runs along the wall, +Z points out.
		var rig := Node3D.new()
		rig.rotation.y = TowerGrid.side_yaw(s)
		add_child(rig)
		_rigs.append(rig)

		var flames := _emitter(tuning.flame_amount, 1.1, 1.6, _flame_process(), _draw_mat(soft, true))
		rig.add_child(flames)
		var smoke := _emitter(tuning.smoke_amount, 8.0, 5.0, _smoke_process(), _draw_mat(soft, false))
		smoke.position = Vector3(0.0, 1.5, 0.3)
		rig.add_child(smoke)
		var embers := _emitter(tuning.ember_amount, 2.5, 0.18, _ember_process(), _draw_mat(soft, true))
		rig.add_child(embers)
		_emitters.append(flames)
		_emitters.append(smoke)
		_emitters.append(embers)

		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.45, 0.12)
		light.omni_range = 26.0
		light.light_volumetric_fog_energy = 3.0 # the flames light up the smoke
		light.shadow_enabled = false
		light.position = Vector3(0.0, 1.5, 3.0)
		rig.add_child(light)
		_lights.append(light)

	# Glowing burnt zone hugging the walls below the fire line.
	_burn_mat = StandardMaterial3D.new()
	_burn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_burn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_burn_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_burn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_burn_mat.albedo_color = Color(1.0, 0.3, 0.05, 0.25)
	_burn = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_burn.mesh = box
	_burn.material_override = _burn_mat
	add_child(_burn)


## Move everything to the current fire height (world y of the fire's top edge).
func set_fire_top(y: float, on: bool) -> void:
	visible = on and y > 0.05
	if not visible:
		return
	# Below the top of the base the fire wraps the wide base; above it, the shaft.
	var half := grid.half_width
	if y < grid.base_height:
		half = tuning.podium_width * 0.5
	for s in 4:
		_rigs[s].position = TowerGrid.side_normal(s) * (half + 0.3) + Vector3.UP * y
	for e in _emitters:
		var pm := e.process_material as ParticleProcessMaterial
		pm.emission_box_extents.x = half
	_burn.scale = Vector3(half * 2.0 + 0.6, y, half * 2.0 + 0.6)
	_burn.position.y = y * 0.5


func _process(delta: float) -> void:
	_time += delta
	for i in _lights.size():
		var t := _time * 9.0 + i * 1.7
		_lights[i].light_energy = 5.0 + 1.6 * sin(t) + 1.0 * sin(t * 2.3 + 0.5)
	_burn_mat.albedo_color.a = 0.22 + 0.05 * sin(_time * 7.0)


# ---------------------------------------------------------------- particle setups

func _emitter(amount: int, lifetime: float, size: float, process: ParticleProcessMaterial, draw: StandardMaterial3D) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.local_coords = false # particles stay in the world as the fire line moves up
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = draw
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-30.0, -10.0, -10.0), Vector3(60.0, 50.0, 40.0))
	return p


func _flame_process() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(5.0, 0.6, 0.4)
	m.direction = Vector3(0.0, 1.0, 0.25) # up, leaning slightly off the wall
	m.spread = 12.0
	m.initial_velocity_min = 2.5
	m.initial_velocity_max = 5.0
	m.gravity = Vector3(0.0, 2.5, 0.0) # heat rises
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.7
	m.scale_max = 1.6
	m.scale_curve = _curve([0.5, 1.0, 0.0])
	m.color_ramp = _ramp([
		[0.0, Color(1.0, 0.95, 0.65, 1.0)],
		[0.25, Color(1.0, 0.6, 0.12, 0.9)],
		[0.65, Color(0.85, 0.18, 0.04, 0.5)],
		[1.0, Color(0.2, 0.04, 0.02, 0.0)]])
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.5
	m.turbulence_noise_scale = 4.0
	return m


func _smoke_process() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(5.0, 0.8, 0.6)
	m.direction = Vector3(0.0, 1.0, 0.4)
	m.spread = 20.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 3.0
	m.gravity = Vector3(0.6, 0.8, 0.0) # rises and drifts with the wind
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.8
	m.scale_max = 1.6
	m.scale_curve = _curve([0.4, 1.0, 1.6])
	m.color_ramp = _ramp([
		[0.0, Color(0.5, 0.22, 0.08, 0.0)], # glowing at the bottom, lit by the fire
		[0.12, Color(0.12, 0.09, 0.08, 0.75)],
		[0.6, Color(0.06, 0.06, 0.06, 0.55)],
		[1.0, Color(0.03, 0.03, 0.03, 0.0)]])
	return m


func _ember_process() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(5.0, 0.5, 0.4)
	m.direction = Vector3(0.0, 1.0, 0.3)
	m.spread = 35.0
	m.initial_velocity_min = 3.0
	m.initial_velocity_max = 7.0
	m.gravity = Vector3(0.0, 1.0, 0.0)
	m.scale_min = 0.6
	m.scale_max = 1.3
	m.color_ramp = _ramp([
		[0.0, Color(1.0, 0.85, 0.4, 1.0)],
		[0.7, Color(1.0, 0.35, 0.05, 0.9)],
		[1.0, Color(0.6, 0.1, 0.02, 0.0)]])
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 3.0
	m.turbulence_noise_scale = 2.0
	return m


# ---------------------------------------------------------------- helpers

func _draw_mat(tex: Texture2D, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	return m


## Round soft-edged dot used as the sprite for every particle.
func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for stop in stops:
		offsets.append(stop[0])
		colors.append(stop[1])
	g.offsets = offsets
	g.colors = colors
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


## Curve through evenly spaced values (start, middle..., end).
func _curve(values: Array) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	for i in values.size():
		c.add_point(Vector2(float(i) / (values.size() - 1), values[i]))
	var tex := CurveTexture.new()
	tex.curve = c
	return tex
