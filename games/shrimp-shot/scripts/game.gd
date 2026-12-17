extends Node3D

const ROUND_SECONDS := 60.0
const GRAVITY := 9.8
const BAG_CENTER := Vector3(0.0, 1.10, -4.55)
const BAG_OPENING_Z := -4.42
const BAG_RADIUS := 0.55
const BAG_MOUTH_OFFSET_Z := 0.13
const SHRIMP_SCORE := 100
const BAG_BONUS := 500

var score := 0
var normal_hits := 0
var bags_completed := 0
var motion_clock := 0.0
var bag_center_current := BAG_CENTER
var previous_bag_center := BAG_CENTER
var bag_motion_offset := Vector3.ZERO
var time_shrimp_hits := 0
var bag_fill := 0
var normal_launches_since_time := 0
var time_shrimp_ready := false
var remaining_time := ROUND_SECONDS
var round_running := false
var accepting_shots := false
var dragging := false
var drag_start := Vector2.ZERO
var drag_current := Vector2.ZERO
var active_shots: Array[Dictionary] = []

var camera: Camera3D
var bag_body: MeshInstance3D
var bag_mouth: MeshInstance3D
var bag_inside: MeshInstance3D
var hud_layer: CanvasLayer
var timer_label: Label
var score_label: Label
var bag_label: Label
var message_label: Label
var aim_marker: Label
var start_panel: PanelContainer
var result_panel: PanelContainer
var result_text_label: Label

var menu := preload("res://pause_menu.gd").new()

func _ready() -> void:
	add_child(menu)
	menu.setup(preload("res://fonts/NotoSansKR-VF.ttf"), 0.5, Vector2(-63, 12))
	menu.abandoned.connect(_abandon)
	menu.suspended.connect(func(): dragging = false)
	_build_world()
	_build_hud()
	_update_hud()
	_update_aim_marker(Vector2.ZERO)

func _process(delta: float) -> void:
	if round_running:
		remaining_time = maxf(0.0, remaining_time - delta)
		timer_label.text = "TIME  %02d" % ceili(remaining_time)
		if remaining_time <= 0.0:
			round_running = false
			accepting_shots = false
			dragging = false
			aim_marker.visible = false
			message_label.text = "시간 종료! 날아가는 새우깡을 판정하고 있습니다."
	_update_bag_motion(delta)
	_update_aim_marker(drag_current - drag_start if dragging else Vector2.ZERO)
	_update_flying_shots(delta)
	if not round_running and remaining_time <= 0.0 and active_shots.is_empty() and not result_panel.visible:
		_show_results()

func _build_world() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3(0.0, 1.85, 6.0)
	camera.fov = 58.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.10, BAG_OPENING_Z), Vector3.UP)
	camera.current = true

	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.035, 0.055, 0.09)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.64, 0.72, 0.82)
	environment.ambient_light_energy = 0.72
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	sun.light_energy = 1.35
	add_child(sun)

	var floor := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30.0, 30.0)
	floor.mesh = floor_mesh
	floor.position = Vector3(0.0, -0.06, -3.0)
	floor.material_override = _make_material(Color(0.10, 0.15, 0.18), 0.92)
	add_child(floor)

	_make_backdrop()
	_make_bag()
	_make_launch_stand()

func _make_backdrop() -> void:
	var wall := MeshInstance3D.new()
	var wall_mesh := PlaneMesh.new()
	wall_mesh.size = Vector2(30.0, 12.0)
	wall.mesh = wall_mesh
	wall.position = Vector3(0.0, 5.8, -9.2)
	wall.material_override = _make_material(Color(0.08, 0.13, 0.16), 1.0)
	add_child(wall)

	for i in range(7):
		var post := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.07, 3.5, 0.07)
		post.mesh = mesh
		post.position = Vector3(-5.4 + i * 1.8, 1.72, -8.9)
		post.material_override = _make_material(Color(0.17, 0.25, 0.27), 0.85)
		add_child(post)

func _make_bag() -> void:
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.46
	body_mesh.bottom_radius = 0.72
	body_mesh.height = 0.92
	body_mesh.radial_segments = 32
	bag_body = MeshInstance3D.new()
	bag_body.name = "SnackBag"
	bag_body.mesh = body_mesh
	bag_body.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z - 0.42)
	bag_body.rotation.x = PI / 2.0
	bag_body.material_override = _make_material(Color(0.84, 0.34, 0.12), 0.64)
	add_child(bag_body)

	var inside_mesh := CylinderMesh.new()
	inside_mesh.top_radius = BAG_RADIUS * 0.92
	inside_mesh.bottom_radius = BAG_RADIUS * 0.92
	inside_mesh.height = 0.018
	bag_inside = MeshInstance3D.new()
	bag_inside.mesh = inside_mesh
	bag_inside.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z - 0.025)
	bag_inside.rotation.x = PI / 2.0
	bag_inside.material_override = _make_material(Color(0.13, 0.045, 0.025), 1.0)
	add_child(bag_inside)

	var mouth_mesh := TorusMesh.new()
	mouth_mesh.inner_radius = 0.52
	mouth_mesh.outer_radius = 0.65
	mouth_mesh.rings = 28
	mouth_mesh.ring_segments = 14
	bag_mouth = MeshInstance3D.new()
	bag_mouth.name = "BagOpening"
	bag_mouth.mesh = mouth_mesh
	bag_mouth.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z)
	bag_mouth.rotation.x = PI / 2.0
	var mouth_material := _make_material(Color(1.0, 0.73, 0.30), 0.36)
	mouth_material.emission_enabled = true
	mouth_material.emission = Color(0.30, 0.08, 0.015)
	bag_mouth.material_override = mouth_material
	add_child(bag_mouth)

func _update_bag_motion(delta: float) -> void:
	if not is_instance_valid(bag_body):
		return
	previous_bag_center = bag_center_current
	if round_running:
		motion_clock += delta

	var stage := bags_completed
	var speed_factor := 1.0 + minf(float(maxi(0, stage - 3)) * 0.12, 0.6)
	var offset := Vector3.ZERO
	if stage >= 1:
		offset.x = sin(motion_clock * 1.05 * speed_factor) * 0.95
	if stage >= 2:
		offset.y = sin(motion_clock * 0.78 * speed_factor) * 0.42
	if stage >= 3:
		offset.z = sin(motion_clock * 0.88 * speed_factor) * 0.62

	bag_motion_offset = offset
	bag_center_current = BAG_CENTER + offset
	bag_body.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z - 0.42) + offset
	bag_inside.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z - 0.025) + offset
	bag_mouth.position = Vector3(BAG_CENTER.x, BAG_CENTER.y, BAG_OPENING_Z) + offset

func _difficulty_name(completed_bags: int) -> String:
	if completed_bags <= 0:
		return "고정"
	if completed_bags == 1:
		return "좌우 이동"
	if completed_bags == 2:
		return "좌우 + 상하 이동"
	return "좌우 + 상하 + 앞뒤 이동"
func _make_launch_stand() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.42
	base_mesh.bottom_radius = 0.58
	base_mesh.height = 0.26
	base.mesh = base_mesh
	base.position = Vector3(0.0, 0.12, 4.75)
	base.material_override = _make_material(Color(0.20, 0.29, 0.29), 0.72, 0.25)
	add_child(base)

	var rail := MeshInstance3D.new()
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.18, 0.10, 1.25)
	rail.mesh = rail_mesh
	rail.position = Vector3(0.0, 0.30, 4.63)
	rail.material_override = _make_material(Color(0.84, 0.46, 0.22), 0.56, 0.08)
	add_child(rail)

func _make_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)

	var root := Control.new()
	root.name = "Overlay"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui_theme := Theme.new()
	ui_theme.default_font = load("res://fonts/NotoSansKR-VF.ttf")
	root.theme = ui_theme
	hud_layer.add_child(root)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 22.0
	top_bar.offset_top = 16.0
	top_bar.offset_right = -22.0
	top_bar.offset_bottom = 58.0
	top_bar.add_theme_constant_override("separation", 16)
	root.add_child(top_bar)

	timer_label = _make_label("TIME  60", 22)
	score_label = _make_label("SCORE  0", 22)
	bag_label = _make_label("BAG  0 / 10", 22)
	top_bar.add_child(timer_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)
	top_bar.add_child(score_label)
	top_bar.add_child(bag_label)

	message_label = _make_label("화면을 드래그해 조준하고 손을 놓아 발사하세요.", 17)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.anchor_left = 0.08
	message_label.anchor_right = 0.92
	message_label.anchor_top = 0.91
	message_label.anchor_bottom = 0.99
	root.add_child(message_label)

	aim_marker = _make_label("◎", 36)
	aim_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aim_marker.size = Vector2(52.0, 52.0)
	aim_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(aim_marker)

	start_panel = _make_panel(root, "StartPanel", Vector2(390.0, 290.0))
	var start_box := VBoxContainer.new()
	start_box.alignment = BoxContainer.ALIGNMENT_CENTER
	start_box.add_theme_constant_override("separation", 13)
	start_panel.add_child(start_box)
	var title := _make_label("SHRIMP SHOT", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(title)
	var intro := _make_label("60초 동안 새우깡을 봉지에 넣어보세요.", 15)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(intro)
	var controls := _make_label("드래그 방향으로 조준 · 거리로 속도 조절", 13)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_box.add_child(controls)
	var start_button := Button.new()
	start_button.text = "게임 시작"
	start_button.custom_minimum_size = Vector2(220.0, 48.0)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(_start_round)
	start_box.add_child(start_button)

	result_panel = _make_panel(root, "ResultPanel", Vector2(390.0, 310.0))
	result_panel.visible = false
	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 11)
	result_panel.add_child(result_box)
	var result_title := _make_label("TIME UP!", 32)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(result_title)
	var result_text := _make_label("", 17)
	result_text.name = "ResultText"
	result_text_label = result_text
	result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_box.add_child(result_text)
	var retry_button := Button.new()
	retry_button.text = "다시 하기"
	retry_button.custom_minimum_size = Vector2(220.0, 46.0)
	retry_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry_button.pressed.connect(_restart_round)
	result_box.add_child(retry_button)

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
	parent.add_child(panel)
	return panel

func _make_label(text_value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	return label

func _start_round() -> void:
	menu.trigger.show()
	remaining_time = ROUND_SECONDS
	round_running = true
	accepting_shots = true
	motion_clock = 0.0
	start_panel.visible = false
	result_panel.visible = false
	message_label.text = "드래그해 조준하고 손을 놓아 발사하세요."
	aim_marker.visible = true
	_update_aim_marker(Vector2.ZERO)
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if not accepting_shots:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_finish_drag(event.position)
	elif event is InputEventScreenDrag:
		if dragging:
			_update_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag(event.position)
		else:
			_finish_drag(event.position)
	elif event is InputEventMouseMotion and dragging:
		_update_drag(event.position)

func _begin_drag(position: Vector2) -> void:
	dragging = true
	drag_start = position
	drag_current = position
	_update_aim_marker(Vector2.ZERO)

func _update_drag(position: Vector2) -> void:
	drag_current = position
	_update_aim_marker(drag_current - drag_start)

func _finish_drag(position: Vector2) -> void:
	if not dragging:
		return
	dragging = false
	drag_current = position
	var delta := drag_current - drag_start
	if delta.length() < 10.0:
		message_label.text = "조준하려면 화면을 조금 더 드래그하세요."
		_update_aim_marker(Vector2.ZERO)
		return
	_fire_shrimp(delta)
	_update_aim_marker(Vector2.ZERO)

func _update_aim_marker(drag_delta: Vector2) -> void:
	if not is_instance_valid(aim_marker) or not is_instance_valid(camera):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var target_offset := _target_offset_for_drag(drag_delta, viewport_size)
	var target := Vector3(bag_center_current.x + target_offset.x, bag_center_current.y + target_offset.y, bag_center_current.z + BAG_MOUTH_OFFSET_Z)
	var screen_position := camera.unproject_position(target)
	aim_marker.position = screen_position - aim_marker.size * 0.5
	aim_marker.visible = accepting_shots or dragging
	if time_shrimp_ready:
		aim_marker.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
	else:
		aim_marker.add_theme_color_override("font_color", Color(0.58, 0.91, 0.82))

func _target_offset_for_drag(drag_delta: Vector2, viewport_size: Vector2) -> Vector2:
	var width := maxf(viewport_size.x, 1.0)
	var height := maxf(viewport_size.y, 1.0)
	return Vector2(
		clampf(drag_delta.x / width * 2.6, -1.3, 1.3),
		clampf(drag_delta.y / height * 2.2, 0.0, 1.1)
	)

func _fire_shrimp(drag_delta: Vector2) -> void:
	var special := time_shrimp_ready
	if special:
		time_shrimp_ready = false
		normal_launches_since_time = 0
	else:
		normal_launches_since_time += 1
		if normal_launches_since_time >= 8:
			time_shrimp_ready = true

	var viewport_size := get_viewport().get_visible_rect().size
	var target_offset := _target_offset_for_drag(drag_delta, viewport_size)
	var origin := Vector3(0.0, 1.42, 5.55)
	var speed := lerpf(8.0, 18.0, clampf(drag_delta.length() / 420.0, 0.0, 1.0))
	var opening_z := bag_center_current.z + BAG_MOUTH_OFFSET_Z
	var travel_time := (origin.z - opening_z) / speed
	var target_x := bag_center_current.x + target_offset.x
	var target_y := bag_center_current.y + target_offset.y
	var velocity_x := (target_x - origin.x) / travel_time
	var velocity_y := (target_y - origin.y + 0.5 * GRAVITY * travel_time * travel_time) / travel_time

	var shrimp := MeshInstance3D.new()
	shrimp.name = "TimeShrimp" if special else "Shrimp"
	var shrimp_mesh := CapsuleMesh.new()
	shrimp_mesh.radius = 0.085
	shrimp_mesh.height = 0.32
	shrimp.mesh = shrimp_mesh
	shrimp.position = origin
	shrimp.rotation.x = PI / 2.0
	shrimp.material_override = _make_material(Color(1.0, 0.76, 0.18) if special else Color(0.97, 0.44, 0.17), 0.32, 0.38 if special else 0.06)
	add_child(shrimp)

	active_shots.append({
		"node": shrimp,
		"velocity": Vector3(velocity_x, velocity_y, -speed),
		"previous_position": origin,
		"special": special
	})
	message_label.text = "TIME SHRIMP! 봉지에 넣으면 10초 추가!" if special else "새우깡 발사!"
	_update_aim_marker(Vector2.ZERO)

func _update_flying_shots(delta: float) -> void:
	for index in range(active_shots.size() - 1, -1, -1):
		var shot: Dictionary = active_shots[index]
		var shrimp: MeshInstance3D = shot["node"]
		var velocity: Vector3 = shot["velocity"]
		var previous_position: Vector3 = shot["previous_position"]
		velocity.y -= GRAVITY * delta
		var current_position := previous_position + velocity * delta
		shrimp.position = current_position
		shot["velocity"] = velocity
		shot["previous_position"] = current_position
		active_shots[index] = shot

		var previous_relative_z := previous_position.z - (previous_bag_center.z + BAG_MOUTH_OFFSET_Z)
		var current_relative_z := current_position.z - (bag_center_current.z + BAG_MOUTH_OFFSET_Z)
		if previous_relative_z > 0.0 and current_relative_z <= 0.0:
			var fraction := inverse_lerp(previous_relative_z, current_relative_z, 0.0)
			var crossing_position := previous_position.lerp(current_position, fraction)
			var crossing_bag_center := previous_bag_center.lerp(bag_center_current, fraction)
			_resolve_shot(index, crossing_position, crossing_bag_center)
		elif current_position.y < -3.0 or current_position.z < -16.0:
			_remove_shot(index)

func _resolve_shot(index: int, crossing_position: Vector3, crossing_bag_center: Vector3) -> void:
	var shot: Dictionary = active_shots[index]
	var special: bool = shot["special"]
	var radius := BAG_RADIUS * _bag_scale()
	var inside := absf(crossing_position.x - crossing_bag_center.x) <= radius * 0.88 and absf(crossing_position.y - crossing_bag_center.y) <= radius * 0.66
	if inside:
		if special:
			remaining_time += 10.0
			time_shrimp_hits += 1
			message_label.text = "TIME +10 SEC"
		else:
			score += SHRIMP_SCORE
			normal_hits += 1
			bag_fill += 1
			message_label.text = "+100  성공!"
			if bag_fill >= 10:
				bag_fill = 0
				bags_completed += 1
				score += BAG_BONUS
				motion_clock = 0.0
				_update_bag_motion(0.0)
				message_label.text = "봉지 완성! +500 · LV %d: %s" % [bags_completed + 1, _difficulty_name(bags_completed)]
				_update_bag_size()
	else:
		message_label.text = "빗나갔습니다. 다시 조준해보세요."
	_update_hud()
	_remove_shot(index)

func _remove_shot(index: int) -> void:
	var shot: Dictionary = active_shots[index]
	var shrimp: Node3D = shot["node"]
	if is_instance_valid(shrimp):
		shrimp.queue_free()
	active_shots.remove_at(index)

func _bag_scale() -> float:
	return maxf(0.60, 1.0 - float(bags_completed) * 0.10)

func _update_bag_size() -> void:
	var amount := _bag_scale()
	bag_body.scale = Vector3.ONE * amount
	bag_mouth.scale = Vector3.ONE * amount
	bag_inside.scale = Vector3.ONE * amount

func _update_hud() -> void:
	if not is_instance_valid(score_label):
		return
	score_label.text = "SCORE  %d" % score
	bag_label.text = "BAG  %d / 10   LV %d" % [bag_fill, bags_completed + 1]
	timer_label.text = "TIME  %02d" % ceili(remaining_time)

func _show_results() -> void:
	menu.trigger.hide()
	accepting_shots = false
	aim_marker.visible = false
	result_panel.visible = true
	result_text_label.text = "점수  %d\n일반 새우깡  %d개\n완성한 봉지  %d개\nTIME SHRIMP  %d개" % [score, normal_hits, bags_completed, time_shrimp_hits]
	_send_result_to_site()

func _send_result_to_site() -> void:
	if not OS.has_feature("web"):
		return
	var result := {
		"type": "shrimp-shot-result",
		"score": score,
		"normalHits": normal_hits,
		"bagsCompleted": bags_completed,
		"timeShrimpHits": time_shrimp_hits,
	}
	JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin);" % JSON.stringify(result))

func _restart_round() -> void:
	menu.trigger.show()
	for shot in active_shots:
		var shrimp: Node3D = shot["node"]
		if is_instance_valid(shrimp):
			shrimp.queue_free()
	active_shots.clear()
	score = 0
	normal_hits = 0
	bags_completed = 0
	motion_clock = 0.0
	bag_center_current = BAG_CENTER
	previous_bag_center = BAG_CENTER
	bag_motion_offset = Vector3.ZERO
	time_shrimp_hits = 0
	bag_fill = 0
	normal_launches_since_time = 0
	time_shrimp_ready = false
	remaining_time = ROUND_SECONDS
	round_running = true
	accepting_shots = true
	result_panel.visible = false
	bag_body.scale = Vector3.ONE
	bag_mouth.scale = Vector3.ONE
	bag_inside.scale = Vector3.ONE
	_update_bag_motion(0.0)
	message_label.text = "드래그해 조준하고 손을 놓아 발사하세요."
	_update_hud()
	_update_aim_marker(Vector2.ZERO)

func _abandon() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'shrimp-shot-abandon'}, window.location.origin);")
