extends Node2D

const FIELD_LEFT := 72.0
const FIELD_RIGHT := 648.0
const FIELD_TOP := 188.0
const FIELD_BOTTOM := 886.0
const DANGER_LINE := 196.0
const FruitVisual := preload("res://scripts/fruit_visual.gd")
const FRUIT_RADII := FruitVisual.RADII
const COLLISION_RADIUS_SCALE := 0.92
const FRUIT_NAMES := ["체리", "딸기", "포도", "한라봉", "감", "사과", "배", "복숭아", "파인애플", "멜론", "수박"]
const FRUIT_COLORS := ["e75260", "f36b73", "7652a8", "f5a43b", "ef7138", "d84d4e", "97b95d", "f5a6a0", "eac846", "73b85a", "329d58"]
const MERGE_SCORES := [0, 1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 66]
const DROP_LIMIT := 5
const UI_FONT := preload("res://fonts/Cafe24Ssurround-v2.0.ttf")
const MERGE_INTERVAL := 0.1
const DROP_STABLE_TIME := 0.35
const STABLE_LINEAR_SPEED := 12.0
const STABLE_ANGULAR_SPEED := 0.35

var rng := RandomNumberGenerator.new()
var fruit_material := PhysicsMaterial.new()
var score := 0
var best_score := 0
var dropped_count := 0
var next_level := 0
var current_x := 360.0
var game_started := false
var game_over := false
var touch_aiming := false
var touch_index := -1
var danger_time := 0.0
var merge_queue: Array[Array] = []
var merge_cooldown := 0.0
var active_drop: RigidBody2D
var drop_stable_time := 0.0
var last_viewport_size := Vector2.ZERO
var fruits: Array[RigidBody2D] = []
var preview_visual: Node2D
var hud: CanvasLayer
var score_label: Label
var next_label: Label
var hint_label: Label
var overlay: PanelContainer
var overlay_title: Label
var overlay_text: Label
var start_button: Button


var menu := preload("res://pause_menu.gd").new()

const AUDIO_SETTINGS := "user://fruit_audio.cfg"
const FLOOR_SOUND := preload("res://audio/floor.wav")
const TAP_SOUND := preload("res://audio/tap.wav")
var audio_config := ConfigFile.new()
var music := AudioStreamPlayer.new()
var impact := AudioStreamPlayer.new()
var splash := AudioStreamPlayer.new()
var music_enabled := true
var effects_enabled := true
var music_button: Button
var effects_button: Button
var impact_delay := 0.0

func _setup_audio() -> void:
	if audio_config.load(AUDIO_SETTINGS) == OK:
		music_enabled = audio_config.get_value("audio", "music", true)
		effects_enabled = audio_config.get_value("audio", "effects", true)
	for player in [music, impact, splash]:
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(player)
	music.stream = preload("res://audio/citrus.wav")
	music.volume_db = -15.0
	splash.stream = preload("res://audio/splash.wav")
	splash.max_polyphony = 3
	splash.volume_db = -8.0
	music_button = menu.add_sound("BGM ON" if music_enabled else "BGM OFF", _toggle_music)
	effects_button = menu.add_sound("Effect ON" if effects_enabled else "Effect OFF", _toggle_effects)
	menu.continued.connect(_sync_music)

func _toggle_music() -> void:
	music_enabled = not music_enabled
	music_button.text = "BGM ON" if music_enabled else "BGM OFF"
	audio_config.set_value("audio", "music", music_enabled)
	audio_config.save(AUDIO_SETTINGS)

func _sync_music() -> void:
	if not music_enabled:
		music.stop()
	elif not music.playing:
		music.play()

func _toggle_effects() -> void:
	effects_enabled = not effects_enabled
	effects_button.text = "Effect ON" if effects_enabled else "Effect OFF"
	audio_config.set_value("audio", "effects", effects_enabled)
	audio_config.save(AUDIO_SETTINGS)
	if not effects_enabled:
		impact.stop()
		splash.stop()

func _play_impact(source: RigidBody2D, other: Node) -> void:
	if not effects_enabled or impact_delay > 0.0:
		return
	var speed := source.linear_velocity.length()
	var floor_hit := false
	if other is StaticBody2D:
		floor_hit = other.position.y == FIELD_BOTTOM
		speed = absf(source.linear_velocity.y if floor_hit else source.linear_velocity.x)
	elif other is RigidBody2D:
		speed = (source.linear_velocity - other.linear_velocity).length()
	# Contact events can arrive after the physics solver has slowed the fruit.
	if speed < 32.0 and source.get_meta("settled", false) and other.get_meta("settled", true):
		return
	impact_delay = 0.105
	impact.stream = FLOOR_SOUND if floor_hit else TAP_SOUND
	impact.volume_db = -14.0 + clampf(speed / 180.0, 0.0, 1.0) * 6.0
	impact.pitch_scale = 1.08 - 0.025 * int(source.get_meta("level"))
	impact.play()


func _ready() -> void:
	add_child(menu)
	menu.setup(UI_FONT, 0.5, Vector2(-63, 16))
	menu.abandoned.connect(_abandon)
	menu.suspended.connect(_cancel_aim)
	_setup_audio()
	fruit_material.bounce = 0.15
	rng.randomize()
	_layout_world()
	_build_field()
	_build_ui()
	preview_visual = Node2D.new()
	preview_visual.set_script(FruitVisual)
	preview_visual.set_meta("level", next_level)
	preview_visual.position = Vector2(current_x, 148.0)
	add_child(preview_visual)
	preview_visual.visible = false
	_reset_round()
	queue_redraw()


func _process(delta: float) -> void:
	_layout_world()
	if not game_started or game_over:
		return
	impact_delay = maxf(0.0, impact_delay - delta)
	_update_merges(delta)
	_update_drop_lock(delta)
	var in_danger := false
	for fruit in fruits:
		if is_instance_valid(fruit) and fruit.get_meta("settled", false) and fruit.global_position.y - _radius(fruit.get_meta("level", 0)) < DANGER_LINE:
			in_danger = true
			break
	# Let queued merges settle before deciding whether the stack is too high.
	if not merge_queue.is_empty() or merge_cooldown > 0.0:
		queue_redraw()
		return
	if in_danger:
		danger_time += delta
	else:
		danger_time = 0.0
	if danger_time >= 2.0:
		_end_game()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if menu.covers(event):
		return
	if not game_started or game_over:
		return
	if event is InputEventMouseMotion:
		current_x = clampf(get_local_mouse_position().x, FIELD_LEFT + _radius(next_level), FIELD_RIGHT - _radius(next_level))
		_update_preview()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_drop_fruit(clampf(get_local_mouse_position().x, FIELD_LEFT + _radius(next_level), FIELD_RIGHT - _radius(next_level)))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and touch_aiming:
		_finish_touch_aim()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if is_instance_valid(active_drop):
				return
			touch_aiming = true
			touch_index = event.index
			_set_touch_aim(event.position)
		elif touch_aiming:
			_set_touch_aim(event.position)
			_finish_touch_aim()
	elif event is InputEventScreenDrag and touch_aiming and event.index == touch_index:
		_set_touch_aim(event.position)


func _finish_touch_aim() -> void:
	if not touch_aiming:
		return
	touch_aiming = false
	touch_index = -1
	_drop_fruit(current_x)


func _set_touch_aim(screen_position: Vector2) -> void:
	var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * screen_position
	current_x = clampf(local_position.x, FIELD_LEFT + _radius(next_level), FIELD_RIGHT - _radius(next_level))
	_update_preview()
	queue_redraw()


func _update_drop_lock(delta: float) -> void:
	if not is_instance_valid(active_drop):
		if active_drop != null:
			_release_drop_lock()
		return
	if active_drop.get_meta("merging", false):
		drop_stable_time = 0.0
		return
	var is_stable := active_drop.linear_velocity.length() <= STABLE_LINEAR_SPEED \
		and absf(active_drop.angular_velocity) <= STABLE_ANGULAR_SPEED
	if is_stable:
		drop_stable_time += delta
		if drop_stable_time >= DROP_STABLE_TIME:
			_release_drop_lock()
	else:
		drop_stable_time = 0.0


func _release_drop_lock() -> void:
	active_drop = null
	drop_stable_time = 0.0
	if game_started and not game_over:
		preview_visual.visible = true
		hint_label.text = "다음 과일을 좌우로 옮긴 뒤 손을 떼세요."


func _layout_world() -> void:
	var viewport := get_viewport_rect().size
	if viewport == last_viewport_size:
		return
	last_viewport_size = viewport
	var scale_factor := minf(viewport.x / 720.0, viewport.y / 960.0)
	scale = Vector2.ONE * scale_factor
	position = (viewport - Vector2(720.0, 960.0) * scale_factor) * 0.5


func _build_field() -> void:
	var wall_color := Color("8e775d")
	_add_wall(Vector2(FIELD_LEFT, 540.0), Vector2(20.0, 760.0))
	_add_wall(Vector2(FIELD_RIGHT, 540.0), Vector2(20.0, 760.0))
	var floor_material := PhysicsMaterial.new()
	floor_material.bounce = 0.10
	_add_wall(Vector2(360.0, FIELD_BOTTOM), Vector2(596.0, 24.0), floor_material)
	var walls := get_children()
	for wall in walls:
		if wall is StaticBody2D:
			wall.modulate = wall_color


func _add_wall(position_value: Vector2, size_value: Vector2, wall_material: PhysicsMaterial = null) -> void:
	var body := StaticBody2D.new()
	body.physics_material_override = wall_material
	body.position = position_value
	var shape := RectangleShape2D.new()
	shape.size = size_value
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _build_ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var theme := Theme.new()
	theme.default_font = UI_FONT
	root.theme = theme

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28.0
	top.offset_top = 18.0
	top.offset_right = -28.0
	top.offset_bottom = 76.0
	root.add_child(top)
	var score_box := VBoxContainer.new()
	score_box.add_theme_constant_override("separation", 2)
	top.add_child(score_box)
	var score_caption := _label("SCORE", 16, Color("674421"))
	score_box.add_child(score_caption)
	score_label = _label("0", 31, Color("283d30"))
	score_box.add_child(score_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var next_box := VBoxContainer.new()
	next_box.alignment = BoxContainer.ALIGNMENT_CENTER
	next_box.add_theme_constant_override("separation", 2)
	top.add_child(next_box)
	var next_caption := _label("NEXT", 16, Color("674421"))
	next_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_box.add_child(next_caption)
	next_label = _label("", 23, Color("283d30"))
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_box.add_child(next_label)

	hint_label = _label("좌우로 조준한 뒤 클릭하거나 손을 떼면 과일이 떨어져요", 16, Color("503218"))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.anchor_left = 0.05
	hint_label.anchor_top = 0.94
	hint_label.anchor_right = 0.95
	hint_label.anchor_bottom = 0.99
	root.add_child(hint_label)

	overlay = PanelContainer.new()
	overlay.anchor_left = 0.5
	overlay.anchor_top = 0.5
	overlay.anchor_right = 0.5
	overlay.anchor_bottom = 0.5
	overlay.offset_left = -205
	overlay.offset_top = -145
	overlay.offset_right = 205
	overlay.offset_bottom = 145
	overlay.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(overlay)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 15)
	overlay.add_child(box)
	overlay_title = _label("수박게임", 29, Color("283d30"))
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(overlay_title)
	overlay_text = _label("같은 과일끼리 합쳐 더 큰 과일을 만드세요!\n과일이 위쪽 선을 넘으면 게임이 끝납니다.", 15, Color("60705e"))
	overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(overlay_text)
	start_button = Button.new()
	start_button.text = "게임 시작"
	start_button.custom_minimum_size = Vector2(245, 50)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.add_theme_font_size_override("font_size", 17)
	start_button.add_theme_color_override("font_color", Color("263b2d"))
	start_button.add_theme_stylebox_override("normal", _button_style(Color("f4c84c")))
	start_button.add_theme_stylebox_override("hover", _button_style(Color("f8d56d")))
	start_button.pressed.connect(_start_game)
	box.add_child(start_button)


func _label(text_value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fffdf5")
	style.border_color = Color("d5c89e")
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.content_margin_left = 25
	style.content_margin_right = 25
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(13)
	return style


func _reset_round() -> void:
	merge_queue.clear()
	merge_cooldown = 0.0
	for fruit in fruits:
		if is_instance_valid(fruit):
			fruit.queue_free()
	fruits.clear()
	active_drop = null
	drop_stable_time = 0.0
	touch_aiming = false
	touch_index = -1
	score = 0
	dropped_count = 0
	next_level = rng.randi_range(0, DROP_LIMIT - 1)
	current_x = 360.0
	danger_time = 0.0
	_update_hud()


func _start_game() -> void:
	menu.trigger.show()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'watermelon-start'}, window.location.origin);")
	_reset_round()
	impact_delay = 0.0
	_sync_music()
	game_started = true
	game_over = false
	overlay.visible = false
	start_button.text = "다시 도전"
	preview_visual.visible = true
	hint_label.text = "좌우로 조준한 뒤 클릭하거나 손을 떼면 과일이 떨어져요"
	queue_redraw()


func _drop_fruit(x: float) -> void:
	if is_instance_valid(active_drop):
		return
	var fruit := _make_fruit(next_level, Vector2(x, FIELD_TOP + _radius(next_level) + 4.0), false)
	fruit.set_meta("dropping", true)
	active_drop = fruit
	drop_stable_time = 0.0
	preview_visual.visible = false
	hint_label.text = "과일이 안정될 때까지 잠시 기다려 주세요."
	danger_time = 0.0
	dropped_count += 1
	next_level = rng.randi_range(0, DROP_LIMIT - 1)
	_update_preview()
	_update_hud()


func _make_fruit(level: int, at: Vector2, settled: bool) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = at
	body.mass = maxf(0.4, _radius(level) / 35.0)
	body.physics_material_override = fruit_material
	body.gravity_scale = 1.6
	body.linear_damp = 0.15
	body.angular_damp = 1.2
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	body.contact_monitor = true
	body.max_contacts_reported = 8
	body.set_meta("level", level)
	body.set_meta("settled", settled)
	body.set_meta("merging", false)
	var collider := CollisionShape2D.new()
	if level == 8:
		var pineapple_shape := ConvexPolygonShape2D.new()
		pineapple_shape.points = FruitVisual.pineapple_body_points(_radius(level))
		collider.shape = pineapple_shape
	else:
		var circle := CircleShape2D.new()
		circle.radius = _radius(level) * COLLISION_RADIUS_SCALE
		collider.shape = circle
	body.add_child(collider)
	if level == 3:
		var bump := CollisionShape2D.new()
		var bump_shape := CircleShape2D.new()
		bump_shape.radius = _radius(level) * FruitVisual.HALLABONG_BUMP_RADIUS
		bump.position = FruitVisual.HALLABONG_BUMP_CENTER * _radius(level)
		bump.shape = bump_shape
		body.add_child(bump)
	var visual := Node2D.new()
	visual.set_script(FruitVisual)
	visual.set_meta("level", level)
	body.add_child(visual)
	body.body_entered.connect(_on_fruit_contact.bind(body))
	add_child(body)
	fruits.append(body)
	return body


func _on_fruit_contact(other: Node, source: RigidBody2D) -> void:
	if not game_started or game_over or not is_instance_valid(source) or not is_instance_valid(other):
		return
	if other.get_meta("level", -1) != source.get_meta("level"):
		_play_impact(source, other)
	if not other is RigidBody2D or not other.has_meta("level"):
		source.set_meta("settled", true)
		return
	source.set_meta("settled", true)
	other.set_meta("settled", true)
	if int(source.get_meta("level")) != int(other.get_meta("level")):
		return
	if source.get_meta("merging", false) or other.get_meta("merging", false):
		return
	if source.get_instance_id() > other.get_instance_id():
		return
	source.set_meta("merging", true)
	other.set_meta("merging", true)
	# Keep waiting pairs together, without changing physics inside the contact callback.
	source.set_deferred("freeze", true)
	other.set_deferred("freeze", true)
	merge_queue.append([source, other])


func _update_merges(delta: float) -> void:
	merge_cooldown = maxf(0.0, merge_cooldown - delta)
	if merge_queue.is_empty() or merge_cooldown > 0.000001:
		return
	# At most one merge per rendered frame, even after a slow frame.
	var pair: Array = merge_queue.pop_front()
	_merge_fruits(pair[0], pair[1])
	merge_cooldown = MERGE_INTERVAL


func _merge_fruits(first: RigidBody2D, second: RigidBody2D) -> void:
	if not is_instance_valid(first) or not is_instance_valid(second):
		return
	if effects_enabled:
		impact_delay = 0.12
		splash.play()
	var old_level := int(first.get_meta("level"))
	var continues_active_drop := first == active_drop or second == active_drop
	var merge_position := (first.position + second.position) * 0.5
	fruits.erase(first)
	fruits.erase(second)
	first.queue_free()
	second.queue_free()
	var resulting_level := old_level + 1
	score += MERGE_SCORES[resulting_level]
	if resulting_level < FRUIT_RADII.size():
		var merged := _make_fruit(resulting_level, merge_position, true)
		merged.linear_velocity = Vector2(0.0, -38.0)
		merged.apply_torque_impulse(rng.randf_range(-8.0, 8.0))
		if continues_active_drop:
			active_drop = merged
			drop_stable_time = 0.0
	elif continues_active_drop:
		_release_drop_lock()
	_update_hud()
	queue_redraw()


func _update_hud() -> void:
	if not is_instance_valid(score_label):
		return
	score_label.text = str(score)
	next_label.text = FRUIT_NAMES[next_level]
	_update_preview()
	queue_redraw()


func _update_preview() -> void:
	if not is_instance_valid(preview_visual):
		return
	current_x = clampf(current_x, FIELD_LEFT + _radius(next_level), FIELD_RIGHT - _radius(next_level))
	preview_visual.position = Vector2(current_x, 148.0)
	preview_visual.set_meta("level", next_level)
	preview_visual.queue_redraw()


func _end_game() -> void:
	menu.trigger.hide()
	if game_over:
		return
	music.stop()
	game_over = true
	game_started = false
	active_drop = null
	drop_stable_time = 0.0
	preview_visual.visible = false
	best_score = maxi(best_score, score)
	for fruit in fruits:
		if is_instance_valid(fruit):
			fruit.freeze = true
	overlay.visible = true
	overlay_title.text = "게임 종료"
	overlay_text.text = "점수  %d점\n떨어뜨린 과일  %d개\n최고 기록  %d점" % [score, dropped_count, best_score]
	start_button.text = "다시 도전"
	hint_label.text = "게임 종료! 다시 도전해 보세요."
	_send_result()
	queue_redraw()


func _send_result() -> void:
	if not OS.has_feature("web"):
		return
	var message := {"type": "watermelon-result", "score": score}
	JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin);" % JSON.stringify(message))


func _radius(level: int) -> float:
	return FRUIT_RADII[clampi(level, 0, FRUIT_RADII.size() - 1)]


func _draw_bin() -> void:
	# Front edges meet the inner faces of the two walls and the floor.
	var left := FIELD_LEFT + 10.0
	var right := FIELD_RIGHT - 10.0
	var bottom := FIELD_BOTTOM - 12.0
	var lip := FIELD_TOP - 8.0
	var back := lip - 57.0
	var inset := 39.0
	var rim := Color("ffdf87")
	var inner := Rect2(left + inset, back, right - left - inset * 2, bottom - back - 55)
	var a := inner.position
	var b := Vector2(inner.end.x, back)
	var c := inner.end
	var d := Vector2(a.x, c.y)
	var tl := Vector2(left, lip)
	var tr := Vector2(right, lip)
	var bl := Vector2(left, bottom)
	var br := Vector2(right, bottom)

	# Soft contact shadow under the base.
	for i in range(4, 0, -1):
		draw_line(bl + Vector2(3, 12), br + Vector2(3, 12), Color("84441618"), 6.0 + i * 4, true)
	draw_rect(inner, Color("ffebba"))
	draw_colored_polygon(PackedVector2Array([tl, a, d, bl]), Color("e6c37a"))
	draw_colored_polygon(PackedVector2Array([b, tr, br, c]), Color("dfb96e"))
	draw_colored_polygon(PackedVector2Array([bl, d, c, br]), Color("f6d78b"))
	draw_line(d, c, Color("fff0bd"), 3.0, true)

	# Rounded golden rails leave the top open for the falling fruit.
	var rails := PackedVector2Array([tl, a, b, tr, br, bl])
	draw_polyline(rails, rim, 16.0, true)
	draw_line(bl, tl, rim, 16.0, true)
	for corner in rails:
		draw_circle(corner, 8.0, rim, true, -1.0, true)
	draw_line(a, b, Color("ffefae"), 5.0, true)
	draw_line(tl, tr, Color("f8d47c"), 16.0, true)
	draw_line(tl + Vector2(0, -5), tr + Vector2(0, -5), Color("fff2bb"), 4.0, true)
	draw_line(bl, br, Color("ffe59a"), 15.0, true)
	draw_line(tl + Vector2(-3, 15), tl + Vector2(-3, 90), Color("fff2bf"), 4.0, true)

	# Keep the actual loss threshold visible, brightening when fruit crosses it.
	var warning := Color("db884b").lerp(Color("eb5042"), clampf(danger_time * 3.0, 0.0, 1.0))
	draw_dashed_line(Vector2(left, DANGER_LINE), Vector2(right, DANGER_LINE), warning, 3.0, 12.0, true, true)


func _draw() -> void:
	var viewport := get_viewport_rect().size / scale
	var origin := -position / scale
	var bounds := Rect2(origin, viewport)
	var honey := Color("efb966")
	var caramel := Color("d79952")
	draw_polygon(PackedVector2Array([origin, Vector2(bounds.end.x, origin.y), bounds.end, Vector2(origin.x, bounds.end.y)]),
		PackedColorArray([honey, honey, caramel, caramel]))
	_draw_bin()

	if game_started and not game_over and not is_instance_valid(active_drop):
		draw_line(Vector2(current_x, 125), Vector2(current_x, 174), Color("87957c"), 2.0, true)

func _abandon() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'watermelon-abandon'}, window.location.origin);")

func _cancel_aim() -> void:
	touch_aiming = false
	touch_index = -1
