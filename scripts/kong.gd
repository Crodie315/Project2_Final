class_name Kong
extends Node3D
## Placeholder Kong built from simple shapes as a giant silverback gorilla: massive barrel
## chest and shoulders, a muscle hump behind a low head with a sagittal crest, thick arms only
## a little longer than his short legs, black skin, and the silver saddle across his back.
## Two ways of moving:
##   climbing  (default) on the TowerGrid, cell to cell, swapping hands each step
##   free mode (rooftop boss fight) walking on the deck, punching, beating his chest
## The real Maya model replaces _build_placeholder() later; the movement code stays the same.

signal moved(side: int, column: int, row: int)
signal turned_corner(direction: int) ## +1 = rounded a right corner, -1 = left

const FUR := Color(0.14, 0.125, 0.115) ## dark, but light enough to read at night
const SILVER := Color(0.62, 0.62, 0.64) ## the silverback's saddle
const SKIN := Color(0.12, 0.11, 0.11) ## gorillas have black skin on the face, hands and feet
const FROST := Color(0.8, 0.9, 1.0) ## tint while stunned by CO2
const SOAKED := Color(0.25, 0.4, 0.75) ## flash when hit by water
const HURT := Color(0.7, 0.15, 0.1) ## flash when hit on the rooftop

var grid: TowerGrid
var tuning: Tuning
var side := 0
var column := 0
var row := 0
var busy := false
var facing_yaw := 0.0 ## kept unwrapped so rotation never spins the long way round
var stun_left := 0.0
var wall_gap := 0.9 ## how far Kong's center sits off the wall (scales with the cell size)
var sliding := false
var speed_scale := 1.0 ## < 1 slows climbing (the heat near the fire)
var heat := 0.0 ## 0..1: how close the fire is; tints him with its glow
var free_mode := false ## true on the rooftop: walks freely instead of climbing the grid

var _visual: Node3D ## everything you can see; shaken when stunned
var _mat: StandardMaterial3D
var _tween: Tween
var _flash_left := 0.0
var _flash_color := SOAKED
var _shield: MeshInstance3D
var _body: Node3D ## upper body; breathes and lunges
var _head: Node3D
var _fur_mats: Array = [] ## [material, base colour] pairs, tinted when hit
var _look_timer := 4.0
var _look_left := 0.0
var _time := 0.0
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _pose := 1.0 ## -1..1: which arm is reaching up while climbing
var _pose_target := 1.0
var _walk_phase := 0.0
var _walk_amount := 0.0 ## 0 standing .. 1 walking
var _attack_t := -1.0 ## 0..1 while attacking, -1 otherwise
var _victory := false
var _seat: Node3D ## on his left shoulder: where the heroine sits in the victory cutscene
var jump_y := 0.0 ## rooftop: height above the deck while jumping
var _jump_v := 0.0
var _leap_cd := 0.0


func setup(p_grid: TowerGrid, p_tuning: Tuning, start_column: int) -> void:
	grid = p_grid
	tuning = p_tuning
	column = start_column
	wall_gap = grid.cell * 0.45
	_build_placeholder()
	position = grid.cell_to_world(side, column, row, wall_gap)
	rotation.y = facing_yaw


func is_stunned() -> bool:
	return stun_left > 0.0


## Try to climb one cell. Returns false if Kong is mid-move, stunned, or at the edge.
func try_move(d_column: int, d_row: int) -> bool:
	if busy or is_stunned():
		return false
	var new_row := clampi(row + d_row, 0, grid.rows - 1)
	var new_side := side
	var new_column := column + d_column
	var corner := 0
	if new_column >= grid.columns:
		new_side = (side + 1) % 4
		new_column = 0
		corner = 1
	elif new_column < 0:
		new_side = (side + 3) % 4
		new_column = grid.columns - 1
		corner = -1
	if new_side == side and new_column == column and new_row == row:
		return false

	busy = true
	_pose_target = -_pose_target # swap arms: hand over hand
	var target := grid.cell_to_world(new_side, new_column, new_row, wall_gap)
	_tween = create_tween()
	if corner != 0:
		# Go out to the corner, then along the new side, turning 90 degrees on the way.
		var pivot := grid.corner_point(side, corner, new_row, wall_gap)
		var yaw_from := facing_yaw
		facing_yaw += corner * PI * 0.5
		_tween.tween_method(
			_corner_step.bind(position, pivot, target, yaw_from, facing_yaw),
			0.0, 1.0, tuning.move_time * tuning.corner_time_scale / speed_scale)
	else:
		_tween.tween_property(self, "position", target, tuning.move_time / speed_scale)
	_tween.tween_callback(_on_move_done)

	side = new_side
	column = new_column
	row = new_row
	if corner != 0:
		turned_corner.emit(corner)
	moved.emit(side, column, row)
	return true


## Space while climbing: a quick leap straight up the wall, arcing out from it.
func try_leap(rows: int) -> bool:
	if busy or is_stunned() or free_mode or _leap_cd > 0.0:
		return false
	var new_row := mini(row + rows, grid.rows - 1)
	if new_row == row:
		return false
	busy = true
	_leap_cd = tuning.leap_cooldown
	_pose_target = 0.0 # both arms up while airborne
	var from := position
	var target := grid.cell_to_world(side, column, new_row, wall_gap)
	_tween = create_tween()
	_tween.tween_method(_leap_step.bind(from, target), 0.0, 1.0, tuning.move_time * 3.0 / speed_scale) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_on_leap_done)
	row = new_row
	moved.emit(side, column, row)
	return true


func _leap_step(t: float, from_pos: Vector3, to_pos: Vector3) -> void:
	position = from_pos.lerp(to_pos, t) + TowerGrid.side_normal(side) * sin(PI * t) * grid.cell * 1.2 # big arc out from the wall


func _on_leap_done() -> void:
	busy = false
	_pose_target = 1.0


## Space on the rooftop: jump (dodges flasks and charges).
func free_jump() -> void:
	if free_mode and jump_y <= 0.001 and not is_stunned() and not _victory:
		_jump_v = tuning.jump_velocity


func is_airborne() -> bool:
	return jump_y > 0.001


## Water hit: Kong is washed down the wall by some rows, never below min_row.
## Cancels any move in progress. Returns how many rows he actually slid.
func slide_down(rows: int, min_row: int = 0) -> int:
	if _tween and _tween.is_valid():
		_tween.kill()
	var old_row := row
	row = maxi(row - rows, mini(min_row, row))
	busy = true
	sliding = true
	rotation.y = facing_yaw
	_pose_target = 0.0 # both arms up, scrabbling for a grip
	var target := grid.cell_to_world(side, column, row, wall_gap)
	_tween = create_tween()
	_tween.tween_property(self, "position", target, tuning.water_slide_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_on_slide_done)
	_flash_left = tuning.water_slide_time
	_flash_color = SOAKED
	_splash()
	return old_row - row


func _on_slide_done() -> void:
	sliding = false
	busy = false
	_pose_target = 1.0


## Burst of water droplets off Kong's back.
func _splash() -> void:
	var drop := SphereMesh.new()
	drop.radius = 0.1
	drop.height = 0.2
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.75, 1.0)
	drop.material = mat
	var p := CPUParticles3D.new()
	p.mesh = drop
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 80
	p.lifetime = 1.0
	p.direction = Vector3(0.0, 0.6, 1.0) # off the wall, toward the camera
	p.spread = 60.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.position = Vector3(0.0, 1.0, 0.5)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## Firefighter reward: glowing bubble while sprays can't touch Kong.
func set_shield(on: bool) -> void:
	_shield.visible = on


## CO2 hit: frozen in place for a few seconds.
func stun(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


# ---------------------------------------------------------------- rooftop (free mode)

## Switch from climbing to walking on the rooftop deck.
func enter_free_mode() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	free_mode = true
	busy = false
	sliding = false
	stun_left = 0.0
	_visual.position = Vector3.ZERO
	_head.rotation = Vector3.ZERO


## Walk in a world direction (length 0..1). Turns to face where he walks.
func free_move(dir: Vector3, speed: float, delta: float) -> void:
	if is_stunned() or _victory:
		_walk_amount = move_toward(_walk_amount, 0.0, delta * 6.0)
		return
	var amount := clampf(dir.length(), 0.0, 1.0)
	_walk_amount = move_toward(_walk_amount, amount, delta * 6.0)
	if amount > 0.05:
		position += dir.normalized() * amount * speed * delta
		var target_yaw := atan2(-dir.x, -dir.z) # his face (-Z) points along dir
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))
		_walk_phase += delta * 9.0 * amount


## Direction Kong is facing, flat on the ground.
func facing() -> Vector3:
	return -global_transform.basis.z.normalized()


func play_attack() -> void:
	if _attack_t < 0.0:
		_attack_t = 0.0


func is_attacking() -> bool:
	return _attack_t >= 0.0


func play_hurt() -> void:
	_flash_left = 0.25
	_flash_color = HURT


func play_victory() -> void:
	_victory = true


func get_shoulder_seat() -> Node3D:
	return _seat


## Victory cutscene: switch between the climbing pose (on the mast) and standing.
func set_climb_pose(on: bool) -> void:
	free_mode = not on
	_victory = false
	if on:
		_pose_target = 1.0


## One hand-over-hand step of the climbing pose.
func climb_step() -> void:
	_pose_target = -1.0 if _pose_target > 0.0 else 1.0


func _process(delta: float) -> void:
	_time += delta
	var tint := Color(0, 0, 0, 0) # transparent = no override
	if stun_left > 0.0:
		stun_left -= delta
		_visual.position = Vector3(randf_range(-0.07, 0.07), randf_range(-0.04, 0.04), 0.0)
		tint = FROST
		if stun_left <= 0.0:
			_visual.position = Vector3.ZERO
	if _flash_left > 0.0:
		_flash_left -= delta
		tint = _flash_color
	for pair in _fur_mats:
		var base: Color = pair[1]
		pair[0].albedo_color = base.lerp(Color(0.95, 0.4, 0.12), heat * 0.5) if tint.a == 0.0 else tint
	if _shield.visible:
		_shield.scale = Vector3.ONE * (1.0 + 0.05 * sin(_time * 8.0))
	# Breathing: chest swells slowly.
	_body.scale = Vector3(1.0 + 0.015 * sin(_time * 1.6), 1.0 + 0.02 * sin(_time * 1.6), 1.0)
	_leap_cd = maxf(_leap_cd - delta, 0.0)
	if free_mode:
		if jump_y > 0.0 or _jump_v > 0.0:
			_jump_v -= tuning.jump_gravity * delta
			jump_y += _jump_v * delta
			if jump_y <= 0.0:
				jump_y = 0.0
				_jump_v = 0.0
		_pose_free(delta)
	else:
		_pose_climb(delta)


## Climbing: hand over hand, legs braced on the wall, an occasional glance back at the camera.
func _pose_climb(delta: float) -> void:
	_pose = lerpf(_pose, _pose_target, 1.0 - exp(-14.0 * delta))
	# Hands reach forward onto the wall, alternating high and low.
	_arm_l.rotation_degrees = Vector3(-42.0 + 16.0 * _pose, 0.0, 10.0)
	_arm_r.rotation_degrees = Vector3(-42.0 - 16.0 * _pose, 0.0, -10.0)
	# Legs swing forward so the feet press flat against the building.
	_leg_l.rotation_degrees = Vector3(68.0 + 10.0 * _pose, 0.0, -6.0)
	_leg_r.rotation_degrees = Vector3(68.0 - 10.0 * _pose, 0.0, 6.0)
	_body.rotation_degrees.x = -12.0
	_look_timer -= delta
	if _look_timer <= 0.0 and not busy and not is_stunned():
		_look_left = 1.4
		_look_timer = randf_range(4.0, 8.0)
	_look_left = maxf(_look_left - delta, 0.0)
	var look := 0.0
	if _look_left > 0.0 and not busy:
		look = sin(clampf(_look_left / 1.4, 0.0, 1.0) * PI)
	_head.rotation_degrees = Vector3(-15.0 * look, 115.0 * look, 0.0)


## Rooftop: knuckle-walking, a two-fisted smash, and chest beating when he wins.
func _pose_free(delta: float) -> void:
	_head.rotation_degrees = Vector3.ZERO
	if _victory:
		var beat := sin(_time * 16.0)
		_arm_l.rotation_degrees = Vector3(-100.0, 0.0, -35.0 - 25.0 * beat)
		_arm_r.rotation_degrees = Vector3(-100.0, 0.0, 35.0 - 25.0 * beat)
		_leg_l.rotation_degrees = Vector3(0.0, 0.0, -10.0)
		_leg_r.rotation_degrees = Vector3(0.0, 0.0, 10.0)
		_body.rotation_degrees.x = 10.0 # chest out, head up
		_head.rotation_degrees.x = 25.0
		return
	var swing := sin(_walk_phase) * 28.0 * _walk_amount
	var arm_l := -155.0 + swing
	var arm_r := -155.0 - swing
	var lean := -22.0 - 10.0 * _walk_amount # gorillas lean forward onto their knuckles
	if _attack_t >= 0.0:
		_attack_t += delta / 0.45
		var t := _attack_t
		var a: float
		if t < 0.45:
			a = lerpf(-155.0, -5.0, t / 0.45) # both fists up over his head
		else:
			a = lerpf(-5.0, -190.0, clampf((t - 0.45) / 0.3, 0.0, 1.0)) # and smash down
		arm_l = a
		arm_r = a
		lean = lerpf(5.0, -30.0, clampf((t - 0.45) / 0.3, 0.0, 1.0))
		if _attack_t >= 1.0:
			_attack_t = -1.0
	_arm_l.rotation_degrees = Vector3(arm_l, 0.0, 10.0)
	_arm_r.rotation_degrees = Vector3(arm_r, 0.0, -10.0)
	_leg_l.rotation_degrees = Vector3(10.0 + sin(_walk_phase) * 25.0 * _walk_amount, 0.0, -6.0)
	_leg_r.rotation_degrees = Vector3(10.0 - sin(_walk_phase) * 25.0 * _walk_amount, 0.0, 6.0)
	if is_airborne() and _attack_t < 0.0:
		# In the air: arms flung up, knees tucked.
		_arm_l.rotation_degrees = Vector3(-20.0, 0.0, 35.0)
		_arm_r.rotation_degrees = Vector3(-20.0, 0.0, -35.0)
		_leg_l.rotation_degrees = Vector3(-45.0, 0.0, -10.0)
		_leg_r.rotation_degrees = Vector3(-45.0, 0.0, 10.0)
	_body.rotation_degrees.x = lean


func _corner_step(t: float, from_pos: Vector3, pivot: Vector3, to_pos: Vector3, yaw_from: float, yaw_to: float) -> void:
	if t < 0.5:
		position = from_pos.lerp(pivot, t * 2.0)
	else:
		position = pivot.lerp(to_pos, (t - 0.5) * 2.0)
	rotation.y = lerpf(yaw_from, yaw_to, t)


func _on_move_done() -> void:
	busy = false


func _build_placeholder() -> void:
	# A silverback gorilla: massive barrel chest and shoulders, a hump of muscle behind the
	# head, arms only a bit longer than the legs but very thick, short legs, black skin on
	# the face, hands and feet, a sagittal crest, and the silver saddle across the lower back.
	# Faces -Z (the wall when climbing); the camera mostly sees his back.
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * grid.cell * 0.35 # sized to one climbing cell
	add_child(_visual)
	_body = Node3D.new() # everything above the waist pivots here
	_body.position = Vector3(0.0, -0.2, 0.0)
	_visual.add_child(_body)

	_mat = _fur(FUR)
	var silver := _fur(SILVER)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = SKIN
	skin.roughness = 0.5
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.95, 0.55, 0.12)
	eye.roughness = 0.1
	eye.emission_enabled = true
	eye.emission = Color(1.0, 0.55, 0.1)
	eye.emission_energy_multiplier = 0.9 # a faint amber glint, not a glow
	var pupil := StandardMaterial3D.new()
	pupil.albedo_color = Color(0.02, 0.02, 0.02)
	pupil.roughness = 0.05
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color(1, 1, 1)

	var shield_mat := StandardMaterial3D.new()
	shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mat.albedo_color = Color(1.0, 0.5, 0.1, 0.18)
	_shield = MeshInstance3D.new()
	var bubble := SphereMesh.new()
	bubble.radius = grid.cell * 0.9
	bubble.height = grid.cell * 1.8
	_shield.mesh = bubble
	_shield.material_override = shield_mat
	_shield.position.y = 0.3
	_shield.visible = false
	add_child(_shield)

	# --- Hips and a big belly.
	var pelvis := _part(_sphere(0.48), _mat, _visual, Vector3(0.0, -0.42, 0.0))
	pelvis.scale = Vector3(1.25, 0.8, 1.0)
	var belly := _part(_sphere(0.62), _mat, _body, Vector3(0.0, 0.3, -0.05))
	belly.scale = Vector3(1.25, 1.05, 1.1)
	# --- Barrel chest and enormous shoulders.
	var chest := _part(_capsule(0.62, 2.3), _mat, _body, Vector3(0.0, 0.92, 0.0))
	chest.rotation_degrees.z = 90.0
	chest.scale = Vector3(1.0, 1.0, 1.15)
	var pecs := _part(_sphere(0.6), _mat, _body, Vector3(0.0, 0.85, -0.2))
	pecs.scale = Vector3(1.6, 0.9, 0.9)
	# Muscle hump behind the head (trapezius) and a broad back.
	var traps := _part(_sphere(0.6), _mat, _body, Vector3(0.0, 1.22, 0.12))
	traps.scale = Vector3(1.55, 0.75, 1.0)
	var back := _part(_sphere(0.65), _mat, _body, Vector3(0.0, 0.7, 0.25))
	back.scale = Vector3(1.6, 1.2, 0.7)
	# The silver saddle: a pale band across the lower back, the silverback's mark.
	var saddle := _part(_sphere(0.55), silver, _body, Vector3(0.0, 0.35, 0.36))
	saddle.scale = Vector3(1.55, 0.85, 0.55)

	# --- Head: low and forward between the shoulders, smooth rounded top, black face.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.5, -0.36)
	_head.scale = Vector3.ONE * 1.3 # a slightly big head, so his face reads on screen
	_body.add_child(_head)
	# Skull: a rounded box, square from a distance but with soft edges and corners.
	_rounded_box(Vector3(0.66, 0.6, 0.62), 0.13, _mat, _head, Vector3(0.0, 0.07, 0.06))
	var face := _part(_sphere(0.28), skin, _head, Vector3(0.0, -0.02, -0.2))
	face.scale = Vector3(1.05, 1.05, 0.7)
	var brow := _part(_capsule(0.08, 0.55), skin, _head, Vector3(0.0, 0.12, -0.36))
	brow.rotation_degrees.z = 90.0
	# Broad, flat gorilla nose with big flared nostrils.
	var nose := _part(_sphere(0.13), skin, _head, Vector3(0.0, -0.06, -0.41))
	nose.scale = Vector3(1.55, 0.8, 0.55)
	var socket_mat := StandardMaterial3D.new()
	socket_mat.albedo_color = Color(0.03, 0.025, 0.025)
	# Wide muzzle, a mouth line and a heavy lower lip.
	var muzzle := _part(_sphere(0.21), skin, _head, Vector3(0.0, -0.2, -0.34))
	muzzle.scale = Vector3(1.35, 0.72, 0.9)
	_part(_box(Vector3(0.28, 0.018, 0.03)), socket_mat, _head, Vector3(0.0, -0.21, -0.52)) # mouth
	var lip := _part(_capsule(0.035, 0.22), skin, _head, Vector3(0.0, -0.245, -0.49))
	lip.rotation_degrees.z = 90.0
	for x in [-1.0, 1.0]:
		# Small, deep-set eyes in dark sockets under the brow ridge.
		var socket := _part(_sphere(0.065), socket_mat, _head, Vector3(x * 0.115, 0.03, -0.35))
		socket.scale = Vector3(1.2, 0.8, 0.6)
		_part(_sphere(0.04), eye, _head, Vector3(x * 0.115, 0.03, -0.375))
		_part(_sphere(0.022), pupil, _head, Vector3(x * 0.115, 0.03, -0.405))
		_part(_sphere(0.007), shine, _head, Vector3(x * 0.115 + 0.012, 0.042, -0.414)) # catchlight
		_part(_sphere(0.04), socket_mat, _head, Vector3(x * 0.065, -0.08, -0.49)) # nostrils
		var cheek := _part(_sphere(0.09), skin, _head, Vector3(x * 0.17, -0.1, -0.33)) # cheek pads
		cheek.scale = Vector3(1.0, 0.8, 0.7)
		_part(_sphere(0.07), skin, _head, Vector3(x * 0.33, 0.05, 0.02)) # small ears, close to the head

	var rim := OmniLight3D.new()
	rim.light_color = Color(0.8, 0.85, 1.0)
	rim.light_energy = tuning.kong_light
	rim.omni_range = grid.cell * 3.6 # also lights the wall around him
	rim.position = Vector3(0.0, grid.cell * 0.7, grid.cell * 1.1) # behind and above: the camera side
	rim.shadow_enabled = false
	add_child(rim)

	_seat = Node3D.new()
	_seat.position = Vector3(-1.0, 1.6, 0.1)
	_body.add_child(_seat)

	# --- Limbs: thick arms only a little longer than the legs; short, sturdy legs.
	_arm_l = _arm(Vector3(-1.12, 0.92, 0.0), -1.0, skin)
	_arm_r = _arm(Vector3(1.12, 0.92, 0.0), 1.0, skin)
	_leg_l = _leg(Vector3(-0.42, -0.5, 0.0), skin)
	_leg_r = _leg(Vector3(0.42, -0.5, 0.0), skin)

	# --- Short shaggy hair on the shoulders and arms, lying backward (not sticking up).
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	_tufts(_body, Vector3(-0.95, 1.0, 0.15), 0.42, 6, rng)
	_tufts(_body, Vector3(0.95, 1.0, 0.15), 0.42, 6, rng)


func _arm(pivot_pos: Vector3, side_sign: float, skin: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_body.add_child(pivot)
	_part(_sphere(0.44), _mat, pivot, Vector3.ZERO) # huge deltoid
	var upper := _part(_capsule(0.3, 1.0), _mat, pivot, Vector3(0.0, 0.4, 0.0))
	upper.scale = Vector3(1.05, 1.0, 1.0)
	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, 0.8, 0.0)
	elbow.rotation_degrees.x = -15.0
	pivot.add_child(elbow)
	var forearm := _part(_capsule(0.3, 0.95), _mat, elbow, Vector3(0.0, 0.36, 0.0))
	forearm.scale = Vector3(1.15, 1.0, 1.1) # forearms as thick as the upper arm
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if side_sign < 0.0 else 8
	_tufts(elbow, Vector3(0.0, 0.15, 0.2), 0.2, 4, rng) # hair hanging off the forearm
	# Big black hand: broad palm and thick fingers curled over the ledge (knuckles on the deck).
	var hand := Node3D.new()
	hand.position = Vector3(0.0, 0.78, -0.03)
	elbow.add_child(hand)
	var palm := _part(_box(Vector3(0.4, 0.32, 0.18)), skin, hand, Vector3.ZERO)
	palm.rotation_degrees.x = -10.0
	for f in 4:
		var finger := _part(_capsule(0.065, 0.28), skin, hand, Vector3((f - 1.5) * 0.095, 0.2, -0.1))
		finger.rotation_degrees.x = -60.0
	var thumb := _part(_capsule(0.065, 0.2), skin, hand, Vector3(side_sign * -0.22, 0.0, -0.06))
	thumb.rotation_degrees.z = side_sign * 45.0
	return pivot


func _leg(pivot_pos: Vector3, skin: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_visual.add_child(pivot)
	_part(_capsule(0.3, 0.8), _mat, pivot, Vector3(0.0, -0.28, 0.0)) # thick thigh
	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.55, 0.0)
	knee.rotation_degrees.x = 25.0
	pivot.add_child(knee)
	_part(_capsule(0.25, 0.65), _mat, knee, Vector3(0.0, -0.25, 0.0)) # short shin
	var foot := _part(_box(Vector3(0.36, 0.14, 0.5)), skin, knee, Vector3(0.0, -0.53, -0.12))
	foot.rotation_degrees.x = -25.0
	for t in 3:
		_part(_sphere(0.06), skin, foot, Vector3((t - 1) * 0.1, 0.0, -0.25))
	var big_toe := _part(_sphere(0.07), skin, foot, Vector3(-0.18, 0.0, -0.12))
	big_toe.scale = Vector3(1.0, 0.9, 1.4)
	return pivot


## Clumps of fur lying back and down along the body (so they never stick up like antennae).
func _tufts(parent: Node3D, center: Vector3, spread: float, count: int, rng: RandomNumberGenerator) -> void:
	for i in count:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.9, -0.1), rng.randf_range(0.4, 1.0)).normalized()
		var tuft := _part(_capsule(0.07, 0.3), _mat, parent, center + dir * spread)
		# Point the tuft along dir (capsules point along +Y).
		tuft.basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.2))


## Fur: dark colour with a noise texture for clumps and a bumpy normal map.
func _fur(base: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.95
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.08
	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.noise = noise
	albedo_tex.width = 128
	albedo_tex.height = 128
	albedo_tex.seamless = true
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.6, 0.6, 0.6), Color(1.0, 1.0, 1.0)])
	albedo_tex.color_ramp = ramp
	m.albedo_texture = albedo_tex
	var normal_tex := NoiseTexture2D.new()
	normal_tex.noise = noise
	normal_tex.width = 128
	normal_tex.height = 128
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = 6.0
	m.normal_enabled = true
	m.normal_texture = normal_tex
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 3.0
	_fur_mats.append([m, base])
	return m


func _part(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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


## A box with rounded edges and corners, built from 3 boxes, 12 edge cylinders and 8 corner spheres.
func _rounded_box(size: Vector3, r: float, mat: Material, parent: Node3D, pos: Vector3) -> void:
	var inner := size - Vector3.ONE * (2.0 * r)
	_part(_box(Vector3(size.x, inner.y, inner.z)), mat, parent, pos)
	_part(_box(Vector3(inner.x, size.y, inner.z)), mat, parent, pos)
	_part(_box(Vector3(inner.x, inner.y, size.z)), mat, parent, pos)
	var h := inner * 0.5
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_part(_sphere(r), mat, parent, pos + Vector3(sx * h.x, sy * h.y, sz * h.z))
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			# Edges along X, Y and Z.
			var ex := _part(_rod(r, inner.x), mat, parent, pos + Vector3(0.0, a * h.y, b * h.z))
			ex.rotation_degrees.z = 90.0
			_part(_rod(r, inner.y), mat, parent, pos + Vector3(a * h.x, 0.0, b * h.z))
			var ez := _part(_rod(r, inner.z), mat, parent, pos + Vector3(a * h.x, b * h.y, 0.0))
			ez.rotation_degrees.x = 90.0


func _rod(r: float, length: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = length
	m.radial_segments = 12
	m.rings = 1
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _cylinder(top_r: float, bottom_r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	return m
