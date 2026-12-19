extends CanvasLayer

signal tick
signal suspended
var shared := false
var title := Label.new()

func _process(_delta: float) -> void:
	if shared:
		tick.emit()

signal continued
signal abandoned

var trigger := Button.new()
var shade := ColorRect.new()
var sounds := HBoxContainer.new()
var resume := Button.new()
var give_up := Button.new()
var ink := Color("233c35")
var paper := Color("fffcf2")
var accent := Color("ffd269")
var face: Font

func _style(fill: Color, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(10)
	return style

func _button(b: Button, caption: String, fill: Color, text_color: Color, size: int) -> void:
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", face)
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "pressed"]:
		var color := fill
		if state == "hover":
			color = fill.lightened(0.09)
		elif state == "pressed":
			color = fill.darkened(0.12)
		b.add_theme_stylebox_override(state, _style(color))
		b.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", text_color)

func setup(font: Font, anchor: float, offset: Vector2, neon := false) -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	face = font
	if neon:
		ink = Color("091329")
		paper = Color("e6f2ff")
		accent = Color("55ffe1")
	add_child(trigger)
	_button(trigger, "일시정지", ink, accent, 22)
	trigger.anchor_left = anchor
	trigger.anchor_right = anchor
	trigger.offset_left = offset.x
	trigger.offset_top = offset.y
	trigger.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	trigger.size = Vector2(126, 60)
	trigger.hide()
	trigger.pressed.connect(_pause)

	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("071227b8")
	shade.hide()
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var style := _style(paper, 26)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	stack.custom_minimum_size.x = 368
	stack.add_theme_constant_override("separation", 16)
	title.text = "일시정지"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", face)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", ink)
	stack.add_child(title)
	stack.add_child(sounds)
	sounds.add_theme_constant_override("separation", 12)
	sounds.hide()
	stack.add_child(resume)
	_button(resume, "게임 재개", accent, ink, 26)
	resume.pressed.connect(_resume)
	stack.add_child(give_up)
	_button(give_up, "게임 포기", ink, paper, 23)
	give_up.pressed.connect(_abandon)
	var note := Label.new()
	note.text = "포기하면 기록이 저장되지 않아요."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_override("font", face)
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color(ink, 0.76))
	stack.add_child(note)

func add_sound(caption: String, toggle: Callable) -> Button:
	var button := Button.new()
	sounds.add_child(button)
	sounds.show()
	_button(button, caption, ink.lerp(paper, 0.86), ink, 21)
	button.pressed.connect(toggle)
	return button

func covers(event: InputEvent) -> bool:
	if shade.visible:
		return true
	if trigger.visible and (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return trigger.get_global_rect().has_point(event.position)
	return false

func _pause() -> void:
	if shared:
		suspended.emit()
		return
	trigger.hide()
	shade.show()
	get_tree().paused = true
	suspended.emit()

func _resume() -> void:
	if shared:
		continued.emit()
		return
	shade.hide()
	trigger.show()
	get_tree().paused = false
	continued.emit()

func _abandon() -> void:
	var tree := get_tree()
	abandoned.emit()
	tree.paused = false
	tree.reload_current_scene()
