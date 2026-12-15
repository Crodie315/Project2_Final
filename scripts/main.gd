extends Node3D
## Builds the whole game in code: tower, city, rising fire, Kong, trapped people,
## helicopter spray runs, camera, HUD, title/end screens and sound.
## All numbers come from the Tuning node (select it in main.tscn).

static var _skip_title := false ## after the first game, restarting goes straight to play
static var best_score := 0
const RESTART_HOLD_TIME := 1.5

@onready var tuning: Tuning = $Tuning

var grid: TowerGrid
var kong: Kong
var cam: CameraRig
var hud: Hud
var fire_fx: FireFx
var esb: EmpireState
var arena: BossArena = null
var boss_mode := false ## on the rooftop fighting Professor Isaac
var boss_won := false
var opening: OpeningScene = null
var in_opening := false ## the opening cutscene (Isaac in his helicopter) is playing
var bombers: Array = []
var bomber_timer := 0.0
var _restart_hold := 0.0 ## R must be held during play (it sits right next to E and F)
var _hp_bar: MeshInstance3D
var _hp_mat: ShaderMaterial
var _hp_label: Label3D
var _ash: Node3D ## falling ash + drifting embers that follow the camera
var sfx: Sfx
var fire_sound: AudioStreamPlayer

var started := false
var game_over := false
var elapsed := 0.0
var fire_row := 0.0
var fire_speed := 0.0
var health := 0
var lost := 0
var saved := [0, 0, 0] ## per TrappedPerson.Kind
var rescue_points := 0
var max_row := 0
var shield_left := 0.0
var fire_stall_left := 0.0
var people: Array = []
var spawn_timer := 0.0
var spray_timer := 0.0
var heli: Helicopter = null
var fallers: Array = []
var faller_timer := 0.0
var _burn_acc := 0.0
var _burn_text_cd := 0.0


func _ready() -> void:
	randomize()
	_setup_input()
	grid = TowerGrid.new(tuning.columns_per_side, tuning.rows, tuning.cell_size, tuning.podium_height)
	_build_environment()
	_build_tower()
	_build_fire()

	kong = Kong.new()
	add_child(kong)
	kong.setup(grid, tuning, int(grid.columns / 2.0))
	kong.moved.connect(_on_kong_moved)
	_build_health_bar()
	if tuning.ash_particles:
		_build_ash()

	cam = CameraRig.new()
	add_child(cam)
	cam.setup(kong, tuning)
	cam.current = true

	sfx = Sfx.new()
	add_child(sfx)
	var fire_loop := Sfx.load_loop("fire_loop")
	fire_sound = AudioStreamPlayer.new()
	fire_sound.stream = fire_loop
	add_child(fire_sound)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.camera = cam
	hud.people = people
	hud.set_vignette(tuning.vignette_strength)
	hud.fallers = fallers
	hud.start_requested.connect(_start)
	hud.restart_requested.connect(_restart)

	health = tuning.max_health
	fire_row = tuning.fire_start_row
	fire_speed = tuning.fire_rows_per_second
	spawn_timer = tuning.first_spawn_delay
	spray_timer = tuning.first_spray_delay
	faller_timer = tuning.first_faller_delay
	bomber_timer = tuning.first_bomber_delay
	_place_fire()
	_update_hud()

	if _skip_title:
		_start()
	else:
		hud.show_title()


func _start() -> void:
	if started:
		return
	started = true
	hud.hide_overlay()
	if tuning.boss_enabled and tuning.start_at_boss:
		_start_fire_sound()
		_begin_boss() # testing / demo shortcut
		return
	if tuning.opening_enabled and not _skip_title:
		# Opening cutscene first: Isaac taunts Kong from his helicopter.
		in_opening = true
		opening = OpeningScene.new()
		add_child(opening)
		opening.setup(tuning, grid, kong, sfx, esb.deck_y)
		opening.finished.connect(_end_opening)
		return
	_start_fire_sound()


func _end_opening() -> void:
	in_opening = false
	opening = null
	cam.current = true
	hud.letterbox = false
	hud.subtitle = ""
	_start_fire_sound()
	hud.boss_message = "CLIMB TO THE ROOFTOP!"
	get_tree().create_timer(2.5).timeout.connect(_clear_climb_banner)


func _clear_climb_banner() -> void:
	if not boss_mode:
		hud.boss_message = ""


func _start_fire_sound() -> void:
	if fire_sound.stream != null and not fire_sound.playing:
		fire_sound.play()


func _restart() -> void:
	_skip_title = true
	get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_update_health_bar()
	if _ash != null:
		var view_cam := get_viewport().get_camera_3d()
		if view_cam != null:
			_ash.global_position = view_cam.global_position
	# Restart: one tap on the end screen, but HELD for a moment during play, so brushing
	# R (between E and F) in a fight doesn't throw the game away.
	if game_over:
		if Input.is_action_just_pressed("restart"):
			_restart()
			return
	elif started and Input.is_action_pressed("restart"):
		_restart_hold += delta
		hud.restart_hold = _restart_hold / RESTART_HOLD_TIME
		if _restart_hold >= RESTART_HOLD_TIME:
			_restart()
			return
	else:
		_restart_hold = 0.0
		hud.restart_hold = 0.0
	if not started or game_over:
		return
	if in_opening:
		if is_instance_valid(opening):
			hud.letterbox = opening.letterbox
			hud.subtitle = opening.subtitle
		return
	elapsed += delta
	if boss_mode:
		_update_boss_hud()
		return
	shield_left = maxf(shield_left - delta, 0.0)
	fire_stall_left = maxf(fire_stall_left - delta, 0.0)
	kong.set_shield(shield_left > 0.0)
	_read_input()
	_update_fire(delta)
	_update_spawning(delta)
	_update_sprays(delta)
	_update_bombers(delta)
	_update_fallers(delta)
	_update_fire_sound()
	_update_hud()


## 0 at the bottom of the shaft, 1 at the top. Drives the difficulty.
func _progress() -> float:
	return clampf(float(kong.row) / float(grid.rows - 1), 0.0, 1.0)


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	var keys := {
		"climb_left": [KEY_A, KEY_LEFT],
		"climb_right": [KEY_D, KEY_RIGHT],
		"climb_up": [KEY_W, KEY_UP],
		"climb_down": [KEY_S, KEY_DOWN],
		"restart": [KEY_R],
		"attack": [KEY_E],
		"jump": [KEY_SPACE],
		"throw": [KEY_F],
	}
	var pads := {
		"climb_left": JOY_BUTTON_DPAD_LEFT,
		"climb_right": JOY_BUTTON_DPAD_RIGHT,
		"climb_up": JOY_BUTTON_DPAD_UP,
		"climb_down": JOY_BUTTON_DPAD_DOWN,
		"restart": JOY_BUTTON_START,
		"attack": JOY_BUTTON_X,
		"jump": JOY_BUTTON_A,
		"throw": JOY_BUTTON_Y,
	}
	for action in keys:
		if InputMap.has_action(action):
			continue # already set up (scene was reloaded)
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		var pad := InputEventJoypadButton.new()
		pad.button_index = pads[action]
		InputMap.action_add_event(action, pad)


func _read_input() -> void:
	var dc := 0
	var dr := 0
	if Input.is_action_pressed("climb_right"):
		dc += 1
	if Input.is_action_pressed("climb_left"):
		dc -= 1
	if Input.is_action_pressed("climb_up"):
		dr += 1
	if Input.is_action_pressed("climb_down"):
		dr -= 1
	if Input.is_action_just_pressed("jump"):
		kong.try_leap(tuning.leap_rows) # Space: leap up the wall
	elif dc != 0 or dr != 0:
		kong.try_move(dc, dr)


# ---------------------------------------------------------------- fire

func _update_fire(delta: float) -> void:
	if not tuning.fire_enabled:
		return
	fire_speed += tuning.fire_acceleration * delta
	if fire_stall_left <= 0.0: # a rescued SPOTTER stalls the fire
		var boost := 1.0 + tuning.fire_speedup_at_top * _progress()
		# The fire spreads up after Kong: the further ahead he gets, the faster it climbs.
		var gap := float(kong.row) - fire_row
		var chase := maxf(gap - tuning.fire_catch_up_gap, 0.0) * tuning.fire_catch_up_strength
		fire_row += (fire_speed * boost + chase) * delta
	_place_fire()
	for p in people.duplicate():
		if not p.resolved and fire_row >= p.row:
			p.fall()
	if fire_row >= kong.row:
		kong.heat = 1.0
		kong.speed_scale = 1.0 - tuning.heat_slowdown
		_burn(delta)
	else:
		_heat(delta)


## Close above the flames: Kong loses health and climbs slower, more the closer he is.
func _heat(delta: float) -> void:
	var gap := float(kong.row) - fire_row
	var h := clampf(1.0 - gap / tuning.heat_rows, 0.0, 1.0)
	kong.heat = h
	kong.speed_scale = 1.0 - tuning.heat_slowdown * h
	if h <= 0.0:
		return
	_burn_text_cd -= delta
	if _burn_text_cd <= 0.0 and h > 0.3:
		_burn_text_cd = 1.6
		_float_text("TOO HOT!  CLIMB!", Color(1.0, 0.55, 0.15))
	_burn_acc += tuning.heat_damage_per_second * h * delta
	if _burn_acc >= 1.0:
		var d := int(_burn_acc)
		_burn_acc -= d
		_damage(d, "THE FIRE CAUGHT KONG")


## Kong is in the flames: either game over at once, or he loses health until he climbs out.
func _burn(delta: float) -> void:
	if tuning.fire_instant_death:
		_end(false, "THE FIRE CAUGHT KONG")
		return
	_burn_text_cd -= delta
	if _burn_text_cd <= 0.0:
		_burn_text_cd = 1.2
		_float_text("BURNING!  CLIMB!", Color(1.0, 0.45, 0.1))
		cam.shake(0.25, 0.2)
	_burn_acc += tuning.burn_damage_per_second * delta
	if _burn_acc >= 1.0:
		var d := int(_burn_acc)
		_burn_acc -= d
		_damage(d, "THE FIRE CAUGHT KONG")


func _place_fire() -> void:
	fire_fx.set_fire_top(grid.row_height(fire_row), tuning.fire_enabled)


## Louder the closer the flames are to Kong.
func _update_fire_sound() -> void:
	if fire_sound.stream == null:
		return
	var gap := float(kong.row) - fire_row
	fire_sound.volume_db = lerpf(0.0, -28.0, clampf(gap / 14.0, 0.0, 1.0))


# ---------------------------------------------------------------- rescues

func _update_spawning(delta: float) -> void:
	if not tuning.rescues_enabled:
		return
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	spawn_timer = lerpf(tuning.spawn_interval, tuning.spawn_interval_at_top, _progress())
	if people.size() >= tuning.max_trapped:
		return
	for _attempt in 10:
		var s := randi() % 4
		var c := randi() % grid.columns
		var r := clampi(kong.row + randi_range(tuning.spawn_rows_above_min, tuning.spawn_rows_above_max),
			0, grid.rows - 1)
		if r <= fire_row + 1.0:
			continue
		if s == kong.side and c == kong.column and r == kong.row:
			continue
		if _person_at(s, c, r) != null:
			continue
		var p := TrappedPerson.new()
		add_child(p)
		var hold := lerpf(tuning.fall_time, tuning.fall_time_at_top, _progress())
		p.setup(grid, s, c, r, hold, _pick_kind())
		p.fell.connect(_on_person_fell)
		people.append(p)
		return


func _pick_kind() -> TrappedPerson.Kind:
	var weights := [tuning.child_weight, tuning.firefighter_weight, tuning.spotter_weight]
	var total := 0.0
	for w in weights:
		total += w
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i as TrappedPerson.Kind
	return TrappedPerson.Kind.CHILD


func _person_at(s: int, c: int, r: int) -> TrappedPerson:
	for p in people:
		if not p.resolved and p.side == s and p.column == c and p.row == r:
			return p
	return null


func _on_kong_moved(s: int, c: int, r: int) -> void:
	if not started or game_over:
		return
	max_row = maxi(max_row, r)
	var p := _person_at(s, c, r)
	if p != null:
		_rescue(p)
	if r >= grid.rows - 1:
		if tuning.boss_enabled:
			_begin_boss()
		else:
			_end(true, "KONG REACHED THE TOP!")


# ---------------------------------------------------------------- rooftop boss

## Kong reached the top: fade out and start the fight on the 102nd-floor observatory.
func _begin_boss() -> void:
	if boss_mode:
		return
	boss_mode = true
	hud.fade_through(_enter_arena)


func _enter_arena() -> void:
	# Clear everything from the climb.
	for p in people:
		p.queue_free()
	people.clear()
	for f in fallers:
		f.queue_free()
	fallers.clear()
	if heli != null:
		heli.queue_free()
		heli = null
	for b in bombers:
		if is_instance_valid(b):
			b.queue_free()
	bombers.clear()
	shield_left = 0.0
	kong.set_shield(false)
	kong.heat = 0.0
	kong.speed_scale = 1.0
	max_row = grid.rows - 1
	health = maxi(health, tuning.boss_min_health) # Kong catches his breath
	if fire_sound.playing:
		create_tween().tween_property(fire_sound, "volume_db", -30.0, 1.0)

	arena = BossArena.new()
	add_child(arena)
	arena.setup(tuning, kong, sfx, Vector3(0.0, esb.deck_y, 0.0), esb.mast_radius)
	arena.kong_hurt.connect(func(amount: int) -> void: _damage(amount, "PROFESSOR ISAAC WON"))
	arena.summit_y = esb.summit_y
	arena.boss_defeated.connect(_on_boss_defeated)
	arena.kong_healed.connect(_on_potion)
	arena.outro_finished.connect(func() -> void: _end(true, "PROFESSOR ISAAC DEFEATED!"))
	hud.boss_visible = true
	_update_boss_hud()


func _on_potion(amount: int) -> void:
	health = mini(health + amount, tuning.max_health)
	_float_text("+%d HEALTH" % amount, Color(1.0, 0.45, 0.6))


func _update_boss_hud() -> void:
	if arena == null:
		return
	hud.letterbox = arena.letterbox
	hud.subtitle = arena.subtitle
	hud.boss_visible = not arena.intro_active and not arena.outro_active
	hud.boss_name = arena.boss_name()
	hud.boss_hp = arena.isaac.hp_fraction()
	hud.boss_serum = arena.serum
	hud.boss_mutated = arena.isaac.mutated
	hud.boss_message = arena.message
	hud.status.text = "Health %d / %d     Score %d\n%s\nHold R: restart" % [
		health, tuning.max_health, _score(false), arena.status_line()]


func _on_boss_defeated() -> void:
	boss_won = true # the end screen comes after the victory cutscene (outro_finished)


func _rescue(p: TrappedPerson) -> void:
	people.erase(p)
	p.rescue()
	_give_reward(p.kind, "")


## Shared by trapped people (rescued) and falling people (caught).
func _give_reward(kind: TrappedPerson.Kind, prefix: String) -> void:
	var color: Color = TrappedPerson.KIND_COLORS[kind]
	saved[kind] += 1
	health = mini(health + tuning.rescue_heal, tuning.max_health)
	sfx.play("rescue")
	match kind:
		TrappedPerson.Kind.CHILD:
			health = mini(health + tuning.child_heal, tuning.max_health)
			rescue_points += tuning.points_child
			_float_text(prefix + "CHILD SAVED  +%d HEALTH" % (tuning.child_heal + tuning.rescue_heal), color)
		TrappedPerson.Kind.FIREFIGHTER:
			shield_left = tuning.shield_time
			rescue_points += tuning.points_firefighter
			_float_text(prefix + "FIREFIGHTER  SHIELD %ds" % int(tuning.shield_time), color)
			sfx.play("shield", -4.0)
		TrappedPerson.Kind.SPOTTER:
			fire_stall_left = tuning.fire_stall_time
			rescue_points += tuning.points_spotter
			_float_text(prefix + "SPOTTER  FIRE STALLED %ds" % int(tuning.fire_stall_time), color)
			sfx.play("stall", -4.0)


# ---------------------------------------------------------------- falling people

func _update_fallers(delta: float) -> void:
	# Catch anyone falling through Kong's cell this frame.
	for f in fallers.duplicate():
		if f.passes_cell(kong.side, kong.column, kong.row):
			f.catch()
	if not tuning.fallers_enabled:
		return
	faller_timer -= delta
	if faller_timer > 0.0:
		return
	faller_timer = lerpf(tuning.faller_interval, tuning.faller_interval_at_top, _progress())
	var r := mini(kong.row + tuning.faller_rows_above, grid.rows - 1)
	if r < kong.row + 4:
		return # too close to the top to see them coming
	var spread := tuning.faller_max_columns_away
	var c := clampi(kong.column + randi_range(-spread, spread), 0, grid.columns - 1)
	var f := FallingPerson.new()
	add_child(f)
	f.setup(grid, tuning, kong.side, c, r, _pick_kind())
	f.finished.connect(_on_faller_finished)
	fallers.append(f)
	sfx.play("warning", -2.0, 0.8)


func _on_faller_finished(f: FallingPerson, caught: bool) -> void:
	fallers.erase(f)
	if game_over:
		return
	if caught:
		_give_reward(f.kind, "CAUGHT!  ")
		cam.shake(0.2, 0.15)
	elif tuning.faller_miss_damage > 0:
		lost += 1
		_damage(tuning.faller_miss_damage, "KONG RAN OUT OF STRENGTH")


func _on_person_fell(p: TrappedPerson) -> void:
	if not people.has(p):
		return
	people.erase(p)
	lost += 1
	sfx.play("fall", -9.0)
	_damage(tuning.fall_damage, "KONG RAN OUT OF STRENGTH")


func _damage(amount: int, reason: String) -> void:
	health -= amount
	if health <= 0:
		health = 0
		_end(false, reason)


# ---------------------------------------------------------------- helicopters

func _update_sprays(delta: float) -> void:
	if heli != null:
		_check_spray_hit()
		return
	if not tuning.sprays_enabled:
		return
	spray_timer -= delta
	if spray_timer > 0.0:
		return
	heli = Helicopter.new()
	add_child(heli)
	heli.finished.connect(_on_heli_finished)
	heli.warned.connect(func(_h: Helicopter) -> void: sfx.play("warning", -6.0))
	heli.spray_started.connect(func(h: Helicopter) -> void: sfx.play("hiss" if h.is_co2 else "splash", -8.0, 0.8))
	heli.setup(grid, tuning, kong, kong.side, randf() < tuning.co2_chance)


## Every frame while the spray is landing: if Kong is in the area (even if he climbs
## into it late), he gets hit once.
func _check_spray_hit() -> void:
	if heli.hit_kong or not heli.is_landing():
		return
	if not heli.zone_has(kong.side, kong.column, kong.row):
		return
	heli.hit_kong = true
	if shield_left > 0.0: # FIREFIGHTER shield
		_float_text("BLOCKED!", Color(1.0, 0.6, 0.2))
		sfx.play("shield")
		return
	if heli.is_co2:
		kong.stun(tuning.co2_stun_time)
		_float_text("FROZEN!", Color(0.85, 0.95, 1.0))
		sfx.play("hiss")
		cam.shake(0.3, 0.2)
	else:
		_water_hit()


## Water (helicopter or plane) washes Kong down the wall.
func _water_hit() -> void:
	var min_row := 0
	if not tuning.water_can_push_into_fire:
		min_row = clampi(ceili(fire_row) + 1, 0, grid.rows - 1)
	var slid := kong.slide_down(tuning.water_slide_rows, min_row)
	_float_text("SPLASH!  -%d m" % (slid * int(grid.cell)), Color(0.5, 0.75, 1.0))
	sfx.play("splash")
	cam.shake(0.5, 0.45)
	_damage(tuning.water_damage, "KONG WAS WASHED OFF THE TOWER")


# ---------------------------------------------------------------- water-bomber planes

## Every so often two planes make passes across Kong's side, on two different bands.
func _update_bombers(delta: float) -> void:
	if not tuning.bombers_enabled:
		return
	bomber_timer -= delta
	if bomber_timer > 0.0:
		return
	bomber_timer = lerpf(tuning.bomber_interval, tuning.bomber_interval_at_top, _progress())
	var dir := 1.0 if randf() < 0.5 else -1.0
	var offset := tuning.bomber_second_offset
	if kong.row + offset > grid.rows - 2:
		offset = -offset
	for i in 2:
		var plane := WaterBomber.new()
		add_child(plane)
		var row := kong.row + (0 if i == 0 else offset)
		plane.setup(grid, tuning, kong, kong.side, row, dir if i == 0 else -dir, i * 1.3)
		plane.hit_kong.connect(_on_bomber_hit)
		bombers.append(plane)
	sfx.play("warning", 0.0, 0.7)


func _on_bomber_hit(_plane: WaterBomber) -> void:
	if game_over or boss_mode:
		return
	if shield_left > 0.0:
		_float_text("BLOCKED!", Color(1.0, 0.6, 0.2))
		sfx.play("shield")
		return
	_water_hit()


## Big text that pops up next to Kong and floats away.
func _float_text(text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 96
	label.outline_size = 20
	label.pixel_size = 0.01
	label.modulate = color
	add_child(label)
	label.global_position = kong.global_position + Vector3.UP * 2.2 \
		+ TowerGrid.side_normal(kong.side) * 1.5
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 2.5, 1.5)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.5).set_delay(0.6)
	tween.tween_callback(label.queue_free)


func _on_heli_finished(_h: Helicopter) -> void:
	heli = null
	spray_timer = lerpf(tuning.spray_interval, tuning.spray_interval_at_top, _progress())


# ---------------------------------------------------------------- game state

func _score(won: bool) -> int:
	var total := max_row * tuning.points_per_row + rescue_points - lost * tuning.lost_penalty
	if won:
		total += tuning.win_bonus
	if boss_won:
		total += tuning.boss_bonus
	return maxi(total, 0)


func _update_hud() -> void:
	var line1 := "Health %d / %d     Height %d m     Saved %d     Lost %d     Score %d" % [
		health, tuning.max_health, int(grid.row_height(kong.row)),
		saved[0] + saved[1] + saved[2], lost, _score(false)]
	var extras := []
	if kong.is_stunned():
		extras.append("FROZEN!")
	if shield_left > 0.0:
		extras.append("SHIELD %ds" % ceili(shield_left))
	if fire_stall_left > 0.0:
		extras.append("FIRE STALLED %ds" % ceili(fire_stall_left))
	if kong.heat > 0.0:
		extras.append("TOO HOT: climbing %d%% slower" % int((1.0 - kong.speed_scale) * 100.0))
	var line2 := "Fire is %d m below Kong" % maxi(int((kong.row - fire_row) * grid.cell), 0)
	if not extras.is_empty():
		line2 += "     " + "   ".join(PackedStringArray(extras))
	hud.status.text = line1 + "\n" + line2 + "\nWASD / arrows: climb    Space: leap    Hold R: restart"


func _end(won: bool, title: String) -> void:
	if game_over:
		return
	game_over = true
	_update_hud()
	if fire_sound.playing:
		var tween := create_tween()
		tween.tween_property(fire_sound, "volume_db", -40.0, 1.5)
	sfx.play("win" if won else "lose")
	hud.boss_visible = false
	hud.boss_message = ""
	hud.letterbox = false
	if arena != null:
		arena.stopped = true
	var score := _score(won)
	var new_best := score > best_score
	best_score = maxi(best_score, score)
	var total_saved: int = saved[0] + saved[1] + saved[2]
	var body := "Height reached:  [b]%d m[/b] of %d m\n" % [int(grid.row_height(max_row)), int(grid.row_height(grid.rows - 1))]
	body += "Saved:  [b]%d[/b]   ([color=#ff8cbf]%d children[/color], [color=#ff7a10]%d firefighters[/color], [color=#4cd966]%d spotters[/color])\n" % [
		total_saved, saved[0], saved[1], saved[2]]
	body += "Lost:  [b]%d[/b]\n" % lost
	if boss_won:
		body += "Rooftop:  [b][color=#7dff7d]Professor Isaac defeated, the heroine is free[/color][/b]\n"
	elif boss_mode:
		body += "Rooftop:  [b]Professor Isaac %s[/b]\n" % ("won" if arena != null and arena.isaac.mutated else "won")
	body += "Time:  [b]%d:%02d[/b]\n\n" % [int(elapsed) / 60, int(elapsed) % 60]
	body += "[font_size=34]SCORE  [b]%d[/b][/font_size]\n" % score
	body += "[color=#ffd75a]NEW BEST![/color]" if new_best else "Best:  %d" % best_score
	hud.show_end(title, body)


# ---------------------------------------------------------------- world building

## Dark, realistic disaster night: starry sky with a moon, an orange glow on the horizon
## from the fire, cold moonlight, smoky haze lit by the flames, strong bloom, ACES grading.
const NIGHT_SKY_SHADER := """
shader_type sky;
uniform vec3 top_color = vec3(0.006, 0.01, 0.028);
uniform vec3 horizon_color = vec3(0.16, 0.07, 0.035); // the city burning below
uniform vec3 ground_color = vec3(0.012, 0.01, 0.008);
uniform vec3 moon_dir = vec3(-0.45, 0.38, -0.8);
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.45, h));
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, smoothstep(0.0, -0.15, h));
	}
	// Stars, fading out near the smoky horizon.
	vec3 cell = floor(d * 380.0);
	float n = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	col += vec3(0.8, 0.85, 1.0) * step(0.9982, n) * smoothstep(0.08, 0.45, h) * 0.9;
	// Moon with a soft halo.
	float m = dot(d, normalize(moon_dir));
	col += vec3(0.95, 0.95, 1.0) * smoothstep(0.99935, 0.99955, m) * 3.0;
	col += vec3(0.25, 0.3, 0.42) * pow(max(m, 0.0), 120.0) * 0.5;
	COLOR = col;
}
"""


func _build_environment() -> void:
	var sky_shader := Shader.new()
	sky_shader.code = NIGHT_SKY_SHADER
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.26, 0.34) # cold night ambient
	env.ambient_light_energy = 1.1
	# Cinematic grading: ACES, strong bloom on lights and fire, more contrast, a bit desaturated.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = tuning.exposure
	env.glow_enabled = true
	env.glow_intensity = 1.1
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 0.92
	env.ssao_enabled = true
	env.ssao_intensity = 1.5
	# Distance haze: dark, smoky, faintly orange from the fire.
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.11, 0.08)
	env.fog_density = tuning.fog_density
	env.fog_sky_affect = 0.25
	# Smoke in the air that the flames and searchlights light up.
	if tuning.volumetric_smoke:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.006
		env.volumetric_fog_albedo = Color(0.35, 0.32, 0.3)
		env.volumetric_fog_length = 120.0
		env.volumetric_fog_anisotropy = 0.3
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Cold moonlight from the moon's direction in the sky.
	var moon := DirectionalLight3D.new()
	add_child(moon)
	var moon_dir := Vector3(-0.45, 0.38, -0.8).normalized()
	moon.look_at_from_position(Vector3.ZERO, -moon_dir, Vector3.UP)
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = tuning.moon_energy
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 250.0

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000.0, 3000.0)
	ground.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.035, 0.035, 0.04) # wet night asphalt
	ground_mat.roughness = 0.35
	ground.material_override = ground_mat
	add_child(ground)


func _build_tower() -> void:
	esb = EmpireState.new()
	add_child(esb)
	esb.setup(grid, tuning)
	if tuning.emergency_vehicles:
		var street := EmergencyScene.new()
		add_child(street)
		street.setup(tuning.podium_width * 0.5)
	if tuning.city_enabled:
		var city := City.new()
		add_child(city)
		# Leave room around the tower for the camera and helicopters.
		city.setup(tuning, maxf(26.0, grid.half_width + tuning.camera_distance + 10.0))


func _build_fire() -> void:
	fire_fx = FireFx.new()
	add_child(fire_fx)
	fire_fx.setup(grid, tuning)


# ---------------------------------------------------------------- health bar over Kong

const HP_BAR_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled;
uniform float fill = 1.0;
uniform vec4 fill_color : source_color = vec4(0.2, 1.0, 0.3, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.05, 0.05, 0.75);
void vertex() {
	// Always face the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	bool edge = UV.x < 0.015 || UV.x > 0.985 || UV.y < 0.1 || UV.y > 0.9;
	vec4 c = UV.x < fill ? fill_color : back_color;
	if (edge) { c = vec4(0.0, 0.0, 0.0, 1.0); }
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""


func _build_health_bar() -> void:
	var shader := Shader.new()
	shader.code = HP_BAR_SHADER
	_hp_mat = ShaderMaterial.new()
	_hp_mat.shader = shader
	_hp_bar = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.4, 0.3)
	_hp_bar.mesh = quad
	_hp_bar.material_override = _hp_mat
	_hp_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hp_bar)
	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.no_depth_test = true
	_hp_label.font_size = 40
	_hp_label.outline_size = 10
	_hp_label.pixel_size = 0.01
	add_child(_hp_label)


## Kong's health, shown above his head (green, then yellow, then red as it drops).
func _update_health_bar() -> void:
	var shown := tuning.kong_health_bar and started and not game_over and not hud.letterbox and not in_opening
	_hp_bar.visible = shown
	_hp_label.visible = shown
	if not shown:
		return
	var f := clampf(float(health) / float(tuning.max_health), 0.0, 1.0)
	var col := Color(1.0, 0.2, 0.15).lerp(Color(1.0, 0.85, 0.1), clampf(f * 2.0, 0.0, 1.0))
	col = col.lerp(Color(0.25, 1.0, 0.35), clampf(f * 2.0 - 1.0, 0.0, 1.0))
	if f < 0.25: # low: pulse
		col = col.lerp(Color.WHITE, 0.3 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)))
	_hp_mat.set_shader_parameter("fill", f)
	_hp_mat.set_shader_parameter("fill_color", col)
	var above := kong.global_position + Vector3.UP * (grid.cell * 1.25)
	_hp_bar.global_position = above
	_hp_label.global_position = above + Vector3.UP * 0.4
	_hp_label.text = "KONG  %d / %d" % [health, tuning.max_health]
	_hp_label.modulate = col


# ---------------------------------------------------------------- ash and embers

## Grey ash drifting down and glowing embers floating up, all around whichever camera is active.
func _build_ash() -> void:
	_ash = Node3D.new()
	add_child(_ash)
	_ash.add_child(_air_particles(500, Color(0.55, 0.53, 0.5, 0.8), 0.06, Vector3(0.6, -1.2, 0.3), false))
	_ash.add_child(_air_particles(160, Color(1.0, 0.5, 0.15, 1.0), 0.05, Vector3(0.4, 1.5, 0.2), true))


func _air_particles(amount: int, color: Color, size: float, drift: Vector3, glowing: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	if glowing:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = color * 3.0
	quad.material = m
	p.mesh = quad
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false # they stay in the world while the emitter follows the camera
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22.0, 14.0, 22.0)
	p.direction = drift.normalized()
	p.spread = 25.0
	p.initial_velocity_min = drift.length() * 0.5
	p.initial_velocity_max = drift.length() * 1.2
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	return p
