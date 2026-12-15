class_name TrappedPerson
extends Node3D
## Someone stuck on the outside of the tower. Their timer runs down; at zero they fall.
## The "HELP!" label goes from yellow to red as time runs out.
## Three kinds, each with its own look and reward (main.gd gives the reward):
##   CHILD        small, pink        -> restores Kong's health
##   FIREFIGHTER  orange + helmet    -> shield: sprays can't touch Kong for a while
##   SPOTTER      green + radio mast -> radios fire crews: the fire stalls for a while

signal fell(person: TrappedPerson)

enum Kind { CHILD, FIREFIGHTER, SPOTTER }

const CALM := Color(1.0, 0.9, 0.2)
const URGENT := Color(1.0, 0.15, 0.1)
const KIND_NAMES := ["CHILD", "FIREFIGHTER", "SPOTTER"]
const KIND_COLORS := [Color(1.0, 0.55, 0.75), Color(1.0, 0.45, 0.05), Color(0.3, 0.85, 0.4)]

var kind: Kind = Kind.CHILD
var side: int
var column: int
var row: int
var fall_time: float
var time_left: float
var resolved := false ## true once rescued or fallen

var voice := "man" ## which help_<voice>_N.wav cries they use
var _cry_timer := 0.0
var _label: Label3D
var _kind_label: Label3D


func setup(grid: TowerGrid, p_side: int, p_column: int, p_row: int, p_fall_time: float, p_kind: Kind) -> void:
	side = p_side
	column = p_column
	row = p_row
	fall_time = p_fall_time
	time_left = p_fall_time
	kind = p_kind
	position = grid.cell_to_world(side, column, row, 0.35)
	rotation.y = TowerGrid.side_yaw(side)
	_build_body()
	match kind:
		Kind.CHILD:
			voice = "child"
		Kind.FIREFIGHTER:
			voice = "man"
		Kind.SPOTTER:
			voice = "woman" if randf() < 0.5 else "man"
	_cry_timer = randf_range(0.1, 0.6) # first cry right after they appear

	_label = Label3D.new()
	_label.text = "HELP!"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.outline_size = 12
	_label.pixel_size = 0.01
	_label.position = Vector3(0.0, 1.15, 0.0)
	_label.modulate = CALM
	add_child(_label)

	# Small tag under "HELP!" so the player knows the reward before climbing over.
	_kind_label = Label3D.new()
	_kind_label.text = get_kind_name()
	_kind_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_kind_label.font_size = 28
	_kind_label.outline_size = 8
	_kind_label.pixel_size = 0.01
	_kind_label.position = Vector3(0.0, 0.82, 0.0)
	_kind_label.modulate = get_kind_color()
	add_child(_kind_label)


func get_kind_name() -> String:
	return KIND_NAMES[kind]


func get_kind_color() -> Color:
	return KIND_COLORS[kind]


func get_urgency() -> float:
	return 1.0 - clampf(time_left / fall_time, 0.0, 1.0)


func _process(delta: float) -> void:
	if resolved:
		return
	time_left -= delta
	_label.modulate = CALM.lerp(URGENT, get_urgency())
	# Shout for help, more and more often (and louder) as their time runs out.
	# The sound comes from where they are, so you can hear which side they're on.
	_cry_timer -= delta
	if _cry_timer <= 0.0:
		var u := get_urgency()
		var cry := "help_%s_%d" % [voice, randi_range(1, 3)]
		if u > 0.55 and randf() < 0.35:
			cry = "scream_" + voice # panicking near the end
		# Shouted at the top of their lungs: loud, and audible from far around the building.
		Sfx.play_at(self, cry, lerpf(4.0, 10.0, u), randf_range(0.95, 1.08) + 0.1 * u, 45.0, 10.0)
		_cry_timer = lerpf(3.0, 1.0, u) + randf_range(0.0, 1.0)
	# Wave arms faster as time runs out.
	rotation.z = sin(Time.get_ticks_msec() * 0.001 * lerpf(4.0, 14.0, get_urgency())) * 0.12
	if time_left <= 0.0:
		fall()


func fall() -> void:
	if resolved:
		return
	resolved = true
	_label.text = "AAAH!"
	_kind_label.visible = false
	Sfx.play_at(self, "scream_" + voice, 8.0, randf_range(0.95, 1.05), 45.0, 10.0)
	var tween := create_tween()
	tween.tween_property(self, "position:y", -2.0, 1.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
	fell.emit(self)


func rescue() -> void:
	if resolved:
		return
	resolved = true
	_label.text = "SAVED!"
	_label.modulate = Color(0.4, 1.0, 0.4)
	_kind_label.visible = false
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.6).set_delay(0.4)
	tween.tween_callback(queue_free)


func _build_body() -> void:
	var c := get_kind_color()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.85, 0.65, 0.5)
	var s := 0.7 if kind == Kind.CHILD else 1.0

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.2 * s
	capsule.height = 0.8 * s
	body.mesh = capsule
	body.material_override = mat
	body.position.y = -0.05
	add_child(body)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.15 * s
	sphere.height = 0.3 * s
	head.mesh = sphere
	head.material_override = skin
	head.position.y = 0.45 * s
	add_child(head)

	# Arms up, waving for help.
	for x in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.45, 0.08) * s
		arm.mesh = box
		arm.material_override = mat
		arm.position = Vector3(x * 0.24 * s, 0.4 * s, 0.0)
		arm.rotation_degrees.z = -x * 25.0
		add_child(arm)

	match kind:
		Kind.FIREFIGHTER:
			var helmet := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.12
			hm.bottom_radius = 0.2
			hm.height = 0.12
			helmet.mesh = hm
			var yellow := StandardMaterial3D.new()
			yellow.albedo_color = Color(1.0, 0.85, 0.1)
			helmet.material_override = yellow
			helmet.position.y = 0.58
			add_child(helmet)
		Kind.SPOTTER:
			var mast := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.015
			mm.bottom_radius = 0.025
			mm.height = 0.6
			mast.mesh = mm
			mast.material_override = mat
			mast.position = Vector3(0.12, 0.65, 0.05)
			add_child(mast)
