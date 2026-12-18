extends Node2D

const DESIGN_SIZE := Vector2(960.0, 540.0)
const ART_SCALE := 960.0 / 1672.0
const TRAY_Y := 765.0 * ART_SCALE
const CUP_Y := 684.0 * ART_SCALE
const CUP_SPACING := 221.0 * ART_SCALE
const SPARKLE_PERIOD := 1.6
const OPEN_DURATION := 0.42
const MUSIC_DB := -12.0
const MUSIC_SETTINGS := "user://luck_music.cfg"
const HAPPY_BARKS := preload("res://audio/happy_barks.wav")
const SAD_WHIMPER := preload("res://audio/sad_whimper.wav")
const ART := {
	"dog_happy": preload("res://art/dog_happy.png"),
	"dog_sad": preload("res://art/dog_sad.png"),
	"background": preload("res://art/background.png"),
	"table": preload("res://art/table.png"),
	"chair": preload("res://art/chair.png"),
	"dog": preload("res://art/dog.png"),
	"sparkle_0": preload("res://art/sparkle_0.png"),
	"sparkle_1": preload("res://art/sparkle_1.png"),
	"clock_face": preload("res://art/clock_face.png"),
	"clock_hour": preload("res://art/clock_hour.png"),
	"clock_minute": preload("res://art/clock_minute.png"),
	"tray": preload("res://art/tray.png"),
	"cup_red": preload("res://art/cup_red.png"),
	"cup_blue": preload("res://art/cup_blue.png"),
	"chew": preload("res://art/chew.png"),
}
const UI_FONT := preload("res://fonts/Cafe24Ssurround-v2.0.ttf")

var rng := RandomNumberGenerator.new()
var phase := "ready"
var phase_time := 0.0
var sparkle_time := 0.0
var tray_position := Vector2(-320.0, TRAY_Y)
var snack_cup := 0
var selected_cup := -1
var successful_rounds := 0
var dog_mood := "normal"
var dog_voice := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var music_enabled := true
var music_settings := ConfigFile.new()
var music_button: Button
var effects_enabled := true
var effects_button: Button

var streak_label: Label
var chance_label: Label
var message_label: Label
var start_panel: PanelContainer
var result_panel: PanelContainer
var result_text_label: Label


var menu := preload("res://pause_menu.gd").new()

func _ready() -> void:
	add_child(menu)
	menu.setup(UI_FONT, 0.5, Vector2(-63, 10))
	menu.abandoned.connect(_abandon)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dog_voice.name = "DogVoice"
	dog_voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(dog_voice)
	if music_settings.load(MUSIC_SETTINGS) == OK:
		music_enabled = music_settings.get_value("audio", "music", true)
		effects_enabled = music_settings.get_value("audio", "effects", true)
	music.name = "MorningMusic"
	music.stream = preload("res://audio/window-seat.ogg")
	music.volume_db = -40.0
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music)
	rng.randomize()
	_build_ui()
	_update_hud()
	queue_redraw()


func _toggle_effects() -> void:
	effects_enabled = not effects_enabled
	if not effects_enabled:
		dog_voice.stop()
	effects_button.text = "Effect ON" if effects_enabled else "Effect OFF"
	music_settings.set_value("audio", "effects", effects_enabled)
	music_settings.save(MUSIC_SETTINGS)


func _toggle_music() -> void:
	music_enabled = not music_enabled
	music_settings.set_value("audio", "music", music_enabled)
	music_settings.save(MUSIC_SETTINGS)
	music_button.text = "BGM ON" if music_enabled else "BGM OFF"


func _sync_music() -> void:
	if not music_enabled:
		music.stop()
	elif not music.playing:
		music.play()


func _process(delta: float) -> void:
	if music_enabled and music.playing:
		var target_db := MUSIC_DB - 9.0 if dog_voice.playing else MUSIC_DB
		var speed := 120.0 if dog_voice.playing else 18.0
		music.volume_db = move_toward(music.volume_db, target_db, speed * delta)
	sparkle_time = fmod(sparkle_time + delta, SPARKLE_PERIOD)
	phase_time += delta
	match phase:
		"enter":
			var t := clampf(phase_time / 0.72, 0.0, 1.0)
			var eased := t * t * (3.0 - 2.0 * t)
			tray_position.x = lerpf(-320.0, 480.0, eased)
			if t >= 1.0:
				phase = "choose"
				phase_time = 0.0
				message_label.text = "간식이 든 컵 하나를 골라주세요."
		"opening":
			if phase_time >= OPEN_DURATION:
				_finish_opening()
		"nibble":
			if phase_time >= 0.95:
				dog_voice.stop()
				phase = "exit"
				phase_time = 0.0
				message_label.text = ""
		"sad_react":
			if phase_time >= 3.0:
				dog_voice.stop()
				phase = "game_over"
				phase_time = 0.0
				message_label.text = "도전이 끝났습니다."
				_show_results()
		"exit":
			tray_position.x += 1320.0 * delta
			if tray_position.x > 1200.0:
				_begin_round()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if menu.covers(event):
		return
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
	return Rect2(center - Vector2(172, 131) * ART_SCALE, Vector2(362, 263) * ART_SCALE)


func _choose_cup(cup_index: int) -> void:
	if phase != "choose":
		return
	selected_cup = cup_index
	phase = "opening"
	phase_time = 0.0
	message_label.text = ""
	queue_redraw()


func _finish_opening() -> void:
	var found := selected_cup == snack_cup
	if effects_enabled:
		dog_voice.stream = HAPPY_BARKS if found else SAD_WHIMPER
		dog_voice.volume_db = -6.0 if found else -4.0
		dog_voice.play()
	if found:
		successful_rounds += 1
		dog_mood = "happy"
		phase = "nibble"
		phase_time = 0.0
		message_label.text = ""
	else:
		dog_mood = "sad"
		phase = "sad_react"
		phase_time = 0.0
		message_label.text = ""
	_update_hud()
	queue_redraw()


func _begin_round() -> void:
	snack_cup = rng.randi_range(0, 1)
	selected_cup = -1
	tray_position = Vector2(-320.0, TRAY_Y)
	phase = "enter"
	phase_time = 0.0
	dog_mood = "normal"
	message_label.text = ""
	queue_redraw()


func _start_game() -> void:
	menu.trigger.show()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'luck-proof-start'}, window.location.origin);")
	if music_enabled and not music.playing:
		music.play()
	successful_rounds = 0
	dog_mood = "normal"
	selected_cup = -1
	start_panel.visible = false
	result_panel.visible = false
	_update_hud()
	_begin_round()


func _show_results() -> void:
	menu.trigger.hide()
	result_panel.visible = true
	if successful_rounds == 0:
		result_text_label.text = "연속 성공 0회\n랭킹에 기록되지 않습니다."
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
	return "%.4f%%" % percentage


func _update_hud() -> void:
	if not is_instance_valid(streak_label):
		return
	streak_label.text = "연속 성공  %d회" % successful_rounds
	if successful_rounds == 0:
		chance_label.text = "첫 선택 정답 확률  50.0000%"
	else:
		chance_label.text = "누적 성공 확률  %s" % _format_probability()


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	var root := Control.new()
	root.name = "Overlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = UI_FONT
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
	chance_label = _make_label("첫 선택 정답 확률  50.0000%", 16, Color(0.28, 0.38, 0.31))
	chance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_bar.add_child(chance_label)
	music_button = menu.add_sound("BGM ON" if music_enabled else "BGM OFF", _toggle_music)
	effects_button = menu.add_sound("Effect ON" if effects_enabled else "Effect OFF", _toggle_effects)
	menu.continued.connect(_sync_music)

	message_label = _make_label("컵 하나에는 간식이 숨어 있어요.", 17, Color(0.27, 0.35, 0.30))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.anchor_left = 0.08
	message_label.anchor_top = 0.92
	message_label.anchor_right = 0.92
	message_label.anchor_bottom = 0.995
	message_label.add_theme_color_override("font_color", Color("fff5da"))
	message_label.add_theme_color_override("font_outline_color", Color("552a18"))
	message_label.add_theme_constant_override("outline_size", 5)
	root.add_child(message_label)

	start_panel = _make_panel(root, "StartPanel", Vector2(440.0, 245.0))
	var start_box := VBoxContainer.new()
	start_box.alignment = BoxContainer.ALIGNMENT_CENTER
	start_box.add_theme_constant_override("separation", 13)
	start_panel.add_child(start_box)
	var title := _make_label("당신의 운빨을 증명하라!", 28, Color(0.15, 0.23, 0.19))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(title)
	var intro := _make_label("컵 두 개 중 하나에 간식이 있어요.\n맞히면 꼬맹이가 먹고 다음 라운드로!", 15, Color(0.38, 0.45, 0.40))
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
	var origin: Vector2 = layout["offset"]
	var zoom: float = layout["scale"] * ART_SCALE
	draw_set_transform(origin, 0.0, Vector2.ONE * zoom)
	draw_texture(ART["background"], Vector2.ZERO)
	draw_texture(ART["clock_face"], Vector2(1406, 111))
	var now := Time.get_time_dict_from_system()
	var minutes := float(now.minute)
	var hours := float(int(now.hour) % 12) + minutes / 60.0
	var pivot := origin + Vector2(1502, 207) * zoom
	draw_set_transform(pivot, TAU * hours / 12.0, Vector2.ONE * zoom)
	draw_texture(ART["clock_hour"], Vector2(-13, -74))
	draw_set_transform(pivot, TAU * minutes / 60.0, Vector2.ONE * zoom)
	draw_texture(ART["clock_minute"], Vector2(-13, -74))
	draw_set_transform(origin, 0.0, Vector2.ONE * zoom)
	draw_texture_rect(ART["chair"], Rect2(468, 378, 720, 270), false)
	_draw_dog()
	draw_texture(ART["table"], Vector2(0, 617))
	if phase != "ready":
		_draw_tray_and_cups(origin, zoom)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Separate poses share the same muzzle position as the snack arrives.
const HEART := [
	"01100110", "12211221", "12322221", "12222221",
	"01222210", "00122100", "00011000"
]


func _happy_offset() -> Vector2:
	var beat := floorf(phase_time * 16.0) / 16.0
	return Vector2(636, 36 - 6 * roundf(4.0 * absf(sin(beat * 8.0))))


func _draw_heart(start: Vector2, delay: float, drift: float) -> void:
	var t := (phase_time - delay) / 0.60
	if t < 0.0 or t >= 1.0:
		return
	var step := floorf(t * 10.0)
	var px := 4 if step == 0 or step >= 8 else (12 if step == 1 else 9)
	var corner := start + Vector2(drift * step, -12 * step) - Vector2(4, 3.5) * px
	var palette := [Color.TRANSPARENT, Color("93243f"), Color("ff486b"), Color("fff1de")]
	for row in range(HEART.size()):
		for col in range(8):
			var shade := int(HEART[row][col])
			if shade > 0:
				draw_rect(Rect2((corner + Vector2(col, row) * px).round(), Vector2.ONE * px), palette[shade])


func _draw_sparkle(star: Texture2D, center: Vector2, offset: float) -> void:
	# A quick glint followed by a slower fade, independent of round transitions.
	var cycle := fmod(sparkle_time / SPARKLE_PERIOD + offset, 1.0)
	var pulse := smoothstep(0.0, 0.16, cycle) * (1.0 - smoothstep(0.16, 0.54, cycle))
	var size := (star.get_size() * lerpf(0.56, 1.24, pulse) / 2.0).round() * 2.0
	var light := 1.0 + 0.42 * pulse
	var tint := Color(light, light, light, lerpf(0.38, 1.0, pulse))
	draw_texture_rect(star, Rect2(center - size * 0.5, size), false, tint)


func _draw_dog() -> void:
	if dog_mood == "happy" and phase == "nibble":
		if phase_time >= 0.10 and phase_time < 0.83:
			draw_texture(ART["dog_happy"], _happy_offset())
		else:
			draw_texture(ART["dog"], Vector2(633, 59))
		_draw_heart(Vector2(589, 314), 0.10, -6)
		_draw_heart(Vector2(1124, 334), 0.22, 6)
		_draw_heart(Vector2(681, 410), 0.34, -9)
	elif dog_mood == "sad":
		var t := 3.0 if phase == "game_over" else phase_time
		var drop := 6.0 * roundf(10.0 * smoothstep(0.0, 1.1, t))
		var shake := 0.0
		if t > 1.1 and t < 2.9:
			shake = 6.0 * roundf(sin(t * 17.0))
		var pos := Vector2(600 + shake, 192 + drop)
		draw_texture(ART["dog_sad"], pos)
		for side in range(2):
			var elapsed := t - 0.70 - side * 0.37
			if elapsed < 0.0 or t >= 2.95:
				continue
			var fall := floorf(fmod(elapsed, 1.0) * 12.0)
			if fall < 9.0:
				var eye := Vector2(132, 180) if side == 0 else Vector2(306, 198)
				var tear := pos + eye + Vector2(0, 12 * fall)
				draw_rect(Rect2(tear, Vector2(12, 24)), Color("5fb2e4"))
				draw_rect(Rect2(tear + Vector2(-6, 12), Vector2(24, 12)), Color("5fb2e4"))
				draw_rect(Rect2(tear + Vector2(0, 6), Vector2(6, 12)), Color.WHITE)
	else:
		_draw_sparkle(ART["sparkle_0"], Vector2(573, 185), 0.0)
		_draw_sparkle(ART["sparkle_1"], Vector2(1122, 236), 0.5)
		draw_texture(ART["dog"], Vector2(633, 59))


func _draw_tray_and_cups(origin: Vector2, zoom: float) -> void:
	var dx := (tray_position.x - DESIGN_SIZE.x / 2.0) / ART_SCALE
	draw_texture_rect(ART["tray"], Rect2(286 + dx, 662, 1084, 206), false)
	var snack := Vector2(_cup_center(snack_cup).x / ART_SCALE - 16, 770)
	# Draw the treat behind the lifting cup, only on a correct pick.
	if phase == "opening" and selected_cup == snack_cup:
		draw_texture_rect(ART["chew"], Rect2(snack - Vector2(70, 36.5), Vector2(140, 73)), false)
	for index in range(2):
		var key := "cup_red" if index == 0 else "cup_blue"
		var center := _cup_center(index) / ART_SCALE
		if index != selected_cup:
			draw_texture(ART[key], center - Vector2(172, 131))
		elif phase == "opening":
			var t := clampf(phase_time / OPEN_DURATION, 0.0, 1.0)
			var side := -1.0 if index == 0 else 1.0
			var lift := smoothstep(0.0, 0.86, t)
			var angle := side * deg_to_rad(17.0) * smoothstep(0.0, 0.68, t)
			var pivot := center + Vector2(side * 92.0 * lift, -196.0 * lift)
			var opacity := 1.0 - smoothstep(0.62, 1.0, t)
			draw_set_transform(origin + pivot * zoom, angle, Vector2.ONE * zoom)
			draw_texture(ART[key], Vector2(-172, -131), Color(1, 1, 1, opacity))
			draw_set_transform(origin, 0.0, Vector2.ONE * zoom)
	if phase == "nibble" and phase_time < 0.82:
		var t := clampf((phase_time - 0.18) / 0.60, 0.0, 1.0)
		snack = snack.lerp(_happy_offset() + Vector2(156, 444), t)
		snack.y -= sin(t * PI) * 96.0
		var size := Vector2(140, 73) * (1.0 - 0.55 * t)
		draw_texture_rect(ART["chew"], Rect2(snack - size / 2.0, size), false)

func _abandon() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'luck-proof-abandon'}, window.location.origin);")
