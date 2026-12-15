class_name EmpireState
extends Node3D
## In-code stand-in for the Empire State Building, shaped after the real one:
##   - a wide 5-storey limestone base filling its block, with the lit 34th Street entrance
##   - a broad shaft: light limestone piers between continuous dark window-and-spandrel
##     bands (the real building's strong vertical stripes)
##   - stepped setbacks, then the lit Art Deco crown (octagonal tiers with ribs),
##     the finned mooring mast and the tall antenna with a red light
## Kong climbs the shaft, so the shaft is exactly the grid width (columns x cell).
## Real proportions: 25 m base, climbable shaft to ~320 m, setbacks and crown up to the
## 102nd-floor observatory at ~373 m, mast and antenna to ~450 m.
## To swap in your Maya model: make the shaft columns x cell wide (default 20 m = 2000 cm),
## centered on the origin, with its bottom at podium_height.

const LIMESTONE := Color(0.8, 0.76, 0.68)
const PIER := Color(0.86, 0.83, 0.76)
const BAND := Color(0.16, 0.18, 0.22) # glass + aluminum spandrels
const GLASS := Color(0.1, 0.12, 0.17)
const WARM := Color(1.0, 0.78, 0.45)
const CROWN := Color(1.0, 0.9, 0.65)

var grid: TowerGrid
var tuning: Tuning
var deck_y := 0.0 ## height of the 102nd-floor observatory deck (rooftop boss fight)
var mast_radius := 3.0
var summit_y := 0.0 ## top of the mast's dome: where Kong stands in the victory cutscene


func setup(p_grid: TowerGrid, p_tuning: Tuning) -> void:
	grid = p_grid
	tuning = p_tuning
	var rng := RandomNumberGenerator.new()
	rng.seed = 1931 # the year it opened

	var w := grid.half_width * 2.0
	var base := grid.base_height
	var shaft_h := grid.rows * grid.cell
	var top := base + shaft_h
	var stone := _floodlit(LIMESTONE)
	var pier := _floodlit(PIER)
	var band := _mat(BAND)
	_floodlights()
	var pw := tuning.podium_width

	# --- Base: fills the block, cornice on top, main entrance on the front (side 0).
	_box(Vector3(pw, base, pw), Vector3(0.0, base * 0.5, 0.0), stone)
	_box(Vector3(pw + 0.8, 0.8, pw + 0.8), Vector3(0.0, base - 0.4, 0.0), pier)
	_podium_windows(rng)
	_entrance(pw, base)

	# --- Shaft: stone core, dark window bands per column, light piers between them.
	_box(Vector3(w, shaft_h, w), Vector3(0.0, base + shaft_h * 0.5, 0.0), stone)
	for s in 4:
		var n := TowerGrid.side_normal(s)
		var t := TowerGrid.side_tangent(s)
		var yaw := TowerGrid.side_yaw(s)
		var mid := Vector3.UP * (base + shaft_h * 0.5)
		for c in grid.columns:
			var along := (c - (grid.columns - 1) * 0.5) * grid.cell
			_box(Vector3(grid.cell * 0.55, shaft_h, 0.04), n * (grid.half_width + 0.02) + t * along + mid, band, yaw)
		for i in grid.columns + 1:
			var along := (i - grid.columns * 0.5) * grid.cell
			var corner := i == 0 or i == grid.columns
			var thick := grid.cell * 0.5 if corner else grid.cell * 0.22
			_box(Vector3(thick, shaft_h, 0.3), n * (grid.half_width + 0.15) + t * along + mid, pier, yaw)
	_lit_windows(rng)

	# --- Upper setbacks (stone, with window bands), like the real 72nd and 81st floors.
	var y := top
	# Real building: shaft to the 86th floor (~320 m), setbacks up to the 102nd floor (~373 m).
	for tier in [[0.86, 20.0], [0.72, 14.0]]:
		var tw: float = w * tier[0]
		var th: float = tier[1]
		_box(Vector3(tw, th, tw), Vector3(0.0, y + th * 0.5, 0.0), stone)
		_bands(tw, y, th, 5, band)
		_box(Vector3(tw + 0.6, 0.5, tw + 0.6), Vector3(0.0, y + th, 0.0), pier) # ledge
		y += th

	# --- The lit Art Deco crown: two octagonal tiers with glowing ribs.
	var crown := _glow(CROWN, 1.8)
	var rib := _glow(Color(1.0, 0.97, 0.9), 2.5)
	for tier in [[w * 0.31, 10.0], [w * 0.24, 9.0]]:
		var r: float = tier[0]
		var th: float = tier[1]
		_octagon(r, r, th, Vector3(0.0, y + th * 0.5, 0.0), crown)
		_ribs(r, y, th, rib)
		y += th

	# --- Mooring mast: finned, tapering, with a dome cap.
	# The 102nd-floor observatory sits here, at the base of the mast (~373 m).
	deck_y = y
	var mast_h := 18.0
	_octagon(w * 0.13, w * 0.16, mast_h, Vector3(0.0, y + mast_h * 0.5, 0.0), _glow(CROWN, 1.1))
	_ribs(w * 0.15, y, mast_h, pier)
	mast_radius = w * 0.155
	y += mast_h
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = w * 0.11
	sphere.height = w * 0.11
	sphere.is_hemisphere = true
	dome.mesh = sphere
	dome.material_override = pier
	dome.position = Vector3(0.0, y, 0.0)
	add_child(dome)
	summit_y = y + w * 0.1
	y += w * 0.08

	# --- Antenna with the red aviation light.
	var antenna_h := 55.0 # tip at about 450 m, like the real antenna (443 m)
	_cylinder(0.12, 0.4, antenna_h, Vector3(0.0, y + antenna_h * 0.5, 0.0), pier)
	y += antenna_h
	var tip := MeshInstance3D.new()
	var bulb := SphereMesh.new()
	bulb.radius = 0.5
	bulb.height = 1.0
	tip.mesh = bulb
	tip.material_override = _glow(Color(1.0, 0.1, 0.05), 5.0)
	tip.position = Vector3(0.0, y, 0.0)
	add_child(tip)

	# Floodlights washing the crown, like the real building at night.
	for h in [top + 6.0, top + 22.0]:
		var light := OmniLight3D.new()
		light.light_color = CROWN
		light.light_energy = 2.5
		light.omni_range = w * 1.6
		light.position = Vector3(0.0, h, 0.0)
		add_child(light)


## Lit windows sit on the dark bands, one per climbing cell; about a quarter are on.
func _lit_windows(rng: RandomNumberGenerator) -> void:
	var lit: Array[Transform3D] = []
	for s in 4:
		var b := Basis(Vector3.UP, TowerGrid.side_yaw(s))
		for c in grid.columns:
			for r in grid.rows:
				if rng.randf() < 0.25:
					lit.append(Transform3D(b, grid.cell_to_world(s, c, r, 0.06)))
	_quads(lit, Vector2(grid.cell * 0.45, grid.cell * 0.6), _glow(WARM, 1.2))


## Vertical dark window bands on the four faces of a square setback tier.
func _bands(width: float, y0: float, h: float, count: int, mat: Material) -> void:
	for s in 4:
		var n := TowerGrid.side_normal(s)
		var t := TowerGrid.side_tangent(s)
		for i in count:
			var along := (i - (count - 1) * 0.5) * (width / count)
			_box(Vector3(width / count * 0.5, h * 0.8, 0.04),
				n * (width * 0.5 + 0.02) + t * along + Vector3.UP * (y0 + h * 0.5), mat, TowerGrid.side_yaw(s))


## Eight vertical fins around an octagonal tier (the crown's Art Deco ribs).
func _ribs(radius: float, y0: float, h: float, mat: Material) -> void:
	for i in 8:
		var a := i * PI / 4.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		_box(Vector3(0.35, h, 0.9), dir * (radius + 0.25) + Vector3.UP * (y0 + h * 0.5), mat, a)


## Octagonal prism (an 8-sided cylinder turned so its flat faces line up with the building).
func _octagon(top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := _cylinder(top_r, bottom_r, h, pos, mat)
	var cyl := mi.mesh as CylinderMesh
	cyl.radial_segments = 8
	mi.rotation.y = PI / 8.0
	return mi


## The main entrance on 34th Street (side 0): a tall recessed portal with lit doors.
func _entrance(pw: float, base: float) -> void:
	var n := TowerGrid.side_normal(0)
	_box(Vector3(8.0, base * 0.75, 0.3), n * (pw * 0.5 + 0.1) + Vector3.UP * (base * 0.375), _mat(Color(0.2, 0.18, 0.16)))
	_box(Vector3(5.0, 4.5, 0.2), n * (pw * 0.5 + 0.3) + Vector3.UP * 2.25, _glow(WARM, 2.0))
	_box(Vector3(9.0, 0.6, 1.6), n * (pw * 0.5 + 0.8) + Vector3.UP * 5.2, _glow(Color(1.0, 0.95, 0.85), 1.5)) # marquee


## Rows of windows around the 5-storey base; the street floor is lit shopfronts.
func _podium_windows(rng: RandomNumberGenerator) -> void:
	var pw := tuning.podium_width
	var floors := maxi(1, roundi(grid.base_height / 3.2)) # the real base is 5 storeys
	var floor_h := grid.base_height / floors
	var per_side := int(pw / 2.0)
	var dark: Array[Transform3D] = []
	var lit: Array[Transform3D] = []
	for s in 4:
		var n := TowerGrid.side_normal(s)
		var t := TowerGrid.side_tangent(s)
		var b := Basis(Vector3.UP, TowerGrid.side_yaw(s))
		for f in floors:
			for i in per_side:
				var along := (i - (per_side - 1) * 0.5) * 2.0
				var pos := n * (pw * 0.5 + 0.02) + t * along + Vector3.UP * (floor_h * (f + 0.5))
				var xf := Transform3D(b, pos)
				if f == 0 or rng.randf() < 0.2:
					lit.append(xf)
				else:
					dark.append(xf)
	var size := Vector2(1.2, floor_h * 0.62)
	_quads(dark, size, _mat(GLASS))
	_quads(lit, size, _glow(WARM, 1.0))


func _quads(xfs: Array[Transform3D], size: Vector2, mat: Material) -> void:
	if xfs.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


func _box(size: Vector3, pos: Vector3, mat: Material, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)
	return mi


func _cylinder(top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bottom_r
	cyl.height = h
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## Stone lit as if by the floodlights the real building has at night: a gentle self-glow
## so the facade and its piers read in the dark.
func _floodlit(c: Color) -> StandardMaterial3D:
	var m := _mat(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = tuning.facade_floodlight
	return m


## Warm floodlights at the foot of each face, aimed up the tower.
func _floodlights() -> void:
	if tuning.facade_floodlight <= 0.0:
		return
	var top := grid.base_height + grid.rows * grid.cell
	for s in 4:
		var n := TowerGrid.side_normal(s)
		var t := TowerGrid.side_tangent(s)
		for x in [-0.6, 0.6]:
			var spot := SpotLight3D.new()
			spot.light_color = Color(1.0, 0.9, 0.75)
			spot.light_energy = 14.0 * tuning.facade_floodlight / 0.12
			spot.spot_range = top + 40.0
			spot.spot_angle = 14.0
			spot.spot_attenuation = 0.4
			spot.light_volumetric_fog_energy = 0.3
			spot.shadow_enabled = false
			add_child(spot)
			var at: Vector3 = n * (grid.half_width + 16.0) + t * (x * grid.half_width) + Vector3.UP * (grid.base_height + 1.0)
			spot.look_at_from_position(at, n * grid.half_width + t * (x * grid.half_width) + Vector3.UP * (top * 0.6), Vector3.UP)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m
