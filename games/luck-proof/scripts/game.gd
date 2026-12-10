extends Node2D

const DESIGN_SIZE := Vector2(960.0, 540.0)
const TABLE_TOP_Y := 370.0
const TRAY_Y := 351.0
const CUP_Y := 296.0
const CUP_SPACING := 146.0
const UI_FONT_PATH := "res://fonts/NotoSansKR-VF.ttf"

var rng := RandomNumberGenerator.new()
var ui_font: FontVariation
var phase := "ready"
var phase_time := 0.0
var tray_position := Vector2(-320.0, TRAY_Y)
var snack_cup := 0
var selected_cup := -1
var successful_rounds := 0
var dog_mood := "normal"

var streak_label: Label
var chance_label: Label
var message_label: Label
var start_panel: PanelContainer
var result_panel: PanelContainer
var result_text_label: Label


func _ready() -> void:
	rng.randomize()
	_build_ui()
	_update_hud()
	queue_redraw()


func _process(delta: float) -> void:
	phase_time += delta
	match phase:
		"enter":
			var t := clampf(phase_time / 0.72, 0.0, 1.0)
			var eased := t * t * (3.0 - 2.0 * t)
			tray_position.x = lerpf(-320.0, 480.0, eased)
			if t >= 1.0:
				phase = "choose"
				phase_time = 0.0
				message_label.text = "간식이 든 컵 하나를 골라주세요!"
		"nibble":
			if phase_time >= 0.95:
				phase = "exit"
				phase_time = 0.0
				message_label.text = "쟁반이 지나가고 다음 라운드가 시작됩니다."
		"sad_react":
			if phase_time >= 3.0:
				phase = "game_over"
				phase_time = 0.0
				message_label.text = "도전이 끝났어요."
				_show_results()
		"exit":
			tray_position.x += 1320.0 * delta
			if tray_position.x > 1200.0:
				_begin_round()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if phase != "choose":
		return
	var design_position := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		design_position = _to_design_position(get_viewport().get_mouse_position())
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		design_position = _to_design_position(event.position)
		pressed = true
	if not pressed:
		return
	for cup_index in range(2):
		if _cup_hitbox(cup_index).has_point(design_position):
			_choose_cup(cup_index)
			get_viewport().set_input_as_handled()
			return


func _layout_transform() -> Dictionary:
	var viewport_size := get_viewport_rect().size
	var scale_factor := minf(viewport_size.x / DESIGN_SIZE.x, viewport_size.y / DESIGN_SIZE.y)
	var offset := (viewport_size - DESIGN_SIZE * scale_factor) * 0.5
	return {"scale": scale_factor, "offset": offset}


func _to_design_position(viewport_position: Vector2) -> Vector2:
	var transform := _layout_transform()
	return (viewport_position - transform["offset"]) / transform["scale"]


func _cup_center(cup_index: int) -> Vector2:
	var direction := -1.0 if cup_index == 0 else 1.0
	return Vector2(tray_position.x + direction * CUP_SPACING, CUP_Y)


func _cup_hitbox(cup_index: int) -> Rect2:
	var center := _cup_center(cup_index)
	return Rect2(center.x - 63.0, center.y - 58.0, 126.0, 132.0)


func _choose_cup(cup_index: int) -> void:
	if phase != "choose":
		return
	selected_cup = cup_index
	if cup_index == snack_cup:
		successful_rounds += 1
		dog_mood = "happy"
		phase = "nibble"
		phase_time = 0.0
		message_label.text = "정답! 강아지가 맛있게 냠냠 먹어요!"
	else:
		dog_mood = "sad"
		phase = "sad_react"
		phase_time = 0.0
		message_label.text = "앗, 간식이 없었어요… 강아지가 속상해해요."
	_update_hud()
	queue_redraw()


func _begin_round() -> void:
	snack_cup = rng.randi_range(0, 1)
	selected_cup = -1
	tray_position = Vector2(-320.0, TRAY_Y)
	phase = "enter"
	phase_time = 0.0
	dog_mood = "normal"
	message_label.text = "쟁반이 도착하면 간식 컵을 골라주세요."
	queue_redraw()


func _start_game() -> void:
	successful_rounds = 0
	dog_mood = "normal"
	selected_cup = -1
	start_panel.visible = false
	result_panel.visible = false
	_update_hud()
	_begin_round()


func _show_results() -> void:
	result_panel.visible = true
	if successful_rounds == 0:
		result_text_label.text = "연속 성공 0회\n첫 선택의 정답 확률은 50%였습니다."
	else:
		result_text_label.text = "연속 성공  %d회\n마지막 누적 성공 확률  %s" % [successful_rounds, _format_probability()]
	_send_result_to_site()


func _send_result_to_site() -> void:
	if not OS.has_feature("web"):
		return
	var probability := pow(0.5, successful_rounds) * 100.0
	var result := {
		"type": "luck-proof-result",
		"streak": successful_rounds,
		"probability": probability,
	}
	JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin);" % JSON.stringify(result))


func _format_probability() -> String:
	var percentage := pow(0.5, successful_rounds) * 100.0
	if percentage < 0.01:
		return "0.01% 미만"
	return "%.2f%%" % percentage


func _update_hud() -> void:
	if not is_instance_valid(streak_label):
		return
	streak_label.text = "연속 성공  %d회" % successful_rounds
	if successful_rounds == 0:
		chance_label.text = "첫 선택 정답 확률  50%"
	else:
		chance_label.text = "누적 성공 확률  %s" % _format_probability()


func _build_ui() -> void:
	var base_font: Font = load(UI_FONT_PATH)
	ui_font = FontVariation.new()
	ui_font.base_font = base_font
	ui_font.variation_opentype = {"wght": 700.0}
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	var root := Control.new()
	root.name = "Overlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = ui_font
	root.theme = theme
	canvas.add_child(root)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20.0
	top_bar.offset_top = 16.0
	top_bar.offset_right = -20.0
	top_bar.offset_bottom = 54.0
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)
	streak_label = _make_label("연속 성공  0회", 17, Color(0.16, 0.23, 0.20))
	top_bar.add_child(streak_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)
	chance_label = _make_label("첫 선택 정답 확률  50%", 16, Color(0.28, 0.38, 0.31))
	chance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_bar.add_child(chance_label)

	message_label = _make_label("컵 하나에는 간식이 숨어 있어요.", 17, Color(0.27, 0.35, 0.30))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.anchor_left = 0.08
	message_label.anchor_top = 0.85
	message_label.anchor_right = 0.92
	message_label.anchor_bottom = 0.96
	root.add_child(message_label)

	start_panel = _make_panel(root, "StartPanel", Vector2(440.0, 245.0))
	var start_box := VBoxContainer.new()
	start_box.alignment = BoxContainer.ALIGNMENT_CENTER
	start_box.add_theme_constant_override("separation", 13)
	start_panel.add_child(start_box)
	var title := _make_label("너의 운빨을 증명해라!", 28, Color(0.15, 0.23, 0.19))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(title)
	var intro := _make_label("컵 두 개 중 하나에 간식이 있어요.\n맞히면 강아지가 먹고 다음 라운드로!", 15, Color(0.38, 0.45, 0.40))
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(intro)
	var start_button := _make_button("운빨 도전 시작", true)
	start_button.pressed.connect(_start_game)
	start_box.add_child(start_button)

	result_panel = _make_panel(root, "ResultPanel", Vector2(440.0, 280.0))
	result_panel.visible = false
	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 13)
	result_panel.add_child(result_box)
	var result_title := _make_label("도전 종료!", 30, Color(0.20, 0.28, 0.23))
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(result_title)
	result_text_label = _make_label("", 17, Color(0.38, 0.45, 0.40))
	result_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(result_text_label)
	var retry_button := _make_button("다시 도전", true)
	retry_button.pressed.connect(_start_game)
	result_box.add_child(retry_button)


func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text_value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(260.0, 48.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.12, 0.20, 0.16) if primary else Color.WHITE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.96, 0.78, 0.39) if primary else Color(0.19, 0.34, 0.26)
	normal.set_corner_radius_all(11)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.83, 0.47) if primary else Color(0.24, 0.40, 0.31)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button


func _make_panel(parent: Control, node_name: String, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_size.x * 0.5
	panel.offset_top = -panel_size.y * 0.5
	panel.offset_right = panel_size.x * 0.5
	panel.offset_bottom = panel_size.y * 0.5
	panel.add_theme_constant_override("margin_left", 24)
	panel.add_theme_constant_override("margin_top", 20)
	panel.add_theme_constant_override("margin_right", 24)
	panel.add_theme_constant_override("margin_bottom", 20)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.99, 0.94, 0.97)
	style.border_color = Color(0.83, 0.76, 0.59)
	style.set_border_width_all(2)
	style.set_corner_radius_all(20)
	style.shadow_color = Color(0.16, 0.22, 0.18, 0.20)
	style.shadow_size = 12
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _draw() -> void:
	var layout := _layout_transform()
	draw_set_transform(layout["offset"], 0.0, Vector2.ONE * layout["scale"])
	_draw_room()
	_draw_chair()
	_draw_dog()
	_draw_table()
	if phase in ["enter", "choose", "nibble", "exit", "sad_react", "game_over"]:
		_draw_tray_and_cups()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_room() -> void:
	draw_rect(Rect2(0.0, 0.0, DESIGN_SIZE.x, DESIGN_SIZE.y), Color("dce8e3"))
	draw_rect(Rect2(34.0, 82.0, 892.0, 236.0), Color("e8efea"))
	draw_rect(Rect2(65.0, 105.0, 168.0, 135.0), Color("c4ded7"))
	draw_rect(Rect2(145.0, 105.0, 7.0, 135.0), Color("f7f5e9"))
	draw_rect(Rect2(65.0, 168.0, 168.0, 7.0), Color("f7f5e9"))
	draw_circle(Vector2(775.0, 137.0), 35.0, Color("f2d98c"))
	draw_circle(Vector2(775.0, 137.0), 25.0, Color("f8e8ad"))
	draw_rect(Rect2(0.0, 318.0, DESIGN_SIZE.x, 222.0), Color("e4d5ba"))
	draw_line(Vector2(0.0, 319.0), Vector2(DESIGN_SIZE.x, 319.0), Color("d5c5a7"), 3.0)


func _draw_chair() -> void:
	draw_rect(Rect2(398.0, 173.0, 164.0, 155.0), Color("9b6346"))
	draw_rect(Rect2(410.0, 185.0, 140.0, 127.0), Color("bd8059"))
	for x in [428.0, 470.0, 512.0]:
		draw_rect(Rect2(x, 194.0, 9.0, 108.0), Color("d19a6e"))
	draw_rect(Rect2(372.0, 315.0, 216.0, 20.0), Color("87583f"))
	draw_rect(Rect2(389.0, 331.0, 15.0, 46.0), Color("87583f"))
	draw_rect(Rect2(556.0, 331.0, 15.0, 46.0), Color("87583f"))


func _draw_dog() -> void:
	var bob := 0.0
	if dog_mood == "happy" and phase == "nibble":
		bob = sin(phase_time * 18.0) * 4.0
	var sad_shake := 0.0
	var sad_lower := 0.0
	if phase == "sad_react":
		sad_lower = minf(15.0, phase_time * 10.0)
		if phase_time > 0.7:
			sad_shake = sin(phase_time * 19.0) * 2.2
	var body_color := Color("fff8ed")
	var shadow_color := Color("e6daca")
	_draw_ellipse(Vector2(480.0, 319.0), 64.0, 70.0, body_color)
	_draw_ellipse(Vector2(438.0, 341.0), 23.0, 18.0, body_color)
	_draw_ellipse(Vector2(522.0, 341.0), 23.0, 18.0, body_color)
	draw_circle(Vector2(438.0, 352.0), 3.0, shadow_color)
	draw_circle(Vector2(522.0, 352.0), 3.0, shadow_color)
	var ear_drop := 13.0 if dog_mood == "sad" else 0.0
	ear_drop += sad_lower * 0.55
	_draw_ellipse(Vector2(417.0, 235.0 + ear_drop), 26.0, 39.0, Color("f1e2d2"))
	_draw_ellipse(Vector2(543.0, 235.0 + ear_drop), 26.0, 39.0, Color("f1e2d2"))
	var head_center := Vector2(480.0 + sad_shake, 231.0 + bob + sad_lower)
	_draw_ellipse(head_center, 68.0, 59.0, body_color)
	for angle_deg in range(0, 360, 30):
		var angle := deg_to_rad(float(angle_deg))
		var offset := Vector2(cos(angle) * 55.0, sin(angle) * 47.0)
		draw_circle(head_center + offset, 18.0, body_color)
	var eye_y := head_center.y + 2.0
	draw_circle(Vector2(456.0, eye_y), 5.2, Color("3c302c"))
	draw_circle(Vector2(504.0, eye_y), 5.2, Color("3c302c"))
	draw_circle(Vector2(457.5, eye_y - 1.8), 1.5, Color.WHITE)
	draw_circle(Vector2(505.5, eye_y - 1.8), 1.5, Color.WHITE)
	_draw_ellipse(Vector2(480.0, head_center.y + 20.0), 10.0, 7.0, Color("3b302c"))
	if dog_mood == "sad":
		draw_line(Vector2(445.0, eye_y - 12.0), Vector2(463.0, eye_y - 8.0), Color("70594c"), 3.0, true)
		draw_line(Vector2(497.0, eye_y - 8.0), Vector2(515.0, eye_y - 12.0), Color("70594c"), 3.0, true)
		draw_arc(Vector2(480.0, head_center.y + 32.0), 13.0, PI, TAU, 20, Color("7b5047"), 3.0, true)
		draw_line(Vector2(522.0, head_center.y + 17.0), Vector2(534.0, head_center.y + 23.0), Color("8f6758"), 2.0, true)
	else:
		draw_arc(Vector2(480.0, head_center.y + 24.0), 14.0, 0.12, PI - 0.12, 20, Color("7b5047"), 3.0, true)
		if dog_mood == "happy":
			_draw_ellipse(Vector2(480.0, head_center.y + 35.0), 9.0, 7.0, Color("e68c91"))
	if phase == "sad_react" and phase_time > 0.75:
		var tear_y := eye_y + 12.0 + fmod((phase_time - 0.75) * 32.0, 23.0)
		draw_circle(Vector2(448.0 + sad_shake, tear_y), 4.0, Color("83c9e8"))
		draw_circle(Vector2(512.0 + sad_shake, tear_y + 5.0), 3.5, Color("83c9e8"))
	_draw_ellipse(Vector2(440.0, head_center.y + 25.0), 12.0, 7.0, Color(1.0, 0.65, 0.61, 0.35))
	_draw_ellipse(Vector2(520.0, head_center.y + 25.0), 12.0, 7.0, Color(1.0, 0.65, 0.61, 0.35))
	if dog_mood == "happy":
		draw_circle(Vector2(402.0, 209.0 + bob), 7.0, Color("f4c96b"))
		draw_circle(Vector2(558.0, 202.0 + bob), 5.0, Color("f4c96b"))


func _draw_table() -> void:
	draw_rect(Rect2(155.0, TABLE_TOP_Y + 22.0, 36.0, 168.0), Color("9e7251"))
	draw_rect(Rect2(769.0, TABLE_TOP_Y + 22.0, 36.0, 168.0), Color("9e7251"))
	draw_rect(Rect2(178.0, TABLE_TOP_Y + 23.0, 604.0, 59.0), Color("bd8b62"))
	var top := PackedVector2Array([
		Vector2(94.0, TABLE_TOP_Y - 7.0), Vector2(866.0, TABLE_TOP_Y - 7.0),
		Vector2(914.0, TABLE_TOP_Y + 17.0), Vector2(46.0, TABLE_TOP_Y + 17.0),
	])
	draw_colored_polygon(top, Color("d0a276"))
	draw_line(Vector2(56.0, TABLE_TOP_Y + 12.0), Vector2(904.0, TABLE_TOP_Y + 12.0), Color("a87b58"), 4.0, true)


func _draw_tray_and_cups() -> void:
	_draw_ellipse(tray_position + Vector2(0.0, 10.0), 247.0, 25.0, Color("b9c7c3"))
	_draw_ellipse(tray_position, 239.0, 21.0, Color("f7f3e8"))
	_draw_ellipse(tray_position, 215.0, 13.0, Color("e7e3d7"))
	for cup_index in range(2):
		var center := _cup_center(cup_index)
		if cup_index == selected_cup and phase in ["nibble", "sad_react", "game_over"]:
			if phase == "nibble" and cup_index == snack_cup and phase_time >= 0.82:
				_draw_treat(center + Vector2(0.0, 30.0), 17.0)
			continue
		var reveal_snack := phase in ["sad_react", "game_over"] and cup_index == snack_cup
		if phase == "nibble" and cup_index == snack_cup:
			reveal_snack = true
		_draw_cup(center, cup_index, reveal_snack)
	if phase == "nibble" and phase_time < 0.82:
		var source := _cup_center(snack_cup) + Vector2(0.0, -38.0)
		var target := Vector2(480.0, 253.0)
		var t := clampf(phase_time / 0.78, 0.0, 1.0)
		var crumb := source.lerp(target, t)
		crumb.y -= sin(t * PI) * 66.0
		_draw_treat(crumb, 13.0)


func _draw_cup(center: Vector2, cup_index: int, show_treat: bool) -> void:
	var cup := PackedVector2Array([
		Vector2(center.x - 36.0, center.y - 47.0),
		Vector2(center.x + 36.0, center.y - 47.0),
		Vector2(center.x + 50.0, center.y + 38.0),
		Vector2(center.x - 50.0, center.y + 38.0),
	])
	draw_colored_polygon(cup, Color("f7f1e5"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - 36.0, center.y - 47.0), Vector2(center.x + 36.0, center.y - 47.0),
		Vector2(center.x + 44.0, center.y + 6.0), Vector2(center.x - 44.0, center.y + 6.0),
	]), Color("d97859"))
	draw_line(Vector2(center.x - 37.0, center.y - 43.0), Vector2(center.x + 37.0, center.y - 43.0), Color("fffaf0"), 5.0, true)
	_draw_ellipse(Vector2(center.x, center.y + 38.0), 50.0, 8.0, Color("d8cdbb"))
	draw_arc(Vector2(center.x + 42.0, center.y + 2.0), 19.0, -1.1, 1.1, 16, Color("f5eddf"), 5.0, true)
	if show_treat:
		_draw_treat(Vector2(center.x, center.y + 30.0), 17.0)
	else:
		draw_string(ui_font, Vector2(center.x - 16.0, center.y + 31.0), str(cup_index + 1), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 17, Color("785b4a"))


func _draw_treat(center: Vector2, size: float) -> void:
	_draw_ellipse(center, size * 1.15, size * 0.74, Color("e9a54d"))
	draw_circle(center + Vector2(-size * 0.45, -size * 0.12), size * 0.3, Color("ffd783"))
	draw_circle(center + Vector2(size * 0.38, size * 0.12), size * 0.24, Color("c87a36"))


func _draw_ellipse(center: Vector2, radius_x: float, radius_y: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(40):
		var angle := TAU * float(i) / 40.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	draw_colored_polygon(points, color)
