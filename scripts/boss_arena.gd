class_name BossArena
extends Node3D
## Rooftop Easter egg, a tribute to the King Kong films: the boss fight on the
## Empire State Building's 102nd-floor observatory (enlarged for gameplay):
## a round glass-walled deck around the mast, with brass rails, tower viewers and
## Art Deco elevator doors on the core.
## The heroine is locked in a metal cage. A short cutscene comes first: Professor Isaac
## tells Kong he'll have to defeat him to get her back, injects himself with his serum and
## mutates. Then the fight: Kong walks the deck, picks up weapons lying around, and stops
## Isaac taking booster doses at his console. Defeating him completes the level.
## The cutscene can be skipped with Space / Enter.
## Controls: WASD / arrows / d-pad to walk, E / gamepad X to attack, Space / gamepad A to jump.

signal kong_hurt(amount: int)
signal boss_defeated
signal outro_finished ## the victory cutscene is over
signal kong_healed(amount: int) ## Kong drank a health potion

enum Weapon { FISTS, GIRDER, EXTINGUISHER, EXPLOSIVES }
const WEAPON_NAMES := ["Fists", "Steel girder", "Fire extinguisher", "Explosives"]
const TERRAZZO := Color(0.78, 0.74, 0.66)
const BRASS := Color(0.85, 0.65, 0.3)
const SERUM_GREEN := Color(0.3, 1.0, 0.35)

var tuning: Tuning
var kong: Kong
var sfx: Sfx
var isaac: IsaacBoss
var cam: Camera3D
var center: Vector3 ## middle of the deck floor (world)
var core_r := 3.0
var deck_r := 16.0
var weapon: Weapon = Weapon.FISTS
var weapon_uses := 0
var serum := 0.0 ## 0..1: how far Isaac's injection has got
var message := "" ## banner text for the HUD
var intro_active := false ## the pre-fight cutscene is playing
var letterbox := false ## cinematic black bars
var subtitle := "" ## cutscene dialogue line
var outro_active := false ## the victory cutscene is playing
var summit_y := 0.0 ## top of the mast (set by main.gd from the building)
var finished := false
var stopped := false ## game over: freeze the fight

var _kong_lift := 1.5
var _colliders: Array = [] ## [flat position, radius]
var _pickups: Array = [] ## {node, type, pos, respawn}
var _flasks: Array = [] ## {node, marker, from, to, t, dur}
var _console_pos := Vector3.ZERO
var _console_stand := Vector3.ZERO
var _vial_mat: StandardMaterial3D
var _cage_door: Node3D
var _heroine: Heroine
var _held: Node3D
var _charge_marker: MeshInstance3D
var _charge_dir := Vector3.ZERO
var _charge_hit := false
var _cry_timer := 3.0
var _throw_timer := 2.5
var _serum_timer := 4.0
var _charge_timer := 6.0
var _pending_hit := -1.0
var _throw_anim := 0.0
var _intro_left := 3.5
var _roam_target := Vector3.ZERO
var _roam_retarget := 0.0
var _shake := 0.0
var _victory_time := 0.0
var bombs := 0 ## explosives carried (F throws one)
var _bombs_in_air: Array = [] ## {node, from, to, t}
var _aim_marker: MeshInstance3D
var _dash_marker: MeshInstance3D
var _dash_state := 0 ## 0 none, 1 showing the path, 2 dashing
var _dash_t := 0.0
var _dash_from := Vector3.ZERO
var _dash_to := Vector3.ZERO
var _dash_cd := 0.0
var _last_attack_press := -10.0
var _orbit_summit := false
var _orbit_angle := 0.0
var _summit_point := Vector3.ZERO
var _biplanes: Array = [] ## [node, radius, height, speed, angle]
var _outro_done := false
var _potions: Array = [] ## {node, pos, life}
var _potion_timer := 8.0
var _skip := false
var _inject_tween: Tween
var _cine_pos := Vector3.ZERO
var _cine_look := Vector3.ZERO
var _cage_pos := Vector3.ZERO
var _enraged_left := 0.0
var _fight_banner_left := 0.0


func setup(p_tuning: Tuning, p_kong: Kong, p_sfx: Sfx, floor_center: Vector3, p_core_r: float) -> void:
	tuning = p_tuning
	kong = p_kong
	sfx = p_sfx
	center = floor_center
	core_r = p_core_r
	deck_r = tuning.deck_radius
	_kong_lift = tuning.cell_size * 0.6

	_build_deck()
	var cage_dir := Vector3(0.0, 0.0, 1.0)
	_cage_pos = center + cage_dir * (deck_r - 3.4)
	_build_cage(_cage_pos)
	_console_pos = center - cage_dir * (deck_r - 3.0)
	_console_stand = _console_pos + cage_dir * 1.6
	_build_console(_console_pos)
	var mid := (core_r + deck_r) * 0.5
	# Weapons scattered on two rings around the deck, alternating girder / extinguisher.
	var k := 0
	for a in [40.0, 100.0, 150.0, 210.0, 260.0, 320.0]:
		var ang: float = deg_to_rad(a)
		var t: Weapon = Weapon.GIRDER if k % 2 == 0 else Weapon.EXTINGUISHER
		var r := mid * (0.75 if k % 2 == 0 else 1.25)
		_spawn_pickup(t, center + Vector3(sin(ang), 0.0, cos(ang)) * r)
		k += 1
	for a in [10.0, 125.0, 245.0]: # crates of explosives
		var ang: float = deg_to_rad(a)
		_spawn_pickup(Weapon.EXPLOSIVES, center + Vector3(sin(ang), 0.0, cos(ang)) * mid)

	isaac = IsaacBoss.new()
	add_child(isaac)
	isaac.setup(tuning.isaac_hp)
	isaac.global_position = _console_stand
	isaac.set_state(IsaacBoss.State.INTRO)

	kong.enter_free_mode()
	kong.global_position = center + Vector3(mid, _kong_lift, 0.0)
	kong.rotation = Vector3(0.0, atan2(1.0, 0.0), 0.0) # face the middle (-X)
	_held = Node3D.new()
	kong.add_child(_held)

	_charge_marker = _flat_marker(Vector2(2.4, 14.0), Color(1.0, 0.1, 0.05, 0.4))
	_charge_marker.visible = false
	_aim_marker = _flat_marker(Vector2(tuning.bomb_radius * 2.0, tuning.bomb_radius * 2.0), Color(1.0, 0.55, 0.05, 0.35), true)
	_aim_marker.visible = false
	_dash_marker = _flat_marker(Vector2(2.0, 1.0), Color(1.0, 0.9, 0.2, 0.45))
	_dash_marker.visible = false

	cam = Camera3D.new()
	cam.fov = 70.0
	add_child(cam)
	cam.global_position = kong.global_position + Vector3(12.0, 8.0, 0.0)
	cam.current = true
	_cine_pos = cam.global_position
	_cine_look = center
	_play_intro()


func boss_name() -> String:
	return "MUTANT ISAAC" if isaac.mutated else "PROFESSOR ISAAC"


func status_line() -> String:
	var w: String = WEAPON_NAMES[weapon]
	if weapon != Weapon.FISTS:
		w += " (%d left)" % weapon_uses
	return "Weapon: %s   Explosives: %d     E: attack   E E: dash   F: throw explosive   Space: jump" % [w, bombs]


func _process(delta: float) -> void:
	if (intro_active or outro_active) and (Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept")):
		_skip = true
	_fight_banner_left = maxf(_fight_banner_left - delta, 0.0)
	_enraged_left = maxf(_enraged_left - delta, 0.0)
	_update_camera(delta)
	_update_pickups(delta)
	_update_flasks(delta)
	_update_heroine(delta)
	_vial_mat.emission_energy_multiplier = 1.0 + serum * 5.0 + (1.5 * sin(Time.get_ticks_msec() * 0.02) if isaac.state == IsaacBoss.State.INJECTING else 0.0)
	_update_biplanes(delta)
	if finished:
		_victory_time += delta
		return
	if stopped:
		return
	if intro_active:
		isaac.animate(delta, false, 0.0)
		kong.free_move(Vector3.ZERO, 0.0, delta)
		return
	_control_kong(delta)
	_update_isaac(delta)
	_update_message()


# ---------------------------------------------------------------- Kong

func _control_kong(delta: float) -> void:
	var input := Vector2(
		Input.get_action_strength("climb_right") - Input.get_action_strength("climb_left"),
		Input.get_action_strength("climb_up") - Input.get_action_strength("climb_down"))
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := cam.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	if _dash_state != 0:
		_update_dash(delta)
		kong.global_position.y = center.y + _kong_lift + kong.jump_y
		return
	kong.free_move(right * input.x + fwd * input.y, tuning.kong_walk_speed, delta)
	_confine(kong, 1.2)
	if Input.is_action_just_pressed("jump"):
		kong.free_jump()
	kong.global_position.y = center.y + _kong_lift + kong.jump_y

	# E attacks; E twice quickly starts a dash along a path shown on the ground.
	if Input.is_action_just_pressed("attack") and not kong.is_stunned():
		var now := Time.get_ticks_msec() * 0.001
		if now - _last_attack_press < tuning.dash_tap_window and _dash_cd <= 0.0:
			_start_dash()
			_last_attack_press = -10.0
			return
		_last_attack_press = now
		if not kong.is_attacking():
			kong.play_attack()
			_pending_hit = 0.3 # the moment his fists (or weapon) come down

	# Explosives: the orange circle shows where one will land; F throws it.
	_aim_marker.visible = bombs > 0
	if bombs > 0:
		_aim_marker.global_position = _bomb_target() + Vector3.UP * 0.07
		var am := _aim_marker.material_override as StandardMaterial3D
		am.albedo_color.a = 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.01)
		if Input.is_action_just_pressed("throw"):
			_throw_bomb()
	_update_bombs(delta)
	_update_potions(delta)
	if _pending_hit >= 0.0:
		_pending_hit -= delta
		if _pending_hit < 0.0:
			_resolve_attack()


func _resolve_attack() -> void:
	var kp := _flat(kong.global_position)
	var to_isaac := _flat(isaac.global_position) - kp
	var dist := to_isaac.length()
	var dot := kong.facing().dot(to_isaac.normalized()) if dist > 0.01 else 1.0
	var hit := false
	var damage := 0.0
	var knock := 2.0
	match weapon:
		Weapon.EXTINGUISHER:
			_spray_fx(kong.global_position + Vector3.UP * 0.5, kong.facing())
			sfx.play("hiss", -2.0)
			if dist < tuning.extinguisher_range and dot > 0.75:
				isaac.stun(tuning.extinguisher_stun)
				damage = tuning.extinguisher_damage
				knock = 0.5
				hit = true
		Weapon.GIRDER:
			if dist < 5.0 and dot > 0.3:
				damage = tuning.girder_damage
				knock = 3.0
				hit = true
		_:
			if dist < 3.8 and dot > 0.3:
				damage = tuning.fist_damage
				hit = true
	if weapon != Weapon.FISTS:
		weapon_uses -= 1
		if weapon_uses <= 0:
			_set_weapon(Weapon.FISTS, 0)
	if not hit or isaac.is_down():
		return
	sfx.play("hit")
	_shake = 0.3
	# Hitting him stops him going for the serum.
	if isaac.state == IsaacBoss.State.TO_SERUM or isaac.state == IsaacBoss.State.INJECTING:
		isaac.set_state(IsaacBoss.State.ROAM)
		_serum_timer = tuning.serum_attempt_interval
	if isaac.take_hit(damage, kong.global_position, knock):
		_on_isaac_defeated()


func _hurt_kong(amount: int) -> void:
	if finished:
		return
	kong.play_hurt()
	sfx.play("hit", -3.0, 0.8)
	_shake = 0.4
	kong_hurt.emit(amount)


# ---------------------------------------------------------------- Isaac

func _update_isaac(delta: float) -> void:
	if isaac.is_down():
		return
	isaac.state_time += delta
	_throw_anim = maxf(_throw_anim - delta * 3.0, 0.0)
	var moving := false
	if isaac.stun_left > 0.0:
		isaac.stun_left -= delta
		isaac.animate(delta, false, 0.0)
		return
	if isaac.stagger_left > 0.0:
		isaac.stagger_left -= delta
		_confine(isaac, 0.6)
		isaac.animate(delta, false, 0.0)
		return
	var speed := tuning.isaac_speed * (1.5 if isaac.mutated else 1.0) * (1.3 if _enraged_left > 0.0 else 1.0)
	match isaac.state:
		IsaacBoss.State.INTRO:
			isaac.face(kong.global_position, delta)
			_intro_left -= delta
			if _intro_left <= 0.0:
				isaac.set_state(IsaacBoss.State.ROAM)
		IsaacBoss.State.ROAM:
			# Keep his distance: wander to points on the far side of the deck from Kong.
			_roam_retarget -= delta
			if _roam_retarget <= 0.0 or _flat(isaac.global_position).distance_to(_flat(_roam_target)) < 1.0:
				_roam_retarget = randf_range(1.5, 3.0)
				var kong_dir := _flat(kong.global_position) - _flat(center)
				var ang := atan2(kong_dir.x, kong_dir.z) + PI + randf_range(-1.0, 1.0)
				var r := randf_range(core_r + 2.0, deck_r - 2.5)
				_roam_target = center + Vector3(sin(ang), 0.0, cos(ang)) * r
			moving = _walk_to(isaac, _roam_target, speed, delta)
			isaac.face(kong.global_position, delta)
			_throw_timer -= delta
			if _throw_timer <= 0.0:
				_throw_timer = tuning.flask_interval_cyborg if isaac.mutated else tuning.flask_interval
				if _enraged_left > 0.0:
					_throw_timer *= 0.6
				_throw_flask()
				if isaac.mutated: # the cyborg throws two at once
					_throw_flask(Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0)))
			_serum_timer -= delta
			if _serum_timer <= 0.0:
				isaac.set_state(IsaacBoss.State.TO_SERUM)
				sfx.play("laugh", -2.0, 0.75)
			elif isaac.mutated:
				_charge_timer -= delta
				if _charge_timer <= 0.0:
					isaac.set_state(IsaacBoss.State.WINDUP)
		IsaacBoss.State.TO_SERUM:
			moving = _walk_to(isaac, _console_stand, speed * 1.3, delta)
			isaac.face(_console_stand, delta)
			if _flat(isaac.global_position).distance_to(_flat(_console_stand)) < 0.8:
				isaac.set_state(IsaacBoss.State.INJECTING)
		IsaacBoss.State.INJECTING:
			isaac.face(_console_pos, delta)
			serum = minf(serum + delta / tuning.serum_inject_time, 1.0)
			if serum >= 1.0:
				# Booster dose taken: he heals and goes into a rage for a while.
				serum = 0.0
				isaac.heal(tuning.booster_heal)
				_enraged_left = tuning.enrage_time
				_serum_timer = tuning.serum_attempt_interval
				sfx.play("mutate", 0.0, 1.3)
				_shake = 0.5
				isaac.set_state(IsaacBoss.State.ROAM)
		IsaacBoss.State.MUTATING:
			if isaac.state_time > 1.8:
				isaac.set_state(IsaacBoss.State.ROAM)
				sfx.play("laugh", 0.0, 0.7)
		IsaacBoss.State.WINDUP:
			# Telegraph: a red lane on the floor toward Kong, then he dashes down it.
			if isaac.state_time <= delta * 1.5:
				_charge_dir = _flat(kong.global_position) - _flat(isaac.global_position)
				_charge_dir = _charge_dir.normalized() if _charge_dir.length() > 0.1 else Vector3.FORWARD
				_charge_marker.visible = true
				_charge_hit = false
			isaac.face(isaac.global_position + _charge_dir, delta)
			_charge_marker.global_position = Vector3(isaac.global_position.x, center.y + 0.05, isaac.global_position.z) + _charge_dir * 7.0
			_charge_marker.rotation.y = atan2(_charge_dir.x, _charge_dir.z)
			var mat := _charge_marker.material_override as StandardMaterial3D
			mat.albedo_color.a = 0.25 + 0.25 * sin(isaac.state_time * 25.0)
			if isaac.state_time > 0.9:
				isaac.set_state(IsaacBoss.State.CHARGE)
		IsaacBoss.State.CHARGE:
			isaac.position += _charge_dir * speed * 3.5 * delta
			moving = true
			if not _charge_hit and kong.jump_y < 1.5 and _flat(isaac.global_position).distance_to(_flat(kong.global_position)) < 2.5:
				_charge_hit = true
				_hurt_kong(tuning.charge_damage)
			if isaac.state_time > 0.6:
				_charge_marker.visible = false
				_charge_timer = tuning.charge_interval
				isaac.set_state(IsaacBoss.State.ROAM)
	_confine(isaac, 1.3 if isaac.mutated else 0.6)
	isaac.global_position.y = center.y
	isaac.animate(delta, moving, _throw_anim)


func _walk_to(n: Node3D, target: Vector3, speed: float, delta: float) -> bool:
	var d := _flat(target) - _flat(n.global_position)
	if d.length() < 0.3:
		return false
	n.global_position += d.normalized() * minf(speed * delta, d.length())
	return true


func _on_isaac_defeated() -> void:
	finished = true
	message = "PROFESSOR ISAAC DEFEATED!  THE HEROINE IS FREE!"
	_charge_marker.visible = false
	for f in _flasks:
		(f["node"] as Node).queue_free()
		(f["marker"] as Node).queue_free()
	_flasks.clear()
	_aim_marker.visible = false
	_dash_marker.visible = false
	_dash_state = 0
	sfx.play("roar")
	boss_defeated.emit()
	_play_outro()


func _update_message() -> void:
	match isaac.state:
		IsaacBoss.State.TO_SERUM:
			message = "ISAAC IS GOING FOR A BOOSTER DOSE - STOP HIM!"
		IsaacBoss.State.INJECTING:
			message = "HE'S TAKING A BOOSTER - HIT HIM!"
		IsaacBoss.State.WINDUP:
			message = "ISAAC IS CHARGING - GET OUT OF THE RED LANE!"
		_:
			if _fight_banner_left > 0.0:
				message = "FIGHT!"
			elif _enraged_left > 0.0:
				message = "ISAAC IS ENRAGED!"
			else:
				message = ""


# ---------------------------------------------------------------- pre-fight cutscene

## Isaac taunts Kong, injects himself with the serum, mutates, and the fight starts.
## Space / Enter skips straight to the fight.
func _play_intro() -> void:
	intro_active = true
	letterbox = true
	isaac.set_state(IsaacBoss.State.INTRO)
	var to_kong := (_flat(kong.global_position) - _flat(isaac.global_position)).normalized()
	var isaac_head := isaac.global_position + Vector3.UP * 2.3
	var isaac_close := isaac.global_position + to_kong * 4.5 + Vector3.UP * 2.4
	isaac.rotation.y = atan2(-to_kong.x, -to_kong.z)
	kong.rotation.y = atan2(to_kong.x, to_kong.z) # Kong faces Isaac

	# 1. Establishing shot of the observatory.
	_cine_pos = center + Vector3(deck_r * 0.9, 10.0, deck_r * 0.9)
	_cine_look = center + Vector3.UP * 2.0
	cam.global_position = center + Vector3(deck_r * 1.2, 16.0, deck_r * 0.2)
	subtitle = "102nd FLOOR OBSERVATORY  -  EMPIRE STATE BUILDING"
	Sfx.play_at(_heroine, "help_woman_3", 6.0, 1.05, 40.0, 8.0)
	if await _wait(3.0):
		_end_intro()
		return

	# 2. Close on the professor.
	_cine_pos = isaac_close
	_cine_look = isaac_head
	if await _say("PROFESSOR ISAAC", "Well, well... the great ape made it all the way to the top.", "talk_isaac_1", 3.4):
		_end_intro()
		return

	# 3. The heroine in her cage.
	var out := (_flat(center) - _flat(_cage_pos)).normalized()
	_cine_pos = _cage_pos + out * 7.0 + Vector3.UP * 3.0
	_cine_look = _cage_pos + Vector3.UP * 1.6
	Sfx.play_at(_heroine, "help_woman_2", 6.0, 1.05, 40.0, 8.0)
	if await _say("PROFESSOR ISAAC", "You want her back? Then you'll have to defeat ME first!", "talk_isaac_2", 3.6):
		_end_intro()
		return

	# 4. He takes out the syringe.
	_cine_pos = isaac_close
	_cine_look = isaac_head
	isaac.show_syringe(true)
	if await _say("PROFESSOR ISAAC", "Behold... my greatest experiment!", "talk_isaac_3", 2.6):
		_end_intro()
		return

	# 5. The injection.
	isaac.talking = false
	subtitle = ""
	_inject_tween = create_tween()
	_inject_tween.tween_property(isaac, "inject_pose", 1.0, 0.7)
	if await _wait(1.1):
		_end_intro()
		return
	_cine_pos = isaac.global_position + to_kong * 10.0 + Vector3.UP * 4.0
	_cine_look = isaac.global_position + Vector3.UP * 2.5
	isaac.set_state(IsaacBoss.State.MUTATING)
	isaac.mutate(tuning.cyborg_hp)
	sfx.play("mutate")
	_burst(isaac.global_position + Vector3.UP * 2.0, SERUM_GREEN, 120)
	_shake = 1.0
	if await _wait(2.0):
		_end_intro()
		return

	# 6. The mutant's challenge.
	if await _say("MUTANT ISAAC", "NOW... FIGHT ME, KONG!", "talk_cyborg_1", 2.6):
		_end_intro()
		return
	_end_intro()


func _end_intro() -> void:
	if not intro_active:
		return
	isaac.talking = false
	if _inject_tween and _inject_tween.is_valid():
		_inject_tween.kill()
	isaac.inject_pose = 0.0
	isaac.show_syringe(false)
	if not isaac.mutated:
		isaac.mutate(tuning.cyborg_hp)
	isaac.set_state(IsaacBoss.State.ROAM)
	_serum_timer = tuning.serum_attempt_interval
	_charge_timer = tuning.charge_interval
	subtitle = ""
	letterbox = false
	intro_active = false
	_fight_banner_left = 1.6
	sfx.play("roar")


## Show a dialogue line with Isaac's voice. Returns true if the player skipped.
func _say(speaker: String, line: String, voice: String, seconds: float) -> bool:
	subtitle = speaker + ":  " + line
	isaac.talking = true
	sfx.play(voice, 2.0)
	var skipped: bool = await _wait(seconds)
	isaac.talking = false
	return skipped


## Wait during the cutscene. Returns true as soon as the player skips.
func _wait(seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if _skip or not is_inside_tree():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return _skip


# ---------------------------------------------------------------- victory cutscene

## Kong breaks open the cage, lifts the heroine onto his shoulder, climbs the mast to the very
## top of the Empire State Building and beats his chest while biplanes circle (a nod to the
## 1933 film). Space / E / Enter skips it.
func _play_outro() -> void:
	outro_active = true
	letterbox = true
	_skip = false
	var out := (_flat(_cage_pos) - _flat(center)).normalized() # from the middle toward the cage
	var side := out.cross(Vector3.UP)
	var cage_front := _cage_pos - out * 3.8
	cage_front.y = kong.global_position.y

	# 1. Kong walks over to the cage.
	if await _wait(1.0):
		_finish_outro()
		return
	message = ""
	_cine_pos = cage_front - out * 9.0 + side * 6.0 + Vector3.UP * 5.0
	_cine_look = _cage_pos + Vector3.UP * 1.5
	if await _walk_kong_to(cage_front, 6.0):
		_finish_outro()
		return
	kong.rotation.y = atan2(-out.x, -out.z) # face the cage

	# 2. He rips the door off.
	_cine_pos = cage_front - out * 5.0 + side * 3.0 + Vector3.UP * 2.5
	kong.play_attack()
	if await _wait(0.35):
		_finish_outro()
		return
	sfx.play("hit")
	_shake = 0.5
	var fly := create_tween()
	fly.tween_property(_cage_door, "position", _cage_door.position + Vector3(2.0, 4.0, -9.0), 0.9)
	fly.parallel().tween_property(_cage_door, "rotation_degrees", Vector3(540.0, 200.0, 90.0), 0.9)
	fly.tween_callback(_cage_door.hide)
	var walk_out := create_tween()
	walk_out.tween_property(_heroine, "position", _heroine.position + Vector3(0.0, 0.0, -1.8), 0.9)
	if await _wait(1.2):
		_finish_outro()
		return

	# 3. He lifts her onto his shoulder.
	_seat_heroine()
	subtitle = "Kong has rescued the heroine!"
	_cine_pos = kong.global_position + out * 6.0 + side * 2.5 + Vector3.UP * 3.5
	_cine_look = kong.global_position + Vector3.UP * 2.5
	if await _wait(2.2):
		_finish_outro()
		return

	# 4. He climbs the mast to the very top.
	subtitle = ""
	var dir := _flat(kong.global_position) - _flat(center)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(0.0, 0.0, 1.0)
	var climb_base := center + dir * (core_r + 1.1) # close enough for his feet to brace on the mast
	climb_base.y = kong.global_position.y
	_cine_pos = center + dir * (core_r + 14.0) + side * 4.0 + Vector3.UP * 2.0
	_cine_look = climb_base + Vector3.UP * 6.0
	if await _walk_kong_to(climb_base, 4.0):
		_finish_outro()
		return
	kong.rotation.y = atan2(dir.x, dir.z) # face the mast
	kong.set_climb_pose(true)
	_spawn_biplanes()
	var top := center + dir * (core_r + 0.6) # the mast tapers toward the top
	top.y = summit_y - 1.5
	var climb := create_tween()
	climb.tween_property(kong, "global_position", top, 3.5)
	var t := 0.0
	while t < 3.5:
		_cine_look = kong.global_position + Vector3.UP * 1.0
		kong.climb_step()
		if await _wait(0.25):
			_finish_outro()
			return
		t += 0.25

	# 5. On the summit: stands up and beats his chest, the heroine waving from his shoulder.
	_summit_point = center + dir * 0.9
	_summit_point.y = summit_y + _kong_lift
	var step_up := create_tween()
	step_up.tween_property(kong, "global_position", _summit_point, 0.6)
	if await _wait(0.6):
		_finish_outro()
		return
	kong.set_climb_pose(false)
	kong.rotation.y = atan2(-dir.x, -dir.z) # face out over the city
	kong.play_victory()
	sfx.play("roar")
	_orbit_angle = atan2(dir.x, dir.z) + 0.6
	_orbit_summit = true
	subtitle = "On top of the Empire State Building, 443 meters above New York."
	if await _wait(6.5):
		_finish_outro()
		return
	_finish_outro()


func _finish_outro() -> void:
	if _outro_done:
		return
	_outro_done = true
	outro_finished.emit()


## Lift the heroine out of the cage and sit her on Kong's left shoulder.
func _seat_heroine() -> void:
	if _heroine.sitting:
		return
	var seat := kong.get_shoulder_seat()
	_heroine.reparent(seat, false)
	var world_scale := 0.8 # a little smaller on his shoulder, so Kong looks giant
	var s := world_scale / (tuning.cell_size * 0.35)
	_heroine.scale = Vector3.ONE * s
	_heroine.position = Vector3(0.0, -0.95 * s, 0.0)
	_heroine.rotation = Vector3.ZERO
	_heroine.sitting = true


## Walk Kong to a point on the deck (scripted). Returns true if the player skipped.
func _walk_kong_to(target: Vector3, max_time: float) -> bool:
	var t := 0.0
	while t < max_time:
		if _skip or not is_inside_tree():
			return true
		var to := _flat(target) - _flat(kong.global_position)
		if to.length() < 0.6:
			break
		var dt := get_process_delta_time()
		kong.free_move(to.normalized(), tuning.kong_walk_speed * 0.8, dt)
		_confine(kong, 1.2)
		kong.global_position.y = center.y + _kong_lift
		await get_tree().process_frame
		t += dt
	kong.free_move(Vector3.ZERO, 0.0, 0.1)
	return _skip


## Three 1930s biplanes circling the summit: a tribute to the original film's finale.
func _spawn_biplanes() -> void:
	var olive := _mat(Color(0.42, 0.45, 0.3))
	var cream := _mat(Color(0.85, 0.82, 0.7))
	var dark := _mat(Color(0.1, 0.1, 0.1))
	for i in 3:
		var plane := Node3D.new()
		add_child(plane)
		_box_local(plane, Vector3(0.9, 0.9, 6.0), Vector3.ZERO, olive) # fuselage
		_box_local(plane, Vector3(9.0, 0.15, 1.4), Vector3(0.0, 1.0, -1.2), cream) # upper wing
		_box_local(plane, Vector3(8.0, 0.15, 1.3), Vector3(0.0, -0.35, -1.0), cream) # lower wing
		for x in [-3.0, 3.0]:
			_box_local(plane, Vector3(0.08, 1.35, 0.08), Vector3(x, 0.32, -1.1), dark) # struts
		_box_local(plane, Vector3(3.0, 0.12, 0.9), Vector3(0.0, 0.2, 2.7), cream) # tailplane
		_box_local(plane, Vector3(0.12, 1.2, 0.9), Vector3(0.0, 0.8, 2.7), olive) # fin
		_box_local(plane, Vector3(2.4, 0.15, 0.08), Vector3(0.0, 0.0, -3.1), dark) # propeller
		if i == 0:
			var loop := Sfx.load_loop("plane")
			if loop != null:
				var snd := AudioStreamPlayer3D.new()
				snd.stream = loop
				snd.unit_size = 20.0
				snd.pitch_scale = 1.4 # smaller, buzzier engines
				plane.add_child(snd)
				snd.play()
		_biplanes.append([plane, 30.0 + i * 9.0, summit_y + 4.0 + i * 6.0, 0.45 - i * 0.08, i * TAU / 3.0])


func _update_biplanes(delta: float) -> void:
	for b in _biplanes:
		var plane: Node3D = b[0]
		var r: float = b[1]
		var h: float = b[2]
		b[4] = float(b[4]) + float(b[3]) * delta
		var a: float = b[4]
		plane.global_position = Vector3(center.x + sin(a) * r, h + sin(a * 3.0) * 2.0, center.z + cos(a) * r)
		var fwd := Vector3(cos(a), 0.0, -sin(a)) # direction of travel around the circle
		plane.global_rotation = Vector3(0.0, atan2(-fwd.x, -fwd.z), deg_to_rad(-25.0)) # banking


# ---------------------------------------------------------------- explosives and dash

## Where a thrown explosive will land: in front of Kong, kept on the deck.
func _bomb_target() -> Vector3:
	var p := _flat(kong.global_position) + kong.facing() * tuning.bomb_throw_distance
	var off := p - _flat(center)
	var d := off.length()
	var max_r := deck_r - 1.5
	if d > max_r:
		p = _flat(center) + off / d * max_r
	return Vector3(p.x, center.y, p.z)


func _throw_bomb() -> void:
	bombs -= 1
	kong.play_attack()
	var node := Node3D.new()
	add_child(node)
	_weapon_mesh(Weapon.EXPLOSIVES, node)
	node.scale = Vector3.ONE * 0.8
	var from := kong.global_position + Vector3.UP * 2.0
	node.global_position = from
	var to := _bomb_target()
	var marker := _flat_marker(Vector2(tuning.bomb_radius * 2.0, tuning.bomb_radius * 2.0), Color(1.0, 0.3, 0.05, 0.45), true)
	marker.global_position = to + Vector3.UP * 0.06
	_bombs_in_air.append({"node": node, "marker": marker, "from": from, "to": to, "t": 0.0})
	sfx.play("whoosh", -4.0, 0.8)


func _update_bombs(delta: float) -> void:
	for b in _bombs_in_air.duplicate():
		var node: Node3D = b["node"]
		var marker: MeshInstance3D = b["marker"]
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		b["t"] = float(b["t"]) + delta / 0.8
		var t: float = minf(b["t"], 1.0)
		node.global_position = from.lerp(to, t) + Vector3.UP * sin(PI * t) * 5.0
		node.rotation.x += delta * 10.0
		if t >= 1.0:
			_bombs_in_air.erase(b)
			node.queue_free()
			marker.queue_free()
			_explode(to)


func _explode(at: Vector3) -> void:
	_sound_at(at, "boom")
	_shake = 0.6
	_burst(at + Vector3.UP * 0.5, Color(1.0, 0.55, 0.1), 140)
	_burst(at + Vector3.UP * 1.0, Color(0.3, 0.28, 0.25), 60)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.6, 0.2)
	flash.light_energy = 8.0
	flash.omni_range = 14.0
	add_child(flash)
	flash.global_position = at + Vector3.UP * 2.0
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.5)
	tw.tween_callback(flash.queue_free)
	if not isaac.is_down() and _flat(isaac.global_position).distance_to(_flat(at)) < tuning.bomb_radius + 1.0:
		_interrupt_isaac()
		isaac.stun(0.6)
		if isaac.take_hit(tuning.bomb_damage, at, 3.5):
			_on_isaac_defeated()


## Double-tap E: show the dash path on the ground, then charge along it.
func _start_dash() -> void:
	_pending_hit = -1.0
	_dash_state = 1
	_dash_t = 0.0
	_dash_from = kong.global_position
	var end := _flat(kong.global_position) + kong.facing() * tuning.dash_length
	var off := end - _flat(center)
	var d := off.length()
	var max_r := deck_r - 2.2
	if d > max_r:
		end = _flat(center) + off / d * max_r
	_dash_to = Vector3(end.x, kong.global_position.y, end.z)
	var path := _flat(_dash_to) - _flat(_dash_from)
	var length := maxf(path.length(), 0.5)
	var plane := _dash_marker.mesh as PlaneMesh
	plane.size = Vector2(2.2, length)
	_dash_marker.global_position = (_flat(_dash_from) + _flat(_dash_to)) * 0.5 + Vector3.UP * (center.y + 0.07)
	_dash_marker.rotation.y = atan2(path.x, path.z)
	_dash_marker.visible = true


func _update_dash(delta: float) -> void:
	_dash_t += delta
	var mat := _dash_marker.material_override as StandardMaterial3D
	if _dash_state == 1:
		mat.albedo_color.a = 0.3 + 0.3 * sin(_dash_t * 40.0)
		if _dash_t >= 0.3: # brief telegraph, then go
			_dash_state = 2
			_dash_t = 0.0
			sfx.play("whoosh")
			kong.play_attack()
	elif _dash_state == 2:
		var t := clampf(_dash_t / 0.22, 0.0, 1.0)
		var p := _dash_from.lerp(_dash_to, t)
		kong.global_position = Vector3(p.x, kong.global_position.y, p.z)
		_confine(kong, 1.2)
		if t >= 1.0:
			_dash_state = 0
			_dash_marker.visible = false
			_dash_cd = tuning.dash_cooldown
			_shake = 0.3
			if not isaac.is_down() and _flat(isaac.global_position).distance_to(_flat(kong.global_position)) < tuning.dash_hit_radius:
				sfx.play("hit")
				_interrupt_isaac()
				if isaac.take_hit(tuning.dash_damage, _dash_from, 4.0):
					_on_isaac_defeated()


## Any hit stops him taking a booster dose.
func _interrupt_isaac() -> void:
	if isaac.state == IsaacBoss.State.TO_SERUM or isaac.state == IsaacBoss.State.INJECTING:
		isaac.set_state(IsaacBoss.State.ROAM)
		_serum_timer = tuning.serum_attempt_interval


# ---------------------------------------------------------------- health potions

## Every so often a glowing potion appears somewhere on the deck; walking into it heals Kong.
func _update_potions(delta: float) -> void:
	_potion_timer -= delta
	if _potion_timer <= 0.0:
		_potion_timer = randf_range(tuning.potion_interval * 0.7, tuning.potion_interval * 1.3)
		if _potions.size() < tuning.max_potions:
			_spawn_potion()
	var t := Time.get_ticks_msec() * 0.001
	for p in _potions.duplicate():
		var node: Node3D = p["node"]
		var pos: Vector3 = p["pos"]
		p["life"] = float(p["life"]) - delta
		node.rotation.y += delta * 2.0
		node.global_position.y = pos.y + 0.9 + 0.2 * sin(t * 3.0)
		node.visible = float(p["life"]) > 3.0 or fmod(t, 0.3) < 0.18 # blinks before it vanishes
		if _flat(kong.global_position).distance_to(_flat(pos)) < 2.0:
			_potions.erase(p)
			node.queue_free()
			sfx.play("rescue", 0.0, 1.3)
			_burst(pos + Vector3.UP * 1.0, Color(1.0, 0.3, 0.45), 40)
			kong_healed.emit(tuning.potion_heal)
		elif float(p["life"]) <= 0.0:
			_potions.erase(p)
			node.queue_free()


func _spawn_potion() -> void:
	# A random free spot on the deck ring, away from Kong so he has to go and get it.
	var pos := center
	for _attempt in 10:
		var a := randf() * TAU
		var r := randf_range(core_r + 2.5, deck_r - 3.0)
		pos = center + Vector3(sin(a), 0.0, cos(a)) * r
		if _flat(pos).distance_to(_flat(kong.global_position)) > 6.0:
			break
	var node := Node3D.new()
	add_child(node)
	node.global_position = pos + Vector3.UP * 0.9
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.25, 0.4)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.2, 0.35)
	glass.emission_energy_multiplier = 2.5
	glass.roughness = 0.1
	var bottle := MeshInstance3D.new()
	var body := SphereMesh.new()
	body.radius = 0.4
	body.height = 0.8
	bottle.mesh = body
	bottle.material_override = glass
	node.add_child(bottle)
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.12
	nm.bottom_radius = 0.15
	nm.height = 0.35
	neck.mesh = nm
	neck.material_override = glass
	neck.position.y = 0.5
	node.add_child(neck)
	var cork := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.13
	cm.bottom_radius = 0.11
	cm.height = 0.15
	cork.mesh = cm
	cork.material_override = _mat(Color(0.55, 0.38, 0.2))
	cork.position.y = 0.73
	node.add_child(cork)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.05
	ring.mesh = torus
	ring.material_override = _glow(Color(1.0, 0.3, 0.45), 2.0)
	ring.position.y = -0.8
	node.add_child(ring)
	var label := Label3D.new()
	label.text = "HEALTH +%d" % tuning.potion_heal
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.01
	label.modulate = Color(1.0, 0.5, 0.6)
	label.position.y = 1.4
	node.add_child(label)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.3, 0.45)
	light.light_energy = 1.5
	light.omni_range = 4.0
	node.add_child(light)
	_potions.append({"node": node, "pos": pos, "life": tuning.potion_lifetime})
	sfx.play("pickup", -6.0, 0.7)


# ---------------------------------------------------------------- flasks

## Lob a serum flask at Kong. A red circle marks where it will land.
func _throw_flask(offset: Vector3 = Vector3.ZERO) -> void:
	var target := _flat(kong.global_position) + offset
	target.y = center.y
	var from := isaac.global_position + Vector3.UP * (3.6 if isaac.mutated else 2.2)
	var node := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.16
	cyl.height = 0.4
	node.mesh = cyl
	node.material_override = _glow(SERUM_GREEN, 3.0)
	add_child(node)
	node.global_position = from
	var r := tuning.flask_radius
	var marker := _flat_marker(Vector2(r * 2.0, r * 2.0), Color(1.0, 0.15, 0.1, 0.35), true)
	marker.global_position = target + Vector3.UP * 0.06
	_flasks.append({"node": node, "marker": marker, "from": from, "to": target, "t": 0.0,
		"dur": 0.8 if isaac.mutated else 1.0})
	_throw_anim = 1.0


func _update_flasks(delta: float) -> void:
	for f in _flasks.duplicate():
		var node: MeshInstance3D = f["node"]
		var marker: MeshInstance3D = f["marker"]
		var from: Vector3 = f["from"]
		var to: Vector3 = f["to"]
		f["t"] = float(f["t"]) + delta / float(f["dur"])
		var t: float = minf(f["t"], 1.0)
		node.global_position = from.lerp(to, t) + Vector3.UP * sin(PI * t) * 4.0
		node.rotation.x += delta * 12.0
		var mat := marker.material_override as StandardMaterial3D
		mat.albedo_color.a = 0.2 + 0.35 * t
		if t >= 1.0:
			_flasks.erase(f)
			node.queue_free()
			marker.queue_free()
			_sound_at(to, "shatter")
			_burst(to + Vector3.UP * 0.3, SERUM_GREEN, 50)
			if kong.jump_y < 1.5 and _flat(kong.global_position).distance_to(_flat(to)) < tuning.flask_radius + 0.6:
				_hurt_kong(tuning.flask_damage)


# ---------------------------------------------------------------- weapons

func _spawn_pickup(type: Weapon, pos: Vector3) -> void:
	var node := Node3D.new()
	add_child(node)
	node.global_position = pos + Vector3.UP * 0.8
	_weapon_mesh(type, node)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.05
	ring.mesh = torus
	ring.material_override = _glow(Color(1.0, 0.85, 0.3), 2.0)
	ring.position = Vector3(0.0, -0.7, 0.0)
	node.add_child(ring)
	var label := Label3D.new()
	label.text = str(WEAPON_NAMES[type]).to_upper()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.outline_size = 10
	label.pixel_size = 0.01
	label.position = Vector3(0.0, 1.0, 0.0)
	node.add_child(label)
	_pickups.append({"node": node, "type": type, "pos": pos, "respawn": 0.0})


func _update_pickups(delta: float) -> void:
	for p in _pickups:
		var node: Node3D = p["node"]
		var pos: Vector3 = p["pos"]
		var type: Weapon = p["type"]
		if node.visible:
			node.rotation.y += delta * 1.5
			node.global_position.y = pos.y + 0.8 + 0.15 * sin(Time.get_ticks_msec() * 0.004)
			if not finished and _flat(kong.global_position).distance_to(_flat(pos)) < 2.0:
				if type == Weapon.EXPLOSIVES:
					if bombs >= tuning.max_bombs:
						continue # can't carry more
					bombs = mini(bombs + tuning.bombs_per_pickup, tuning.max_bombs)
				else:
					var uses: int = tuning.girder_uses if type == Weapon.GIRDER else tuning.extinguisher_uses
					_set_weapon(type, uses)
				node.visible = false
				p["respawn"] = tuning.weapon_respawn_time
				sfx.play("pickup")
		else:
			p["respawn"] = float(p["respawn"]) - delta
			if float(p["respawn"]) <= 0.0:
				node.visible = true


func _set_weapon(type: Weapon, uses: int) -> void:
	weapon = type
	weapon_uses = uses
	for c in _held.get_children():
		c.queue_free()
	if type != Weapon.FISTS:
		var holder := Node3D.new()
		holder.position = Vector3(0.9, 0.6, -0.5) * (tuning.cell_size * 0.35)
		holder.rotation_degrees = Vector3(-30.0, 0.0, 20.0)
		_held.add_child(holder)
		_weapon_mesh(type, holder)


func _weapon_mesh(type: Weapon, parent: Node3D) -> void:
	if type == Weapon.EXPLOSIVES:
		# A bundle of red dynamite sticks with a fuse.
		var red := _mat(Color(0.8, 0.1, 0.06))
		for i in 3:
			var stick := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.13
			cyl.bottom_radius = 0.13
			cyl.height = 0.9
			stick.mesh = cyl
			stick.material_override = red
			stick.position = Vector3((i - 1) * 0.27, 0.0, 0.0)
			parent.add_child(stick)
		var band := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.85, 0.12, 0.3)
		band.mesh = bb
		band.material_override = _mat(Color(0.15, 0.12, 0.1))
		parent.add_child(band)
		var fuse := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.04, 0.35, 0.04)
		fuse.mesh = fb
		fuse.material_override = _glow(Color(1.0, 0.7, 0.2), 3.0)
		fuse.position = Vector3(0.0, 0.6, 0.0)
		parent.add_child(fuse)
		return
	if type == Weapon.GIRDER:
		var steel := _mat(Color(0.75, 0.3, 0.15))
		for y in [-0.2, 0.2]:
			var flange := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.45, 0.06, 2.8)
			flange.mesh = b
			flange.material_override = steel
			flange.position.y = y
			parent.add_child(flange)
		var web := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(0.06, 0.4, 2.8)
		web.mesh = wb
		web.material_override = steel
		parent.add_child(web)
	else:
		var red := _mat(Color(0.85, 0.08, 0.05))
		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.22
		cyl.bottom_radius = 0.22
		cyl.height = 1.0
		body.mesh = cyl
		body.material_override = red
		parent.add_child(body)
		var head := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.12, 0.2, 0.35)
		head.mesh = hb
		head.material_override = _mat(Color(0.1, 0.1, 0.1))
		head.position = Vector3(0.0, 0.6, -0.1)
		parent.add_child(head)


func _spray_fx(origin: Vector3, dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.25
	dot.height = 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.95, 0.97, 1.0, 0.55)
	dot.material = m
	p.mesh = dot
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 90
	p.lifetime = 0.6
	p.direction = dir
	p.spread = 18.0
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 18.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 2.0
	p.local_coords = false
	add_child(p)
	p.global_position = origin
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _burst(pos: Vector3, color: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.12
	dot.height = 0.24
	dot.material = _glow(color, 2.0)
	p.mesh = dot
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- camera, heroine

func _update_camera(delta: float) -> void:
	var k := kong.global_position
	var out := _flat(k) - _flat(center)
	if out.length() < 0.1:
		out = Vector3(0.0, 0.0, 1.0)
	out = out.normalized()
	var desired: Vector3
	var look: Vector3
	if _orbit_summit:
		# Final shot: slowly circling Kong on the summit, looking up past him at the antenna.
		_orbit_angle += delta * 0.25
		_cine_pos = _summit_point + Vector3(sin(_orbit_angle), 0.0, cos(_orbit_angle)) * 15.0 + Vector3.UP * -2.0
		_cine_look = kong.global_position + Vector3.UP * 2.0
	if intro_active or outro_active:
		cam.global_position = cam.global_position.lerp(_cine_pos, 1.0 - exp(-2.5 * delta))
		cam.look_at(_cine_look, Vector3.UP)
		if _shake > 0.0:
			_shake -= delta
			var s0 := clampf(_shake, 0.0, 0.4)
			cam.global_position += Vector3(randf_range(-s0, s0), randf_range(-s0, s0), 0.0)
		return
	if finished:
		# Victory: slowly circle Kong beating his chest.
		var a := _victory_time * 0.4
		desired = k + Vector3(sin(a), 0.0, cos(a)) * 9.0 + Vector3.UP * 3.0
		look = k + Vector3.UP * 1.0
	else:
		desired = k + out * tuning.boss_camera_distance + Vector3.UP * tuning.boss_camera_height
		look = k.lerp(isaac.global_position, 0.35) + Vector3.UP * 1.2
	cam.global_position = cam.global_position.lerp(desired, 1.0 - exp(-5.0 * delta))
	cam.look_at(look, Vector3.UP)
	if _shake > 0.0:
		_shake -= delta
		var s := clampf(_shake, 0.0, 0.4)
		cam.global_position += Vector3(randf_range(-s, s), randf_range(-s, s), 0.0)


func _update_heroine(delta: float) -> void:
	_heroine.freed = finished
	_heroine.animate(delta)
	_cry_timer -= delta
	if _cry_timer <= 0.0 and not finished:
		_cry_timer = randf_range(4.0, 7.0)
		Sfx.play_at(_heroine, "help_woman_%d" % randi_range(1, 3), 6.0, randf_range(1.0, 1.08), 40.0, 8.0)


# ---------------------------------------------------------------- building the deck

func _build_deck() -> void:
	# Floor: terrazzo with a darker border ring and brass inlay.
	_disc(deck_r, 0.6, center - Vector3(0.0, 0.3, 0.0), _mat(TERRAZZO.darkened(0.25)))
	_disc(deck_r - 1.0, 0.02, center + Vector3(0.0, 0.005, 0.0), _mat(BRASS))
	_disc(deck_r - 1.2, 0.02, center + Vector3(0.0, 0.01, 0.0), _mat(TERRAZZO))
	# Underside tapering into the mast, so the deck sits on the building.
	var under := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = deck_r
	cone.bottom_radius = core_r + 0.5
	cone.height = 4.0
	cone.radial_segments = 32
	under.mesh = cone
	under.material_override = _mat(Color(0.72, 0.68, 0.6))
	add_child(under)
	under.global_position = center - Vector3(0.0, 2.6, 0.0)

	# Ring of floor-to-ceiling windows: stone parapet, glass, metal mullions, header.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.6, 0.8, 0.9, 0.12)
	glass.metallic = 0.3
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frame := _mat(Color(0.3, 0.3, 0.32))
	var stone := _mat(Color(0.75, 0.71, 0.63))
	var n := int(deck_r * 1.8)
	var wall_h := tuning.observatory_wall_height
	var seg := TAU * deck_r / n + 0.05
	for i in n:
		var a := TAU * i / n
		var dir := Vector3(sin(a), 0.0, cos(a))
		var at := center + dir * (deck_r - 0.2)
		# Tall walls: stone parapet, two storeys of glass split by a transom, stone header,
		# and a ring of ceiling around the edge (the middle stays open for the camera).
		_box_at(Vector3(seg, 1.2, 0.4), at + Vector3.UP * 0.6, a, stone)
		var pane := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(seg, wall_h - 1.2)
		pane.mesh = q
		pane.material_override = glass
		add_child(pane)
		pane.global_position = at + Vector3.UP * (1.2 + (wall_h - 1.2) * 0.5)
		pane.rotation.y = a
		var edge := center + Vector3(sin(a + PI / n), 0.0, cos(a + PI / n)) * (deck_r - 0.2)
		_box_at(Vector3(0.18, wall_h, 0.3), edge + Vector3.UP * wall_h * 0.5, a, frame) # mullion
		_box_at(Vector3(seg, 0.18, 0.3), at + Vector3.UP * (wall_h * 0.55), a, frame) # transom
		_box_at(Vector3(seg, 0.6, 0.5), at + Vector3.UP * (wall_h + 0.3), a, stone) # header
		_box_at(Vector3(seg, 0.35, 3.2), center + dir * (deck_r - 1.7) + Vector3.UP * (wall_h + 0.4), a, stone) # ceiling ring
	# Brass handrail.
	var rail := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = deck_r - 0.85
	torus.outer_radius = deck_r - 0.7
	torus.rings = 64
	rail.mesh = torus
	var brass := _mat(BRASS)
	brass.metallic = 0.8
	brass.roughness = 0.3
	rail.material_override = brass
	add_child(rail)
	rail.global_position = center + Vector3.UP * 1.1
	# Art Deco brass elevator doors on the core.
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		_box_at(Vector3(2.2, 5.0, 0.15), center + dir * (core_r + 0.08) + Vector3.UP * 2.5, a, brass)
		_box_at(Vector3(2.6, 0.5, 0.25), center + dir * (core_r + 0.1) + Vector3.UP * 5.3, a, _glow(BRASS, 0.8)) # lit lintel
	_colliders.append([_flat(center), core_r + 0.3])
	# Coin-operated tower viewers by the windows.
	for deg in [20.0, 75.0, 160.0, 200.0, 250.0, 290.0]:
		var a: float = deg_to_rad(deg)
		var p := center + Vector3(sin(a), 0.0, cos(a)) * (deck_r - 1.8)
		_viewer(p, a)
		_colliders.append([_flat(p), 0.6])
	# Warm ceiling lights around the deck.
	for i in 6:
		var a := TAU * i / 6.0
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.85, 0.6)
		light.light_energy = 1.5
		light.omni_range = deck_r
		add_child(light)
		light.global_position = center + Vector3(sin(a), 0.0, cos(a)) * (deck_r * 0.7) + Vector3.UP * (tuning.observatory_wall_height - 0.5)


func _viewer(pos: Vector3, yaw: float) -> void:
	var metal := _mat(Color(0.25, 0.45, 0.35))
	metal.metallic = 0.6
	_box_at(Vector3(0.25, 1.2, 0.25), pos + Vector3.UP * 0.6, yaw, metal)
	_box_at(Vector3(0.6, 0.45, 0.5), pos + Vector3.UP * 1.4, yaw, metal)
	_box_at(Vector3(0.5, 0.15, 0.3), pos + Vector3.UP * 1.45 + Vector3(sin(yaw), 0.0, cos(yaw)) * 0.35, yaw, _mat(Color(0.05, 0.05, 0.05)))


func _build_cage(pos: Vector3) -> void:
	var cage := Node3D.new()
	add_child(cage)
	cage.global_position = pos
	_colliders.append([_flat(pos), 2.3])
	var iron := _mat(Color(0.2, 0.2, 0.22))
	iron.metallic = 0.7
	iron.roughness = 0.4
	var s := 3.2
	var h := 3.4
	_box_local(cage, Vector3(s, 0.2, s), Vector3(0.0, 0.1, 0.0), iron)
	_box_local(cage, Vector3(s, 0.2, s), Vector3(0.0, h, 0.0), iron)
	# Bars on three sides; the side facing the middle of the deck (-Z) is the door.
	for side in [0, 1, 3]:
		var a: float = side * PI / 2.0
		for i in 7:
			var along := (i - 3) * (s / 7.0)
			var p := Vector3(sin(a), 0.0, cos(a)) * (s * 0.5) + Vector3(cos(a), 0.0, -sin(a)) * along
			_bar(cage, p + Vector3.UP * h * 0.5, h, iron)
	_cage_door = Node3D.new()
	_cage_door.position = Vector3(-s * 0.5, 0.0, -s * 0.5) # hinge at one corner
	cage.add_child(_cage_door)
	for i in 7:
		_bar(_cage_door, Vector3((i + 0.5) * (s / 7.0), h * 0.5, 0.0), h, iron)
	_box_local(_cage_door, Vector3(0.3, 0.35, 0.15), Vector3(s - 0.3, h * 0.5, -0.1), _glow(BRASS, 0.5)) # padlock
	_heroine = Heroine.new()
	_heroine.scale = Vector3.ONE * 1.15 # a touch larger than life so she reads next to Kong
	cage.add_child(_heroine)
	_heroine.build() # faces -Z: toward the middle of the deck and the cage door


func _bar(parent: Node3D, pos: Vector3, h: float, mat: Material) -> void:
	var bar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.05
	cyl.height = h
	bar.mesh = cyl
	bar.material_override = mat
	bar.position = pos
	parent.add_child(bar)


func _build_console(pos: Vector3) -> void:
	var lab := Node3D.new()
	add_child(lab)
	lab.global_position = pos
	_colliders.append([_flat(pos), 1.7])
	var steel := _mat(Color(0.55, 0.58, 0.6))
	steel.metallic = 0.7
	_box_local(lab, Vector3(2.6, 1.1, 1.1), Vector3(0.0, 0.55, 0.0), steel)
	var screen := _box_local(lab, Vector3(1.6, 0.9, 0.08), Vector3(0.0, 1.6, -0.3), _glow(Color(0.2, 0.9, 0.4), 1.2))
	screen.rotation_degrees.x = -15.0
	_vial_mat = _glow(SERUM_GREEN, 1.0)
	var vial := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.2
	cyl.height = 1.2
	vial.mesh = cyl
	vial.material_override = _vial_mat
	vial.position = Vector3(1.0, 1.7, 0.1)
	lab.add_child(vial)
	_box_local(lab, Vector3(0.5, 0.15, 0.5), Vector3(1.0, 2.35, 0.1), steel) # vial cap
	var light := OmniLight3D.new()
	light.light_color = SERUM_GREEN
	light.light_energy = 2.0
	light.omni_range = 6.0
	light.position = Vector3(0.0, 2.0, 0.6)
	lab.add_child(light)
	var label := Label3D.new()
	label.text = "SERUM"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.01
	label.modulate = SERUM_GREEN
	label.position = Vector3(0.0, 2.9, 0.0)
	lab.add_child(label)


# ---------------------------------------------------------------- helpers

## Keep a character on the deck ring and out of the core, cage, console and viewers.
func _confine(n: Node3D, radius: float) -> void:
	var c := _flat(center)
	var flat := _flat(n.global_position) - c
	var d := flat.length()
	if d < 0.001:
		flat = Vector3(0.0, 0.0, 1.0)
		d = 1.0
	var min_r := core_r + 0.3 + radius
	var max_r := deck_r - 1.0 - radius
	if d < min_r:
		flat = flat / d * min_r
	elif d > max_r:
		flat = flat / d * max_r
	var p := c + flat
	for col in _colliders:
		var cp: Vector3 = col[0]
		var cr: float = col[1]
		if cp.is_equal_approx(c):
			continue # the core is handled above
		var off := p - cp
		var dist := off.length()
		if dist < cr + radius and dist > 0.001:
			p += off / dist * (cr + radius - dist)
	n.global_position = Vector3(p.x, n.global_position.y, p.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _sound_at(pos: Vector3, sound_name: String) -> void:
	var spot := Node3D.new()
	add_child(spot)
	spot.global_position = pos
	Sfx.play_at(spot, sound_name, 0.0, randf_range(0.9, 1.1), 30.0)
	get_tree().create_timer(2.5).timeout.connect(spot.queue_free)


func _flat_marker(size: Vector2, color: Color, round_shape: bool = false) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	var mi := MeshInstance3D.new()
	if round_shape:
		var disc := CylinderMesh.new()
		disc.top_radius = size.x * 0.5
		disc.bottom_radius = size.x * 0.5
		disc.height = 0.02
		mi.mesh = disc
	else:
		var plane := PlaneMesh.new()
		plane.size = size
		mi.mesh = plane
	mi.material_override = m
	add_child(mi)
	return mi


func _disc(r: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = h
	cyl.radial_segments = 48
	mi.mesh = cyl
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos


func _box_at(size: Vector3, pos: Vector3, yaw: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	add_child(mi)
	mi.global_position = pos
	mi.rotation.y = yaw
	return mi


func _box_local(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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
