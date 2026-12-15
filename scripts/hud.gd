class_name Hud
extends Control
## Status text, the title and end screens, and edge-of-screen arrows pointing at
## trapped people Kong can't currently see.

signal start_requested
signal restart_requested

const CALM := Color(1.0, 0.9, 0.2)
const URGENT := Color(1.0, 0.15, 0.1)
const MARGIN := 40.0

var camera: Camera3D
var people: Array = [] ## shared with main.gd
var fallers: Array = [] ## falling people, shared with main.gd
var status: Label
var banner: Label
var boss_message := "" ## when set, the banner shows this instead of the falling warning
var boss_visible := false
var restart_hold := 0.0 ## 0..1 while R is held during play
var boss_name := ""
var boss_hp := 1.0
var boss_serum := 0.0
var boss_mutated := false
var _fade: ColorRect
var letterbox := false ## cinematic black bars (boss cutscene)
var subtitle := ""
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _subtitle_label: Label
var _skip_label: Label
var _bars := 0.0 ## 0..1 how far the black bars have slid in

var overlay: ColorRect
var title_label: Label
var body_label: RichTextLabel
var action_button: Button
var _action := ""


const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.55;
void fragment() {
	vec2 uv = (UV - 0.5) * vec2(1.0, 0.85);
	float v = smoothstep(0.3, 0.75, length(uv));
	COLOR = vec4(0.0, 0.0, 0.0, v * strength);
}
"""

var _vignette: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit_to_screen()

	# Cinematic vignette: darkened screen edges, drawn under all the HUD text.
	_vignette = ColorRect.new()
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vshader := Shader.new()
	vshader.code = VIGNETTE_SHADER
	var vmat := ShaderMaterial.new()
	vmat.shader = vshader
	_vignette.material = vmat
	add_child(_vignette)
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	status = Label.new()
	status.position = Vector2(16, 12)
	status.add_theme_font_size_override("font_size", 22)
	status.add_theme_color_override("font_outline_color", Color.BLACK)
	status.add_theme_constant_override("outline_size", 6)
	add_child(status)

	# Big flashing warning at the top while someone is about to fall.
	banner = Label.new()
	banner.text = "! SOMEONE IS FALLING !  GET UNDER THE RED STRIP TO CATCH THEM"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 30)
	banner.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.add_theme_constant_override("outline_size", 10)
	banner.visible = false
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -600.0
	banner.offset_right = 600.0
	banner.offset_top = 96.0
	banner.offset_bottom = 140.0

	# Cinematic letterbox bars, the subtitle line and a skip hint (boss cutscene).
	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_top)
	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color.BLACK
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_bottom)
	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 28)
	add_child(_subtitle_label)
	_skip_label = Label.new()
	_skip_label.text = "Space: skip"
	_skip_label.add_theme_font_size_override("font_size", 16)
	_skip_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	add_child(_skip_label)

	# Black screen used to fade between the climb and the rooftop.
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Shared full-screen panel for the title screen and the end screen.
	overlay = ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.6)
	overlay.visible = false
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	center.add_child(box)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 52)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	title_label.add_theme_constant_override("outline_size", 12)
	box.add_child(title_label)

	body_label = RichTextLabel.new()
	body_label.bbcode_enabled = true
	body_label.fit_content = true
	body_label.scroll_active = false
	body_label.custom_minimum_size = Vector2(980.0, 0.0)
	body_label.add_theme_font_size_override("normal_font_size", 22)
	body_label.add_theme_font_size_override("bold_font_size", 22)
	body_label.add_theme_color_override("font_outline_color", Color.BLACK)
	body_label.add_theme_constant_override("outline_size", 6)
	box.add_child(body_label)

	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(300.0, 60.0)
	action_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	action_button.add_theme_font_size_override("font_size", 26)
	action_button.pressed.connect(_on_action_pressed)
	box.add_child(action_button)


func show_title() -> void:
	_show("BURNING EMPIRE STATE BUILDING", "[center]" \
		+ "The tower is on fire. Get Kong to the top before the flames catch him.\n\n" \
		+ "[b]Climb:[/b]  WASD / arrow keys / d-pad.  Keep going sideways to climb around a corner.  [b]Space[/b] leaps up four floors.\n\n" \
		+ "[b]Rescue:[/b]  follow the [color=#ffe640]HELP![/color] arrows and climb onto trapped people.\n" \
		+ "[color=#ff8cbf]CHILD[/color] restores health     " \
		+ "[color=#ff7a10]FIREFIGHTER[/color] shields you from sprays     " \
		+ "[color=#4cd966]SPOTTER[/color] stalls the fire\n" \
		+ "Anyone left hanging too long falls, and that costs Kong health.\n\n" \
		+ "[b]Falling![/b]  A [color=#ff4030]red strip[/color] on the wall shows where someone is about to drop. Get under it to catch them.\n\n" \
		+ "[b]Helicopters[/b] and pairs of [b]water-bomber planes[/b] mark the wall before they spray. Climb out of the marked area!\n" \
		+ "[color=#4d99ff]BLUE = WATER[/color] washes Kong down the wall     " \
		+ "[color=#e6f0ff]WHITE = CO2[/color] freezes him for a moment\n\n" \
		+ "It gets harder the higher you climb. And something is waiting on the roof..." \
		+ "[/center]", "Start  (Enter)", "start")


func show_end(title: String, body_bbcode: String) -> void:
	_show(title, "[center]" + body_bbcode + "[/center]", "Play again  (R)", "restart")


func hide_overlay() -> void:
	overlay.visible = false
	action_button.release_focus() # so Space (attack) doesn't press it


func set_vignette(strength: float) -> void:
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", strength)


## Fade to black, call `at_black`, then fade back in.
func fade_through(at_black: Callable, title: String = "") -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.6)
	tween.tween_callback(at_black)
	if title != "":
		tween.tween_callback(func() -> void: boss_message = title)
	tween.tween_interval(0.6)
	tween.tween_property(_fade, "color:a", 0.0, 0.8)


func _show(title: String, body: String, button_text: String, action: String) -> void:
	title_label.text = title
	body_label.text = body
	action_button.text = button_text
	_action = action
	overlay.visible = true
	action_button.grab_focus() # Enter / Space / gamepad A press it


func _on_action_pressed() -> void:
	if _action == "start":
		hide_overlay()
		start_requested.emit()
	else:
		restart_requested.emit()


## Under a CanvasLayer the Hud has no Control parent, so size it to the window directly.
func _fit_to_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _process(delta: float) -> void:
	_fit_to_screen()
	_update_letterbox(delta)
	var warning := false
	for f in fallers:
		if is_instance_valid(f) and f.state == FallingPerson.State.WARN:
			warning = true
	if boss_message != "":
		banner.text = boss_message
		warning = true
	else:
		banner.text = "! SOMEONE IS FALLING !  GET UNDER THE RED STRIP TO CATCH THEM"
	banner.visible = warning and not overlay.visible
	if warning:
		banner.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.015)
	queue_redraw()


func _draw() -> void:
	if overlay.visible:
		return
	if restart_hold > 0.0:
		# "Keep holding R" bar, bottom center.
		var vp0 := get_viewport_rect().size
		var bw := 320.0
		var bx := (vp0.x - bw) * 0.5
		var by := vp0.y - 70.0
		draw_string(ThemeDB.fallback_font, Vector2(bx, by - 8.0), "Keep holding R to restart", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		draw_rect(Rect2(bx - 2.0, by - 2.0, bw + 4.0, 16.0), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(bx, by, bw * clampf(restart_hold, 0.0, 1.0), 12.0), Color(1.0, 0.5, 0.2))
	if boss_visible:
		_draw_boss_bar()
		return
	if camera == null:
		return
	var vp := get_viewport_rect().size
	var center := vp * 0.5
	var safe := Rect2(Vector2.ZERO, vp).grow(-MARGIN)
	var font := ThemeDB.fallback_font
	for f in fallers:
		if is_instance_valid(f) and f.state != FallingPerson.State.DONE:
			var pos: Vector3 = f.grid.cell_to_world(f.side, f.column, f.start_row, 0.6)
			_edge_arrow(pos, Color(1.0, 0.25, 0.15), "FALLING!", f.get_kind_name(), f.get_kind_color(), font, vp, center, safe)
	for p in people:
		if not is_instance_valid(p) or p.resolved:
			continue
		var world: Vector3 = p.global_position + Vector3.UP * 0.6
		var behind := camera.is_position_behind(world)
		var screen := camera.unproject_position(world)
		if not behind and safe.has_point(screen):
			continue # visible on screen: the 3D "HELP!" label is enough

		# Direction from screen center toward the person (flipped if behind the camera),
		# then pushed out until it touches the safe edge of the screen.
		var dir := screen - center
		if behind:
			dir = -dir
		if dir.length() < 0.001:
			dir = Vector2.DOWN
		var half := center - Vector2(MARGIN, MARGIN)
		var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var tip := center + dir * k
		var n := dir.normalized()
		var side_v := Vector2(-n.y, n.x)
		var col: Color = CALM.lerp(URGENT, p.get_urgency())
		draw_colored_polygon(PackedVector2Array([
			tip, tip - n * 28.0 + side_v * 14.0, tip - n * 28.0 - side_v * 14.0]), col)
		var text_pos := tip - n * 60.0 + Vector2(-40.0, 0.0)
		draw_string(font, text_pos, "HELP!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		draw_string(font, text_pos + Vector2(0.0, 18.0), p.get_kind_name(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, p.get_kind_color())


## Arrow pinned to the screen edge pointing at an off-screen world position.
func _edge_arrow(world: Vector3, col: Color, text: String, sub: String, sub_col: Color, font: Font, vp: Vector2, center: Vector2, safe: Rect2) -> void:
	var behind := camera.is_position_behind(world)
	var screen := camera.unproject_position(world)
	if not behind and safe.has_point(screen):
		return
	var dir := screen - center
	if behind:
		dir = -dir
	if dir.length() < 0.001:
		dir = Vector2.UP
	var half := center - Vector2(MARGIN, MARGIN)
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var tip := center + dir * k
	var n := dir.normalized()
	var side_v := Vector2(-n.y, n.x)
	draw_colored_polygon(PackedVector2Array([
		tip, tip - n * 34.0 + side_v * 17.0, tip - n * 34.0 - side_v * 17.0]), col)
	var text_pos := tip - n * 66.0 + Vector2(-44.0, 0.0)
	draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
	draw_string(font, text_pos + Vector2(0.0, 18.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, sub_col)


## Boss health and serum bars, top center.
func _draw_boss_bar() -> void:
	var vp := get_viewport_rect().size
	var w := minf(620.0, vp.x * 0.5)
	var x := (vp.x - w) * 0.5
	var y := 150.0
	var font := ThemeDB.fallback_font
	var name_col := Color(1.0, 0.35, 0.3) if boss_mutated else Color(0.6, 1.0, 0.6)
	draw_string(font, Vector2(x, y - 8.0), boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, name_col)
	draw_rect(Rect2(x - 3.0, y - 3.0, w + 6.0, 26.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x, y, w * boss_hp, 20.0), Color(0.85, 0.15, 0.1))
	if true: # booster bar: fills while he takes a dose at his console
		var sy := y + 34.0
		draw_rect(Rect2(x - 3.0, sy - 3.0, w + 6.0, 16.0), Color(0, 0, 0, 0.7))
		var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.02) if boss_serum > 0.0 else 1.0
		draw_rect(Rect2(x, sy, w * boss_serum, 10.0), Color(0.3, 1.0, 0.35) * pulse)
		draw_string(font, Vector2(x + w + 10.0, sy + 10.0), "BOOSTER %d%%" % int(boss_serum * 100.0),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 1.0, 0.45))


## Slide the black bars in and out; show the subtitle inside the bottom bar.
func _update_letterbox(delta: float) -> void:
	_bars = move_toward(_bars, 1.0 if letterbox else 0.0, delta * 2.5)
	var vp := get_viewport_rect().size
	var h := 110.0 * _bars
	_bar_top.position = Vector2.ZERO
	_bar_top.size = Vector2(vp.x, h)
	_bar_bottom.position = Vector2(0.0, vp.y - h)
	_bar_bottom.size = Vector2(vp.x, h)
	_bar_top.visible = _bars > 0.0
	_bar_bottom.visible = _bars > 0.0
	_subtitle_label.position = Vector2(vp.x * 0.1, vp.y - h)
	_subtitle_label.size = Vector2(vp.x * 0.8, h)
	_subtitle_label.text = subtitle
	_subtitle_label.visible = _bars > 0.5 and subtitle != ""
	_skip_label.position = Vector2(vp.x - 130.0, vp.y - 30.0)
	_skip_label.visible = letterbox and _bars > 0.5
	status.visible = _bars <= 0.0
