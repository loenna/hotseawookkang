extends Node2D

const FONT := preload("res://fonts/Cafe24Ssurround-v2.0.ttf")
const FIELD := Rect2(18, 98, 684, 684)
const START := Rect2(185, 470, 350, 84)
enum TouchMode { STICK, ASSIST, DIRECT }
const MODE_NAMES := ["조이스틱", "보정 터치", "직접 터치"]
const MODE_ROW := Rect2(90, 576, 540, 78)
const PAD := Rect2(0, 800, 720, 280)
const STICK_RADIUS := 68.0
const DEAD_ZONE := 7.0
const MOVE_SPEED := 345.0
const TOUCH_OFFSET := 104.0
const AQUA := Color("55ffe1")
const ROSE := Color("ff537f")
const GOLD := Color("ffae46")
const VIOLET := Color("b78aff")
const INK := Color("090f24")
const FUSE := 0.95
const LANE_WARNING := 1.1
const BURST_START := 10.0
const LANE_START := 20.0
const STAR_START := 35.0
const STAR_COLOR := Color("ffec65")
const LANE_COLOR := Color("ff674f")
# Each pattern gives the directions for successive lanes.
const LANE_PATTERNS := [
	[Vector2.RIGHT], [Vector2.LEFT], [Vector2.DOWN], [Vector2.UP],
	[Vector2.RIGHT, Vector2.LEFT], [Vector2.DOWN, Vector2.UP],
]
var music_button: Button
const MUSIC_DB := -8.0
const SAVE := "user://dodge.cfg"

var state := "ready"
var player := FIELD.get_center()
var finger := -1
var touch_mode := TouchMode.ASSIST
var stick_origin := PAD.get_center()
var stick_axis := Vector2.ZERO
var elapsed := 0.0
var end_delay := 0.0
var best := 0
var clock := 0.0
var shot_timer := 0.0
var next_burst_at := BURST_START
var wave := 0
var star_introduced := false
var next_lane_at := LANE_START
var lane_fuse := 0.0
var lane_pool: Array[int] = []
var last_lane := -1
var lanes: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var charges: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var trail: Array[Vector2] = []
var config := ConfigFile.new()
var music := AudioStreamPlayer.new()
var music_enabled := true
var fade: Tween

var menu := preload("res://pause_menu.gd").new()

func _ready() -> void:
	add_child(menu)
	menu.setup(FONT, 1.0, Vector2(-144, 18), true)
	menu.abandoned.connect(_abandon)
	if config.load(SAVE) == OK:
		best = config.get_value("scores", "best", 0)

	var mobile := OS.has_feature("mobile")
	if OS.has_feature("web"):
		mobile = bool(JavaScriptBridge.eval("window.matchMedia('(pointer: coarse)').matches || (navigator.maxTouchPoints > 0 && !window.matchMedia('(hover: hover)').matches)"))
	var default_mode := TouchMode.STICK if mobile else TouchMode.ASSIST
	if not mobile and not config.get_value("controls", "touch_assist", true):
		default_mode = TouchMode.DIRECT
	touch_mode = config.get_value("controls", "touch_mode", default_mode)
	_apply_touch_mode()
	music_enabled = config.get_value("audio", "enabled", true)
	music.stream = preload("res://audio/aftergrid.ogg")
	music.volume_db = MUSIC_DB
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(music)
	music_button = menu.add_sound("BGM ON" if music_enabled else "BGM OFF", _toggle_music)
	menu.suspended.connect(_release_pointer)
	menu.continued.connect(_sync_music)

func _toggle_music() -> void:
	music_enabled = not music_enabled
	config.set_value("audio", "enabled", music_enabled)
	config.save(SAVE)
	music_button.text = "BGM ON" if music_enabled else "BGM OFF"
	if not get_tree().paused:
		_sync_music()

func _sync_music() -> void:
	if not music_enabled:
		music.stop()
	elif state == "playing" and not music.playing:
		music.volume_db = MUSIC_DB
		music.play(fmod(elapsed, music.stream.get_length()))

func _start() -> void:
	menu.trigger.show()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'dodge-start'}, window.location.origin);")
	if fade:
		fade.kill()
	if music_enabled:
		music.volume_db = MUSIC_DB
		music.play(0.0)
	state = "playing"
	player = FIELD.get_center()
	_release_pointer()
	elapsed = 0.0
	shot_timer = 0.3
	next_burst_at = BURST_START
	wave = 0
	star_introduced = false
	next_lane_at = LANE_START
	lane_fuse = 0.0
	lane_pool.clear()
	last_lane = -1
	lanes.clear()
	bullets.clear()
	charges.clear()
	rings.clear()
	trail.clear()

func _apply_touch_mode() -> void:
	_release_pointer()
	get_window().content_scale_size = Vector2i(720, 1080 if touch_mode == TouchMode.STICK else 800)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type:'dodge-layout',stick:%s}, location.origin)" % str(touch_mode == TouchMode.STICK))
	queue_redraw()

func _release_pointer() -> void:
	finger = -1
	stick_origin = PAD.get_center()
	stick_axis = Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_pointer()

func _drag_stick(p: Vector2) -> void:
	var offset := p - stick_origin
	var strength := clampf((offset.length() - DEAD_ZONE) / (STICK_RADIUS - DEAD_ZONE), 0.0, 1.0)
	stick_axis = offset.normalized() * strength

func _draw_stick() -> void:
	draw_rect(PAD, Color("101b35"))
	draw_line(PAD.position, Vector2(PAD.end.x, PAD.position.y), Color("33496a"), 2)
	var center := stick_origin.clamp(PAD.position + Vector2.ONE * 116, PAD.end - Vector2.ONE * 116)
	var knob := center + stick_axis * STICK_RADIUS
	draw_circle(center, 103, Color(AQUA, 0.05), true, -1, true)
	draw_circle(center, 96, Color(AQUA, 0.45), false, 3, true)
	for i in 4:
		var d := Vector2.RIGHT.rotated(i * PI / 2)
		var tip := center + d * 83
		for sign_value in [-1.0, 1.0]:
			draw_line(tip, tip - 10 * d + d.orthogonal() * float(sign_value) * 10, AQUA, 3, true)
	draw_circle(knob, 46, Color(AQUA, 0.18), true, -1, true)
	draw_circle(knob, 35, AQUA, true, -1, true)
	draw_circle(knob, 25, Color("205975"), true, -1, true)
	if finger == -1:
		_text(944, "이 영역을 누르고", 22, Color("bed3f4"), 10, 235)
		_text(944, "원하는 쪽으로 밀기", 22, Color("bed3f4"), 475, 235)

func _touch_position(p: Vector2) -> Vector2:
	if touch_mode == TouchMode.ASSIST:
		p.y -= TOUCH_OFFSET
	return _clamp_pos(p)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and (not e.pressed or e.canceled):
		if finger == e.index:
			_release_pointer()
		return
	if menu.covers(e):
		return
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_M:
		_toggle_music()
		return
	var pressed_pointer: bool = (e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT)) and e.pressed
	if state != "playing":
		if end_delay > 0:
			return
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]:
			_start()
		elif pressed_pointer and MODE_ROW.has_point(e.position):
			touch_mode = floori((e.position.x - MODE_ROW.position.x) / 180.0)
			config.set_value("controls", "touch_mode", touch_mode)
			config.save(SAVE)
			_apply_touch_mode()
		elif pressed_pointer and START.has_point(e.position):
			_start()
		# Keep the starting touch active for the first drag.
		if state != "playing" or not (e is InputEventScreenTouch):
			return
	if e is InputEventScreenTouch:
		if finger != -1:
			return
		if touch_mode == TouchMode.STICK:
			if not PAD.has_point(e.position):
				return
			stick_origin = e.position
		else:
			player = _touch_position(e.position)
		finger = e.index
	elif e is InputEventScreenDrag and e.index == finger:
		if touch_mode == TouchMode.STICK:
			_drag_stick(e.position)
		else:
			player = _touch_position(e.position)
	elif finger == -1 and (e is InputEventMouseMotion or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)):
		player = _clamp_pos(e.position)

func _clamp_pos(p: Vector2) -> Vector2:
	return p.clamp(FIELD.position + Vector2.ONE * 14, FIELD.end - Vector2.ONE * 14)

func _finish() -> void:
	menu.trigger.hide()
	if music.playing:
		fade = create_tween()
		fade.tween_property(music, "volume_db", -48.0, 0.45)
		fade.tween_callback(music.stop)
	state = "over"
	end_delay = 0.5
	_release_pointer()
	var seconds := floori(elapsed)
	if seconds > best:
		best = seconds
		config.set_value("scores", "best", best)
		config.save(SAVE)
	if OS.has_feature("web"):
		var result := JSON.stringify({"type":"dodge-result", "score":seconds})
		JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin);" % result)

func _shoot(p: Vector2, velocity: Vector2, color: Color) -> void:
	bullets.append({"p":p, "v":velocity, "color":color})

func _incoming(difficulty: float) -> void:
	var side := Vector2.RIGHT.rotated(randi_range(0,3) * PI / 2)
	var p := FIELD.get_center() + side * 350 + side.orthogonal() * randf_range(-315,315)
	if p.distance_to(player) < 190:
		p -= side * 700
	var aim := player if randf() < 0.52 else FIELD.get_center() + Vector2(randf_range(-270,270),randf_range(-270,270))
	_shoot(p, p.direction_to(aim) * randf_range(138,190) * (1.0 + difficulty * 0.64), GOLD)

func _charge() -> void:
	var p := player + Vector2.from_angle(randf() * TAU) * 210
	p = p.clamp(Vector2(85,165),Vector2(635,715))
	if p.distance_to(player) < 115:
		p = FIELD.get_center().lerp(player, 0.25)
	var star := elapsed >= STAR_START and (not star_introduced or randf() < 1.0 / 3.0)
	if star:
		star_introduced = true
	var diagonal := not star and (wave % 2 == 0 if elapsed < LANE_START else randf() < 0.5)
	var color := STAR_COLOR if star else (ROSE if diagonal else VIOLET)
	var count := 8 if star else 4
	var directions := PackedVector2Array()
	for i in count:
		directions.append(Vector2.from_angle((PI / 4 if diagonal else 0.0) + TAU * i / count))
	charges.append({"p":p, "directions":directions, "color":color, "life":FUSE})
	wave += 1

func _explode(charge: Dictionary, speed: float) -> void:
	for direction: Vector2 in charge.directions:
		_shoot(charge.p, direction * speed, charge.color)
	rings.append({"p":charge.p,"color":charge.color,"life":0.28})

func _prepare_lanes() -> void:
	if lane_pool.is_empty():
		lane_pool.assign(range(LANE_PATTERNS.size()))
		lane_pool.shuffle()
		if lane_pool.back() == last_lane:
			var swap := randi_range(0, lane_pool.size() - 2)
			lane_pool[-1] = lane_pool[swap]
			lane_pool[swap] = last_lane
	last_lane = lane_pool.pop_back()
	var directions: Array = LANE_PATTERNS[last_lane]
	var across := Vector2.DOWN if directions[0].x != 0 else Vector2.RIGHT
	var count := mini(9 + floori(elapsed / 20.0), 13)
	var spacing := FIELD.size.x / count
	var offset := randf_range(-0.21, 0.21)
	var first := randi_range(0, directions.size() - 1)
	for i in count:
		var dir: Vector2 = directions[(first + i) % directions.size()]
		var point := FIELD.get_center() + across * ((i + 0.5 + offset) * spacing - FIELD.size.x / 2)
		lanes.append({"start":point - dir * FIELD.size.x / 2, "dir":dir, "speed_scale":2.0 if directions.size() == 1 else 1.0})
	lane_fuse = LANE_WARNING

func _update_lanes(delta: float, difficulty: float) -> void:
	if lanes.is_empty():
		if elapsed >= next_lane_at:
			_prepare_lanes()
			next_lane_at = elapsed + lerpf(5.4, 3.15, difficulty)
		return
	lane_fuse -= delta
	if lane_fuse <= 0:
		for lane in lanes:
			_shoot(lane.start, lane.dir * lerpf(184.0, 294.0, difficulty) * lane.speed_scale, LANE_COLOR)
		lanes.clear()

func _draw_lane_warning() -> void:
	var progress := 1.0 - lane_fuse / LANE_WARNING
	for lane in lanes:
		var start: Vector2 = lane.start
		var dir: Vector2 = lane.dir
		draw_line(start, start + dir * FIELD.size.x, Color(LANE_COLOR, 0.22 + 0.34 * progress), 3)
		var tip := start + dir * (24.0 + fmod(progress * 36.0, 18.0))
		for side in [-1.0, 1.0]:
			draw_line(tip, tip - dir * 13.0 + dir.orthogonal() * side * 10.0, LANE_COLOR, 5)

func _physics_process(delta: float) -> void:
	clock += delta
	queue_redraw()
	if state != "playing":
		end_delay = maxf(0, end_delay - delta)
		return
	var axis := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	axis += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)), int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if finger != -1 and touch_mode == TouchMode.STICK:
		player = _clamp_pos(player + stick_axis.normalized() * MOVE_SPEED * delta)
	elif axis != Vector2.ZERO and finger == -1:
		player = _clamp_pos(player + axis.normalized() * MOVE_SPEED * delta)
	trail.push_front(player)
	if trail.size() > 10:
		trail.pop_back()
	elapsed += delta
	var difficulty := minf(elapsed / 80.0, 1.0)
	_update_lanes(delta, difficulty)
	shot_timer -= delta
	if shot_timer <= 0:
		_incoming(difficulty)
		shot_timer = lerpf(0.50,0.11,difficulty)
	if elapsed >= next_burst_at or (elapsed >= STAR_START and not star_introduced):
		_charge()
		next_burst_at = elapsed + lerpf(2.35,0.70,difficulty)
	for c in charges:
		c.life -= delta
		if c.life <= 0:
			_explode(c, 195 + 100 * difficulty)
	charges = charges.filter(func(c): return c.life > 0)
	for ring in rings:
		ring.life -= delta
	rings = rings.filter(func(r): return r.life > 0)
	for i in range(bullets.size()-1,-1,-1):
		var b := bullets[i]
		b.p += b.v * delta
		if not FIELD.grow(12).has_point(b.p):
			bullets.remove_at(i)
		elif player.distance_squared_to(b.p) <= 16 * 16:
			_finish()
			return

func _text(y: float, value: String, size: int, color := Color.WHITE, x := 0.0, width := 720.0) -> void:
	draw_string(FONT,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER,width,size,color)

func _orb(p: Vector2, color: Color) -> void:
	draw_circle(p,19,Color(color,0.09))
	draw_circle(p,12,Color(color,0.25))
	draw_circle(p,8,color)
	draw_circle(p,4,Color("fff4da"))

func _pilot(p: Vector2) -> void:
	draw_circle(p,22,Color(AQUA,0.13))
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-18),p+Vector2(15,12),p+Vector2(0,7),p+Vector2(-15,12)]),AQUA)
	draw_circle(p,9,INK)
	draw_circle(p,6,Color.WHITE)

func _draw() -> void:
	draw_rect(FIELD,Color("111b36"))
	for i in range(1,19):
		var a := FIELD.position + Vector2(i*36,0)
		var b := FIELD.position + Vector2(0,i*36)
		draw_line(a,a+Vector2(0,684),Color("1b2947"),1.5)
		draw_line(b,b+Vector2(684,0),Color("1b2947"),1.5)
	draw_rect(FIELD,Color("394775"),false,3)
	for p in [FIELD.position,FIELD.end,Vector2(18,782),Vector2(702,98)]:
		var d: Vector2 = (FIELD.get_center()-p).sign()
		draw_line(p,p+Vector2(d.x*32,0),AQUA,5)
		draw_line(p,p+Vector2(0,d.y*32),AQUA,5)
	_text(58,"NEON  DODGE",27,AQUA,16,210)
	_text(66,"%d초" % floori(elapsed),46)
	_text(57,"최고 %d초" % best,21,Color("bdccee"),410,162)
	_draw_lane_warning()
	for c in charges:
		var f: float = c.life / FUSE
		for dir: Vector2 in c.directions:
			draw_line(c.p+dir*7,c.p+dir*40,c.color,6)
			draw_dashed_line(c.p+dir*44,c.p+dir*87,Color(c.color,0.52),3,7)
		draw_arc(c.p,14+f*28,0,TAU,48,Color.WHITE,2)
	for r in rings:
		draw_arc(r.p,70-200*r.life,0,TAU,48,Color(r.color,r.life/0.28),4)
	for i in trail.size():
		draw_circle(trail[i],9-i*0.8,Color(AQUA,0.16))
	for b in bullets:
		draw_line(b.p,b.p-b.v*0.1,Color(b.color,0.28),6)
		_orb(b.p,b.color)
	_pilot(player)
	if touch_mode == TouchMode.STICK:
		_draw_stick()
	if state == "playing":
		return
	var ready_screen := state == "ready"
	draw_rect(FIELD,Color(INK,0.78))
	if ready_screen:
		for i in 16:
			var angle := TAU*i/16 + clock*0.15
			_orb(Vector2(360,439)+Vector2(cos(angle)*306,sin(angle)*314),ROSE if i%2 else VIOLET)
		_pilot(Vector2(360,231+sin(clock*3)*6))
	_text(337,"네온 닷지" if ready_screen else "%d초 생존" % floori(elapsed),66)
	_text(401,"빛나는 탄을 피해 오래 살아남으세요!" if ready_screen else "최고 생존 기록  %d초" % best,26,AQUA)
	_text(446,"화살표는 발사 방향, 35초부터 8방향 폭발!",23,Color("ced7fc"))
	draw_rect(START,AQUA if end_delay <= 0 else Color("6a94a7"))
	_text(524,"게임 시작" if ready_screen else "다시 도전",32,INK)
	for i in MODE_NAMES.size():
		var rect := Rect2(MODE_ROW.position + Vector2(180 * i + 3, 0), Vector2(174, 78))
		var selected := touch_mode == i
		draw_rect(rect, AQUA if selected else INK)
		draw_rect(rect, AQUA if selected else Color("65799c"), false, 2)
		_text(624, MODE_NAMES[i], 24, INK if selected else Color.WHITE, rect.position.x, rect.size.x)
	_text(695,"터치 조작 선택  ·  PC는 마우스 또는 WASD",21,Color("b9c6e7"))

func _abandon() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type: 'dodge-abandon'}, window.location.origin);")
