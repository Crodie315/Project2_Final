class_name City
extends Node3D
## Procedural Manhattan around the Empire State Building, in two zones:
##   1. Streets: a dense grid of blocks with sidewalks, each block split into lots with
##      one building per lot. Tall in midtown, with skyscrapers mixed in, and setback tiers.
##   2. Skyline: a ring of big, simpler blocks out to the horizon so the city never
##      ends in an empty plain. The haze blends them into the sky.
## Everything is drawn with MultiMeshes, so thousands of buildings stay cheap.
## Change "City Seed" on the Tuning node for a different skyline.

const PALETTE := [
	Color(0.78, 0.74, 0.68), # limestone
	Color(0.62, 0.42, 0.34), # brick
	Color(0.5, 0.5, 0.52), # concrete
	Color(0.7, 0.66, 0.58),
	Color(0.45, 0.36, 0.32), # dark brick
	Color(0.58, 0.6, 0.66), # glass-and-steel
	Color(0.4, 0.44, 0.5), # dark glass
]

var _buildings: Array[Transform3D] = []
var _tints: Array[Color] = []
var _walks: Array[Transform3D] = []
var _lamps: Array[Transform3D] = [] ## streetlights
var _rng := RandomNumberGenerator.new()


## keep_clear: half-size of the square around the center left empty (ESB block + camera room).
func setup(tuning: Tuning, keep_clear: float) -> void:
	_rng.seed = tuning.city_seed
	_build_streets(tuning, keep_clear)
	_build_skyline(tuning)

	_add_multimesh(_buildings, _tints, _building_material())
	var walk_mat := StandardMaterial3D.new()
	walk_mat.albedo_color = Color(0.09, 0.09, 0.1)
	walk_mat.roughness = 0.4
	_add_multimesh(_walks, [], walk_mat)
	# Streetlight bulbs: small, very bright, orange; the bloom makes them glow.
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1.0, 0.62, 0.25)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.6, 0.22)
	bulb.emission_energy_multiplier = 8.0
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.35
	lamp_mesh.height = 0.7
	lamp_mesh.radial_segments = 8
	lamp_mesh.rings = 4
	lamp_mesh.material = bulb
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lamp_mesh
	mm.instance_count = _lamps.size()
	for i in _lamps.size():
		mm.set_instance_transform(i, _lamps[i])
	var lamps := MultiMeshInstance3D.new()
	lamps.multimesh = mm
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamps)


func _build_streets(tuning: Tuning, keep_clear: float) -> void:
	var block := tuning.city_block_size
	var pitch := block + tuning.city_street_width
	var n := int(tuning.city_radius / pitch)
	var lot := block / 3.0 # 3 x 3 lots per block: narrower, denser buildings

	for bx in range(-n, n + 1):
		for bz in range(-n, n + 1):
			var cx := bx * pitch
			var cz := bz * pitch
			if Vector2(cx, cz).length() > tuning.city_radius + block:
				continue
			_walks.append(Transform3D(Basis.from_scale(Vector3(block, 0.25, block)), Vector3(cx, 0.125, cz)))
			# Sodium streetlights along the edges of every block.
			for o in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0),
					Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]:
				var off: Vector2 = o * (block * 0.5 + 0.6)
				_lamps.append(Transform3D(Basis.IDENTITY, Vector3(cx + off.x, 6.0, cz + off.y)))
			if bx == 0 and bz == 0:
				continue # the Empire State Building's own block
			for lx in 3:
				for lz in 3:
					if lx == 1 and lz == 1 and _rng.randf() < 0.6:
						continue # courtyard in the middle of most blocks
					var px := cx + (lx - 1) * lot
					var pz := cz + (lz - 1) * lot
					if maxf(absf(px), absf(pz)) < keep_clear:
						continue
					var dist := Vector2(px, pz).length()
					if dist > tuning.city_radius:
						continue
					# Midtown is tall; it eases off toward the edge but stays dense.
					var near := 1.0 - clampf(dist / tuning.city_radius, 0.0, 1.0)
					var max_h := lerpf(tuning.city_max_height * 0.55, tuning.city_max_height, near)
					var h := _rng.randf_range(max_h * 0.3, max_h)
					if _rng.randf() < tuning.city_tower_chance:
						h = _rng.randf_range(tuning.city_max_height, tuning.city_tower_max_height)
					var sx := lot - _rng.randf_range(0.6, 2.0)
					var sz := lot - _rng.randf_range(0.6, 2.0)
					_add_building(px, pz, sx, sz, h, 0.25)


## Big simple blocks from the edge of the streets out to the horizon.
func _build_skyline(tuning: Tuning) -> void:
	var cell := 34.0
	var r0 := tuning.city_radius
	var r1 := tuning.skyline_radius
	var n := int(r1 / cell)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var px := ix * cell + _rng.randf_range(-6.0, 6.0)
			var pz := iz * cell + _rng.randf_range(-6.0, 6.0)
			var dist := Vector2(px, pz).length()
			if dist < r0 or dist > r1 or _rng.randf() < 0.15:
				continue
			# Taller clusters here and there so the horizon isn't a flat line.
			var cluster := 0.5 + 0.5 * sin(atan2(pz, px) * 5.0 + dist * 0.004)
			var h := _rng.randf_range(25.0, lerpf(70.0, tuning.city_tower_max_height, cluster))
			var w := _rng.randf_range(14.0, 26.0)
			_add_building(px, pz, w, _rng.randf_range(14.0, 26.0), h, 0.0)


func _add_building(px: float, pz: float, sx: float, sz: float, h: float, base_y: float) -> void:
	_buildings.append(Transform3D(Basis.from_scale(Vector3(sx, h, sz)), Vector3(px, base_y + h * 0.5, pz)))
	var c: Color = PALETTE[_rng.randi() % PALETTE.size()]
	c *= _rng.randf_range(0.85, 1.05) * 0.6 # dark facades at night; the windows carry the light
	_tints.append(c)
	# Tall buildings get one or two setback tiers on top (classic New York shape).
	var top := base_y + h
	var tiers := 0
	if h > 50.0:
		tiers = 2 if h > 100.0 else 1
	for i in tiers:
		var shrink := 0.7 - 0.15 * i
		var th := h * _rng.randf_range(0.12, 0.22)
		_buildings.append(Transform3D(Basis.from_scale(Vector3(sx * shrink, th, sz * shrink)),
			Vector3(px, top + th * 0.5, pz)))
		_tints.append(c)
		top += th


func _add_multimesh(xfs: Array[Transform3D], colors: Array, mat: Material) -> void:
	var box := BoxMesh.new()
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = box
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # keeps thousands of boxes cheap
	add_child(mmi)


## A tiling wall texture: 8 x 8 windows, about 30% lit. Mapped in world space (triplanar)
## so window size stays the same on every building, whatever its size.
func _building_material() -> StandardMaterial3D:
	var px := 16
	var size := px * 8
	var albedo := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var emission := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	albedo.fill(Color(1.0, 1.0, 1.0)) # wall; tinted per building
	emission.fill(Color.BLACK)
	for wy in 8:
		for wx in 8:
			var rect := Rect2i(wx * px + 4, wy * px + 3, px - 8, px - 5)
			var roll := _rng.randf()
			if roll < 0.28: # warm lit windows
				albedo.fill_rect(rect, Color(1.0, 0.85, 0.6))
				emission.fill_rect(rect, Color(1.0, 0.7, 0.38))
			elif roll < 0.34: # a few cold fluorescent offices
				albedo.fill_rect(rect, Color(0.8, 0.9, 1.0))
				emission.fill_rect(rect, Color(0.6, 0.75, 1.0))
			else:
				albedo.fill_rect(rect, Color(0.12, 0.14, 0.18))
	albedo.generate_mipmaps()
	emission.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission_texture = ImageTexture.create_from_image(emission)
	mat.emission_energy_multiplier = 2.6 # windows glow against the dark
	mat.roughness = 0.6
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / 24.0 # one tile = 24 m = 8 windows of 3 m
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat
