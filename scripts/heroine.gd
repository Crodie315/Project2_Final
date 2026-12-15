class_name Heroine
extends Node3D
## The film heroine on the rooftop (a generic 1930s screen star, built from simple shapes):
## floor-length white satin evening gown with a silver sash, platinum-blonde wavy bob,
## red lips, long white opera gloves, pearl necklace and earrings, silver heels.
## While trapped she rattles the cage bars and sometimes covers her face in fear;
## once freed she waves at Kong and hops with joy. She faces -Z.

const SATIN := Color(0.97, 0.95, 0.9)
const SKIN := Color(0.96, 0.82, 0.74)
const HAIR := Color(0.98, 0.9, 0.62)
const LIPS := Color(0.75, 0.05, 0.1)
const SILVER := Color(0.85, 0.86, 0.9)

var freed := false
var sitting := false ## on Kong's shoulder in the victory cutscene

var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _head: Node3D
var _torso: Node3D
var _time := 0.0
var _fear_left := 0.0
var _fear_timer := 3.0


func build() -> void:
	var satin := StandardMaterial3D.new()
	satin.albedo_color = SATIN
	satin.roughness = 0.25 # satin sheen
	satin.metallic = 0.1
	var skin := _mat(SKIN, 0.6)
	var hair := _mat(HAIR, 0.45)
	var silver := _mat(SILVER, 0.2)
	silver.metallic = 0.9
	var pearl := _mat(Color(0.98, 0.97, 0.94), 0.15)

	# Silver heels peeking out under the hem.
	for x in [-0.07, 0.07]:
		_part(_box(Vector3(0.07, 0.05, 0.16)), silver, self, Vector3(x, 0.025, -0.05))
	# Floor-length gown: a flared hem, a long skirt, fitted hips and waist, silver sash.
	_part(_cyl(0.34, 0.48, 0.14), satin, self, Vector3(0.0, 0.08, 0.0))
	_part(_cyl(0.16, 0.34, 0.85), satin, self, Vector3(0.0, 0.57, 0.0))
	var hips := _part(_sphere(0.17), satin, self, Vector3(0.0, 0.98, 0.0))
	hips.scale = Vector3(1.1, 0.8, 0.85)
	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 1.08, 0.0)
	add_child(_torso)
	_part(_cyl(0.13, 0.15, 0.18), satin, _torso, Vector3(0.0, 0.04, 0.0)) # waist
	var sash := _part(_torus(0.13, 0.16), silver, _torso, Vector3(0.0, 0.05, 0.0))
	sash.scale = Vector3(1.0, 1.0, 0.85)
	var bodice := _part(_capsule(0.135, 0.34), satin, _torso, Vector3(0.0, 0.24, 0.0))
	bodice.scale = Vector3(1.15, 1.0, 0.8)
	var decollete := _part(_sphere(0.12), skin, _torso, Vector3(0.0, 0.36, -0.01)) # bare shoulders
	decollete.scale = Vector3(1.35, 0.55, 0.7)
	_part(_cyl(0.045, 0.05, 0.1), skin, _torso, Vector3(0.0, 0.45, 0.0)) # neck
	var necklace := _part(_torus(0.05, 0.065), pearl, _torso, Vector3(0.0, 0.42, -0.01))
	necklace.rotation_degrees.x = 20.0

	# Head and face.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.56, 0.0)
	_torso.add_child(_head)
	var face := _part(_sphere(0.1), skin, _head, Vector3.ZERO)
	face.scale = Vector3(0.88, 1.1, 0.95)
	var eye_white := _mat(Color(0.98, 0.98, 0.98), 0.2)
	var dark := _mat(Color(0.12, 0.08, 0.06), 0.2)
	var blush := _mat(Color(0.95, 0.6, 0.6), 0.6)
	for x in [-1.0, 1.0]:
		_part(_sphere(0.018), eye_white, _head, Vector3(x * 0.035, 0.02, -0.085))
		_part(_sphere(0.01), dark, _head, Vector3(x * 0.035, 0.02, -0.1))
		var brow := _part(_box(Vector3(0.04, 0.006, 0.006)), dark, _head, Vector3(x * 0.037, 0.05, -0.088))
		brow.rotation_degrees.z = x * -12.0 # arched, worried brows
		var cheek := _part(_sphere(0.02), blush, _head, Vector3(x * 0.05, -0.02, -0.078))
		cheek.scale = Vector3(1.0, 0.6, 0.4)
		_part(_sphere(0.012), pearl, _head, Vector3(x * 0.09, -0.04, 0.0)) # pearl earrings
	_part(_sphere(0.012), skin, _head, Vector3(0.0, -0.005, -0.1)) # nose
	var lips := _part(_capsule(0.011, 0.045), _mat(LIPS, 0.3), _head, Vector3(0.0, -0.045, -0.09))
	lips.rotation_degrees.z = 90.0
	# Platinum-blonde wavy bob: a cap, a side-part swoop and a ring of curls at jaw level.
	var cap := _part(_sphere(0.112), hair, _head, Vector3(0.0, 0.03, 0.015))
	cap.scale = Vector3(1.08, 1.0, 1.1)
	var swoop := _part(_capsule(0.04, 0.16), hair, _head, Vector3(0.03, 0.085, -0.06))
	swoop.rotation_degrees = Vector3(0.0, 0.0, 70.0)
	for i in 11:
		var a := PI * 0.3 + i * (PI * 1.4 / 10.0) # around the sides and back, not the face
		_part(_sphere(0.042), hair, _head, Vector3(sin(a) * 0.105, -0.05 + 0.015 * sin(i * 2.0), cos(a) * 0.1))

	# Arms: bare upper arms, long white opera gloves from elbow to fingertips.
	_arm_l = _arm(Vector3(-0.17, 0.38, 0.0), skin, satin)
	_arm_r = _arm(Vector3(0.17, 0.38, 0.0), skin, satin)
	_elbow_l = _arm_l.get_child(1) as Node3D
	_elbow_r = _arm_r.get_child(1) as Node3D


func animate(delta: float) -> void:
	_time += delta
	_torso.rotation_degrees.x = 2.0 * sin(_time * 2.2) # breathing / trembling
	if sitting:
		# Perched on Kong's shoulder: one arm around his head, waving with the other.
		_torso.rotation_degrees.x = -8.0
		_arm_r.rotation_degrees = Vector3(0.0, 0.0, 105.0)
		_elbow_r.rotation_degrees = Vector3(0.0, 0.0, 40.0)
		_arm_l.rotation_degrees = Vector3(0.0, 0.0, -150.0 - 20.0 * sin(_time * 8.0))
		_elbow_l.rotation_degrees = Vector3(0.0, 0.0, -20.0 * sin(_time * 8.0))
		_head.rotation_degrees = Vector3(-10.0, 25.0, 0.0)
		return
	if freed:
		# Waving at Kong with one hand on her hip, hopping with joy.
		_arm_r.rotation_degrees = Vector3(0.0, 0.0, 150.0 + 20.0 * sin(_time * 9.0))
		_elbow_r.rotation_degrees = Vector3(0.0, 0.0, 20.0 * sin(_time * 9.0))
		_arm_l.rotation_degrees = Vector3(0.0, 0.0, -35.0)
		_elbow_l.rotation_degrees = Vector3(0.0, 0.0, 80.0)
		position.y = absf(sin(_time * 5.0)) * 0.12
		_head.rotation_degrees = Vector3(-8.0, 0.0, 6.0 * sin(_time * 3.0))
		return
	_fear_timer -= delta
	if _fear_timer <= 0.0:
		_fear_left = 1.6
		_fear_timer = randf_range(3.5, 6.0)
	_fear_left = maxf(_fear_left - delta, 0.0)
	if _fear_left > 0.0:
		# Hands up to her face in fear.
		_arm_l.rotation_degrees = Vector3(35.0, 0.0, 12.0)
		_arm_r.rotation_degrees = Vector3(35.0, 0.0, -12.0)
		_elbow_l.rotation_degrees = Vector3(125.0, 0.0, 0.0)
		_elbow_r.rotation_degrees = Vector3(125.0, 0.0, 0.0)
		_head.rotation_degrees = Vector3(12.0, 18.0 * sin(_time * 6.0), 0.0)
	else:
		# Gripping and rattling the cage bars in front of her.
		var shake := 8.0 * sin(_time * 16.0)
		_arm_l.rotation_degrees = Vector3(80.0 + shake, 0.0, 12.0)
		_arm_r.rotation_degrees = Vector3(80.0 - shake, 0.0, -12.0)
		_elbow_l.rotation_degrees = Vector3(15.0, 0.0, 0.0)
		_elbow_r.rotation_degrees = Vector3(15.0, 0.0, 0.0)
		_head.rotation_degrees = Vector3(-5.0, 10.0 * sin(_time * 1.3), 0.0)


# ---------------------------------------------------------------- helpers

func _arm(pos: Vector3, skin: Material, glove: Material) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.position = pos
	_torso.add_child(shoulder)
	_part(_capsule(0.04, 0.3), skin, shoulder, Vector3(0.0, -0.14, 0.0)) # child 0: upper arm
	var elbow := Node3D.new() # child 1
	elbow.position = Vector3(0.0, -0.28, 0.0)
	shoulder.add_child(elbow)
	_part(_capsule(0.036, 0.28), glove, elbow, Vector3(0.0, -0.13, 0.0)) # opera glove
	var hand := _part(_sphere(0.035), glove, elbow, Vector3(0.0, -0.29, 0.0))
	hand.scale = Vector3(0.8, 1.3, 0.6)
	return shoulder


func _part(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(c: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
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


func _cyl(top_r: float, bottom_r: float, h: float) -> CylinderMesh:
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
