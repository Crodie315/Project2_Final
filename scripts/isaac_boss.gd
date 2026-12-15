class_name IsaacBoss
extends Node3D
## Rooftop boss: Professor Isaac, built from simple shapes as the classic professor:
## white lab coat with pens in the pocket, tweed vest, red bow tie, round glasses,
## bald head with wild white hair, bushy eyebrows and a mustache, clipboard in hand.
## After the serum he becomes MUTANT ISAAC: the same head, glasses and bow tie on a hulking
## body with glowing green veins, a mechanical arm and a serum tank on his back.
## The arena (boss_arena.gd) drives him:
##   INTRO     cutscene: taunts Kong, injects himself, mutates
##   ROAM      keeps away from Kong and throws serum flasks
##   TO_SERUM  runs to his console for a booster dose
##   INJECTING stands at the console while the booster bar fills; hitting him stops it
##   WINDUP / CHARGE  a telegraphed dash at Kong
##   DOWN      defeated

enum State { INTRO, ROAM, TO_SERUM, INJECTING, MUTATING, WINDUP, CHARGE, DOWN }

const COAT := Color(0.95, 0.95, 0.93)
const TWEED := Color(0.42, 0.33, 0.24)
const TROUSERS := Color(0.3, 0.28, 0.27)
const SKIN := Color(0.9, 0.72, 0.6)
const HAIR := Color(0.95, 0.95, 0.97)
const BOW_TIE := Color(0.8, 0.08, 0.08)
const METAL := Color(0.45, 0.47, 0.52)
const SERUM_GREEN := Color(0.3, 1.0, 0.35)
const MUTANT_SKIN := Color(0.55, 0.68, 0.5)

var state := State.INTRO
var hp := 100.0
var max_hp := 100.0
var mutated := false
var talking := false ## head bobs and hands gesture while he speaks (cutscene)
var stun_left := 0.0
var stagger_left := 0.0
var state_time := 0.0
var inject_pose := 0.0 ## 0..1: right arm brings the syringe to his neck

var _model: Node3D
var _human: Node3D
var _mutant: Node3D
var _tint_mats: Array = [] ## [material, base colour] pairs, flashed when hit
var _flash_left := 0.0
var _arms := {} ## "human"/"mutant" -> [left pivot, right pivot]
var _heads := {} ## "human"/"mutant" -> head node
var _syringe: Node3D
var _walk_phase := 0.0
var _time := 0.0


func setup(p_hp: float) -> void:
	hp = p_hp
	max_hp = p_hp
	_model = Node3D.new()
	_model.scale = Vector3.ONE * 1.25 # a little larger than life so he reads next to Kong
	add_child(_model)
	_build_human()
	_build_mutant()
	_mutant.visible = false

	var label := Label3D.new()
	label.name = "NameTag"
	label.text = "PROF. ISAAC"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 12
	label.pixel_size = 0.01
	label.modulate = Color(0.6, 1.0, 0.6)
	label.position = Vector3(0.0, 2.9, 0.0)
	add_child(label)


func set_state(s: State) -> void:
	state = s
	state_time = 0.0


func is_down() -> bool:
	return state == State.DOWN


func hp_fraction() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func show_syringe(on: bool) -> void:
	_syringe.visible = on


## Returns true if this hit defeated him.
func take_hit(amount: float, from: Vector3, knockback: float) -> bool:
	if state == State.DOWN or state == State.MUTATING or state == State.INTRO:
		return false
	hp -= amount
	_flash_left = 0.2
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		position += away.normalized() * knockback
	stagger_left = 0.45
	if hp <= 0.0:
		hp = 0.0
		set_state(State.DOWN)
		var tween := create_tween()
		tween.tween_property(_model, "rotation_degrees:x", -88.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		var tag := get_node("NameTag") as Label3D
		tag.text = "DEFEATED"
		return true
	return false


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)


func stun(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)


## Swap to the mutant body. new_hp is the mutant's health.
func mutate(new_hp: float) -> void:
	mutated = true
	max_hp = new_hp
	hp = new_hp
	inject_pose = 0.0
	_syringe.visible = false
	_human.visible = false
	_mutant.visible = true
	_model.scale = Vector3.ONE * 0.8
	var tween := create_tween()
	tween.tween_property(_model, "scale", Vector3.ONE * 1.9, 1.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var tag := get_node("NameTag") as Label3D
	tag.text = "MUTANT ISAAC"
	tag.modulate = Color(1.0, 0.3, 0.25)
	tag.position.y = 4.8


func face(point: Vector3, delta: float) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * delta))


## Animate walking / throwing / injecting / talking. Called by the arena every frame.
func animate(delta: float, moving: bool, throwing: float) -> void:
	_time += delta
	if state == State.DOWN:
		return
	if moving:
		_walk_phase += delta * 10.0
	var form := "mutant" if mutated else "human"
	var arm_l: Node3D = _arms[form][0]
	var arm_r: Node3D = _arms[form][1]
	var head: Node3D = _heads[form]
	var swing := sin(_walk_phase) * (35.0 if moving else 0.0)
	arm_l.rotation_degrees = Vector3(swing, 0.0, 0.0)
	arm_r.rotation_degrees = Vector3(-swing - 150.0 * throwing, 0.0, 0.0) # throwing arm comes over the top
	head.rotation_degrees = Vector3.ZERO
	if talking:
		# Lecturing: wagging a finger, head bobbing.
		arm_r.rotation_degrees = Vector3(-110.0 + 15.0 * sin(_time * 9.0), 0.0, -15.0)
		head.rotation_degrees = Vector3(8.0 * sin(_time * 7.0), 0.0, 4.0 * sin(_time * 3.0))
	if state == State.INJECTING or inject_pose > 0.0:
		var k := 1.0 if state == State.INJECTING else inject_pose
		arm_r.rotation_degrees = Vector3(lerpf(0.0, -125.0, k), 0.0, lerpf(0.0, 45.0, k)) # to the neck
		arm_l.rotation_degrees = Vector3(lerpf(0.0, -40.0, k), 0.0, 0.0)
		head.rotation_degrees.z = -18.0 * k
	var tint := Color(0, 0, 0, 0)
	if stun_left > 0.0:
		tint = Color(0.8, 0.9, 1.0)
		_model.position = Vector3(randf_range(-0.05, 0.05), 0.0, 0.0)
	else:
		_model.position = Vector3.ZERO
	if _flash_left > 0.0:
		_flash_left -= delta
		tint = Color(1.0, 0.3, 0.3)
	for pair in _tint_mats:
		pair[0].albedo_color = pair[1] if tint.a == 0.0 else tint


# ---------------------------------------------------------------- the professor

func _build_human() -> void:
	_human = Node3D.new()
	_model.add_child(_human)
	var coat := _mat(COAT, true)
	var lapel := _mat(Color(0.85, 0.85, 0.83))
	var tweed := _mat(TWEED)
	var trousers := _mat(TROUSERS)
	var skin := _mat(SKIN)
	var black := _mat(Color(0.06, 0.06, 0.06))

	for x in [-0.12, 0.12]:
		_part(_box(Vector3(0.14, 0.1, 0.3)), black, _human, Vector3(x, 0.05, -0.05)) # shoes
		_part(_capsule(0.09, 0.85), trousers, _human, Vector3(x, 0.5, 0.0)) # legs
	# Long lab coat: body plus a flared skirt down to the knees.
	var body := _part(_capsule(0.25, 0.78), coat, _human, Vector3(0.0, 1.25, 0.0))
	body.scale = Vector3(1.15, 1.0, 0.85)
	var skirt := _part(_cylinder(0.27, 0.36, 0.65), coat, _human, Vector3(0.0, 0.72, 0.0))
	skirt.scale = Vector3(1.0, 1.0, 0.85)
	# Tweed vest, shirt and red bow tie showing between the lapels.
	_part(_box(Vector3(0.26, 0.42, 0.04)), tweed, _human, Vector3(0.0, 1.27, -0.2))
	_part(_box(Vector3(0.16, 0.08, 0.04)), _mat(Color(1, 1, 1)), _human, Vector3(0.0, 1.52, -0.2))
	_bow_tie(_human, Vector3(0.0, 1.5, -0.235))
	for x in [-1.0, 1.0]:
		var l := _part(_box(Vector3(0.1, 0.45, 0.03)), lapel, _human, Vector3(x * 0.13, 1.33, -0.215))
		l.rotation_degrees.z = x * 18.0
	# Breast pocket with pens.
	_part(_box(Vector3(0.12, 0.1, 0.02)), lapel, _human, Vector3(0.16, 1.3, -0.225))
	_part(_cylinder(0.012, 0.012, 0.14), _mat(Color(0.1, 0.2, 0.8)), _human, Vector3(0.13, 1.36, -0.23))
	_part(_cylinder(0.012, 0.012, 0.14), _mat(Color(0.8, 0.1, 0.1)), _human, Vector3(0.17, 1.37, -0.23))

	var head := _professor_head(_human, Vector3(0.0, 1.8, 0.0), false)
	_heads["human"] = head
	var arm_l := _arm(_human, Vector3(-0.34, 1.5, 0.0), coat, skin, 0.075, 0.7)
	var arm_r := _arm(_human, Vector3(0.34, 1.5, 0.0), coat, skin, 0.075, 0.7)
	_arms["human"] = [arm_l, arm_r]
	# Clipboard in his left hand.
	var board := _part(_box(Vector3(0.22, 0.3, 0.02)), _mat(Color(0.55, 0.38, 0.2)), arm_l, Vector3(0.0, -0.78, -0.08))
	board.rotation_degrees.x = 70.0
	_part(_box(Vector3(0.18, 0.24, 0.005)), _mat(Color(1, 1, 1)), board, Vector3(0.0, -0.01, -0.012))
	# The serum syringe in his right hand (shown in the cutscene).
	_syringe = Node3D.new()
	_syringe.position = Vector3(0.0, -0.78, -0.06)
	arm_r.add_child(_syringe)
	_part(_cylinder(0.035, 0.035, 0.28), _glow(SERUM_GREEN, 3.0), _syringe, Vector3.ZERO)
	_part(_cylinder(0.006, 0.006, 0.14), _mat(Color(0.8, 0.8, 0.85)), _syringe, Vector3(0.0, -0.2, 0.0)) # needle
	_part(_cylinder(0.05, 0.05, 0.02), _mat(Color(0.8, 0.8, 0.85)), _syringe, Vector3(0.0, 0.15, 0.0))
	_syringe.visible = false


## The recognizable part: bald top, wild white hair, bushy brows, round glasses, mustache.
func _professor_head(parent: Node3D, pos: Vector3, cyber: bool) -> Node3D:
	var head := Node3D.new()
	head.position = pos
	parent.add_child(head)
	var skin := _mat(MUTANT_SKIN if cyber else SKIN)
	skin.roughness = 0.35 # shiny bald head
	var hair := _mat(HAIR)
	var black := _mat(Color(0.06, 0.06, 0.06))
	_part(_cylinder(0.07, 0.08, 0.15), skin, head, Vector3(0.0, -0.15, 0.0)) # neck
	var skull := _part(_sphere(0.17), skin, head, Vector3.ZERO)
	skull.scale = Vector3(0.95, 1.12, 1.0)
	_part(_sphere(0.035), skin, head, Vector3(0.0, -0.02, -0.17)) # nose
	for x in [-1.0, 1.0]:
		_part(_sphere(0.04), skin, head, Vector3(x * 0.165, 0.0, 0.0)) # ears
	# Wild white hair sticking out at the sides and back (the bald top stays bare).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1931
	for i in 14:
		var a := rng.randf_range(0.35, PI * 2.0 - 0.35) # all around except the face
		var dir := Vector3(sin(a), rng.randf_range(-0.2, 0.5), cos(a)).normalized()
		var tuft := _part(_capsule(0.035, rng.randf_range(0.12, 0.22)), hair, head,
			Vector3(sin(a) * 0.15, rng.randf_range(-0.04, 0.08), cos(a) * 0.15 + 0.02))
		tuft.basis = Basis(Quaternion(Vector3.UP, dir))
	# Bushy white eyebrows, a big white mustache and a small goatee.
	for x in [-1.0, 1.0]:
		var brow := _part(_box(Vector3(0.08, 0.03, 0.03)), hair, head, Vector3(x * 0.07, 0.07, -0.16))
		brow.rotation_degrees.z = x * -12.0
	var stache := _part(_capsule(0.03, 0.17), hair, head, Vector3(0.0, -0.06, -0.16))
	stache.rotation_degrees.z = 90.0
	_part(_sphere(0.035), hair, head, Vector3(0.0, -0.15, -0.13))
	# Round glasses. The mutant's right lens glows red.
	for x in [-1.0, 1.0]:
		var ring := _part(_torus(0.035, 0.048), black, head, Vector3(x * 0.07, 0.02, -0.165))
		ring.rotation_degrees.x = 90.0
		var lens_mat: StandardMaterial3D = _glow(Color(1.0, 0.1, 0.05), 5.0) if (cyber and x > 0.0) else _glass()
		var lens := _part(_cylinder(0.036, 0.036, 0.005), lens_mat, head, Vector3(x * 0.07, 0.02, -0.166))
		lens.rotation_degrees.x = 90.0
	_part(_box(Vector3(0.04, 0.01, 0.01)), black, head, Vector3(0.0, 0.025, -0.17)) # bridge
	return head


func _bow_tie(parent: Node3D, pos: Vector3) -> void:
	var red := _mat(BOW_TIE)
	for x in [-1.0, 1.0]:
		var wing := _part(_box(Vector3(0.07, 0.06, 0.02)), red, parent, pos + Vector3(x * 0.045, 0.0, 0.0))
		wing.rotation_degrees.z = x * 15.0
	_part(_sphere(0.02), red, parent, pos)


# ---------------------------------------------------------------- the mutant

func _build_mutant() -> void:
	_mutant = Node3D.new()
	_model.add_child(_mutant)
	var coat := _mat(COAT, true)
	var flesh := _mat(MUTANT_SKIN, true)
	var metal := _mat(METAL)
	metal.metallic = 0.9
	metal.roughness = 0.3
	var veins := _glow(SERUM_GREEN, 2.5)
	var trousers := _mat(TROUSERS, true)

	# Thick legs in ripped trousers, metal knee braces.
	for x in [-0.17, 0.17]:
		_part(_capsule(0.15, 0.85), trousers, _mutant, Vector3(x, 0.45, 0.0))
		_part(_box(Vector3(0.2, 0.14, 0.12)), metal, _mutant, Vector3(x, 0.5, -0.12))
	# Hulking torso: bulging green chest under the torn remains of the lab coat.
	var chest := _part(_capsule(0.36, 0.95), flesh, _mutant, Vector3(0.0, 1.2, 0.0))
	chest.scale = Vector3(1.35, 1.0, 0.95)
	var coat_back := _part(_box(Vector3(0.8, 0.85, 0.06)), coat, _mutant, Vector3(0.0, 1.15, 0.3))
	coat_back.rotation_degrees.x = -6.0
	for x in [-1.0, 1.0]:
		var flap := _part(_box(Vector3(0.18, 0.7, 0.05)), coat, _mutant, Vector3(x * 0.36, 1.05, -0.28))
		flap.rotation_degrees.z = x * 10.0
		var tail := _part(_box(Vector3(0.22, 0.35, 0.05)), coat, _mutant, Vector3(x * 0.25, 0.6, 0.28))
		tail.rotation_degrees.z = x * -14.0 # ragged coat tails
	for v in [[0.12, 1.25, 0.6], [-0.15, 1.15, 0.5], [0.0, 1.4, 0.35]]:
		_part(_box(Vector3(0.035, v[2], 0.02)), veins, _mutant, Vector3(v[0], v[1], -0.34))
	_bow_tie(_mutant, Vector3(0.0, 1.62, -0.3)) # still wearing the bow tie
	# Serum tank on his back, piped into his neck.
	_part(_cylinder(0.13, 0.13, 0.6), _glow(SERUM_GREEN, 2.0), _mutant, Vector3(0.0, 1.3, 0.42))
	_part(_cylinder(0.15, 0.15, 0.06), metal, _mutant, Vector3(0.0, 1.62, 0.42))
	var pipe := _part(_cylinder(0.025, 0.025, 0.35), metal, _mutant, Vector3(0.0, 1.72, 0.3))
	pipe.rotation_degrees.x = 50.0
	# The same professor's head, small on the huge body.
	_heads["mutant"] = _professor_head(_mutant, Vector3(0.0, 1.88, -0.05), true)
	# Left: swollen mutant arm. Right: mechanical arm with a pauldron and a claw.
	var arm_l := _arm(_mutant, Vector3(-0.5, 1.55, 0.0), flesh, flesh, 0.14, 0.85)
	_part(_box(Vector3(0.03, 0.5, 0.02)), veins, arm_l, Vector3(0.0, -0.4, -0.13))
	var arm_r := Node3D.new()
	arm_r.position = Vector3(0.5, 1.55, 0.0)
	_mutant.add_child(arm_r)
	_part(_sphere(0.2), metal, arm_r, Vector3.ZERO) # pauldron
	_part(_cylinder(0.09, 0.11, 0.45), metal, arm_r, Vector3(0.0, -0.3, 0.0))
	_part(_sphere(0.09), _glow(SERUM_GREEN, 2.0), arm_r, Vector3(0.0, -0.55, 0.0)) # glowing elbow joint
	_part(_cylinder(0.08, 0.1, 0.4), metal, arm_r, Vector3(0.0, -0.78, 0.0))
	for i in 3:
		var claw := _part(_box(Vector3(0.04, 0.2, 0.04)), metal, arm_r, Vector3((i - 1) * 0.07, -1.05, -0.03))
		claw.rotation_degrees.x = -20.0
	_arms["mutant"] = [arm_l, arm_r]


# ---------------------------------------------------------------- helpers

func _arm(parent: Node3D, pos: Vector3, sleeve: Material, hand: Material, r: float, length: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	_part(_capsule(r, length), sleeve, pivot, Vector3(0.0, -length * 0.5, 0.0))
	_part(_sphere(r * 0.95), hand, pivot, Vector3(0.0, -length - 0.03, 0.0))
	return pivot


func _part(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## tintable: flashes red when he's hit.
func _mat(c: Color, tintable: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if tintable:
		_tint_mats.append([m, c])
	return m


func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.9, 1.0, 0.35)
	m.metallic = 0.5
	m.roughness = 0.05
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


func _cylinder(top_r: float, bottom_r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	return m


func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	return m
