extends Node2D

const FONT := preload("res://fonts/Cafe24Ssurround-v2.0.ttf")
const BOARD := Rect2(27, 168, 810, 810)
const GRID_STEP := BOARD.size.x / 13.5
const GRID_ORIGIN := BOARD.position + Vector2.ONE * GRID_STEP * 0.75
const R := 23.0
const TOSS_DURATION := 1.25
const TOSS_HOLD := 1.0
const TURN_SECONDS := 30.0
const MAX_PULL := 146.0
const BASE_PERIOD := 1.8
const MAX_SPREAD := 46.0
const MAX_SPEED := 1310.0
const DRAG := 790.0
const AI_BUTTON := Rect2(188, 604, 235, 78)
const MATCH_BUTTON := Rect2(441, 604, 235, 78)
const WAIT_BUTTON := Rect2(252, 604, 360, 78)
const RETRY_BUTTON := AI_BUTTON
const HOME_BUTTON := MATCH_BUTTON
const GOLD := Color("ffd06d")
const MINT := Color("86efc7")
const CREAM := Color("fff6db")
const INK := Color("102e2b")
const RED := Color("d94c33")
const DARK := Color("182029")
const LIGHT := Color("fff9e9")
const STEP := 1.0 / 120.0

class Stone:
	var pos: Vector2
	var vel := Vector2.ZERO
	var is_bot: bool
	func _init(at: Vector2, bot_owned: bool):
		pos = at
		is_bot = bot_owned

enum Phase { READY, TOSS, HUMAN, BOT, MOVING, RESULT, WAIT, SYNC }
var phase := Phase.READY
var stones: Array[Stone] = []
var selected: Stone
var opponent_pick := -1
var pointer := -1
var origin := Vector2.ZERO
var pull := Vector2.ZERO
var aim_phase := 0.0
var bot_turn := false
var bot_first := false
var bot_delay := 0.0
var bot_release := -1.0
var bot_pull := Vector2.ZERO
var accumulator := 0.0
var toss_time := 0.0
var turn := 1
var time_left := TURN_SECONDS
var outcome := ""
var ripples: Array[Dictionary] = []
var menu := preload("res://pause_menu.gd").new()

var styles := {}
var stone_views: Array[Node2D] = []
var last_draw_tick := -1

const COIN_FLIP := preload("res://audio/coin_flip.wav")
const COIN_LAND := preload("res://audio/coin_land.wav")
const CLICK := preload("res://audio/click.wav")
const PLACE := preload("res://audio/place.wav")
const WIN := preload("res://audio/win.wav")
const LOSE := preload("res://audio/lose.wav")
const AUDIO_SETTINGS := "user://alkkagi_audio.cfg"
var effects_enabled := true
var effects_button: Button
var pickup := AudioStreamPlayer.new()
var impact := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var drop_sound := AudioStreamPlayer.new()
var drop_delay := 0.0
var impact_speed := 0.0
var impact_delay := 0.0

func _setup_audio() -> void:
	add_child(pickup)
	pickup.stream = preload("res://audio/pick.wav")
	add_child(impact)
	add_child(cue)
	add_child(drop_sound)
	drop_sound.stream = preload("res://audio/drop.wav")
	drop_sound.max_polyphony = 2
	drop_sound.volume_db = -3.0
	impact.stream = CLICK
	impact.max_polyphony = 2
	var config := ConfigFile.new()
	if config.load(AUDIO_SETTINGS) == OK:
		effects_enabled = config.get_value("audio", "effects", true)
	effects_button = menu.add_sound("Effect ON" if effects_enabled else "Effect OFF", _toggle_effects)

func _toggle_effects() -> void:
	effects_enabled = not effects_enabled
	effects_button.text = "Effect ON" if effects_enabled else "Effect OFF"
	if not effects_enabled:
		pickup.stop()
		impact.stop()
		cue.stop()
		drop_sound.stop()
	var config := ConfigFile.new()
	config.set_value("audio", "effects", effects_enabled)
	config.save(AUDIO_SETTINGS)

func _play_pickup() -> void:
	if effects_enabled:
		pickup.play()

func _play_cue(sound: AudioStream) -> void:
	if effects_enabled:
		cue.stream = sound
		cue.play()

func _play_impact() -> void:
	if effects_enabled and impact_delay <= 0.0 and impact_speed > 35.0:
		var strength := sqrt(clampf(impact_speed / MAX_SPEED, 0.0, 1.0))
		impact.volume_db = lerpf(-17.0, -2.0, strength)
		impact.pitch_scale = lerpf(0.9, 1.08, strength)
		impact.play()
		impact_delay = 0.045
	impact_speed = 0.0

func _ready() -> void:
	var background := Node2D.new()
	background.z_index = -2
	background.draw.connect(_board.bind(background))
	add_child(background)
	for i in 26:
		var view := Node2D.new()
		view.z_index = -1
		view.hide()
		view.draw.connect(_draw_piece.bind(view))
		add_child(view)
		stone_views.append(view)
	add_child(menu)
	menu.setup(FONT, 0.5, Vector2(-63, 46))
	_setup_audio()
	menu.suspended.connect(_cancel_aim)
	menu.abandoned.connect(_leave)
	menu.suspended.connect(_request_pause)
	menu.continued.connect(_request_resume)
	menu.tick.connect(_poll_match)

func _notify_site(kind: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.postMessage({type:'alkkagi-%s'}, location.origin)" % kind)

func _grid(column: int, row: int) -> Vector2:
	return GRID_ORIGIN + Vector2(column, row) * GRID_STEP

func _is_white(is_bot: bool) -> bool:
	return is_bot != bot_first

func _arrange() -> void:
	for is_bot: bool in [true, false]:
		for i in 7:
			stones.append(Stone.new(_grid(i * 2, 0 if is_bot else 12), is_bot))
		for i in 6:
			stones.append(Stone.new(_grid(i * 2 + 1, 2 if is_bot else 10), is_bot))

func _start(first := false) -> void:
	cue.stop()
	drop_sound.stop()
	drop_delay = 0.0
	impact.stop()
	impact_delay = 0.0
	impact_speed = 0.0
	stones.clear()
	ripples.clear()
	bot_first = first if menu.shared else randi_range(0, 1) == 1
	bot_turn = bot_first
	toss_time = 0.0
	phase = Phase.TOSS
	_play_cue(COIN_FLIP)
	selected = null
	pointer = -1
	pull = Vector2.ZERO
	turn = 1
	time_left = TURN_SECONDS
	outcome = ""
	_sync_pieces()
	menu.trigger.show()
	_notify_site("start")

func _cancel_aim() -> void:
	if phase == Phase.HUMAN:
		if menu.shared and selected != null:
			_command("pick", {"index":-1})
		pointer = -1
		selected = null
		pull = Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_aim()

func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION or get_tree().paused:
		return
	var touch := e is InputEventScreenTouch
	var click: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT
	if not (touch or click or e is InputEventScreenDrag or e is InputEventMouseMotion):
		return
	var id: int = e.index if touch or e is InputEventScreenDrag else -2
	if touch and e.canceled:
		if pointer == id:
			_cancel_aim()
		return
	if (touch or click) and e.pressed:
		if menu.covers(e) or pointer != -1:
			return
		if phase == Phase.RESULT:
			if HOME_BUTTON.has_point(e.position):
				get_tree().reload_current_scene()
			elif RETRY_BUTTON.has_point(e.position):
				if menu.shared:
					_join()
				else:
					_start()
			return
		if phase == Phase.WAIT:
			if WAIT_BUTTON.has_point(e.position):
				_leave()
				get_tree().reload_current_scene()
			return
		if phase == Phase.READY and MATCH_BUTTON.has_point(e.position):
			_join()
			return
		if phase == Phase.READY:
			if AI_BUTTON.has_point(e.position):
				_start()
			return
		if phase != Phase.HUMAN:
			return
		var nearest := 45.0
		for s in stones:
			var distance := s.pos.distance_to(e.position)
			if not s.is_bot and distance < nearest:
				nearest = distance
				selected = s
		if selected != null:
			_play_pickup()
			if menu.shared:
				_command("pick", {"index":stones.find(selected)})
			pointer = id
			origin = e.position
			aim_phase = 0.0
			pull = Vector2.ZERO
	elif phase == Phase.HUMAN and pointer == id and selected != null:
		pull = (origin - e.position).limit_length(MAX_PULL)
		if touch or click:
			if pull.length() < 9.0:
				_cancel_aim()
			else:
				_fire()

func _power() -> float:
	return pull.length() / MAX_PULL

func _spread() -> float:
	return deg_to_rad(MAX_SPREAD) * _power()

func _advance_aim(delta: float) -> void:
	# Integrate the current rate so changes in power don't reset the swing.
	aim_phase = fposmod(aim_phase + delta * TAU * (1.0 + _power()) / BASE_PERIOD, TAU)

func _direction() -> Vector2:
	return pull.normalized().rotated(sin(aim_phase) * _spread())

func _fire() -> void:
	impact_delay = 0.0
	var velocity := _direction() * MAX_SPEED * _power()
	if menu.shared:
		if Time.get_ticks_msec() >= deadline:
			_cancel_aim()
			return
		# Play immediately. Only publish the settled board after the shot is accepted.
		velocity = velocity.limit_length(MAX_SPEED)
		moving_turn = turn
		awaiting_shot = true
		_command("shot", {"shot":[stones.find(selected),velocity.x,velocity.y]})
	selected.vel = velocity
	phase = Phase.MOVING
	accumulator = 0
	selected = null
	pointer = -1
	pull = Vector2.ZERO

func _count(is_bot: bool) -> int:
	var total := 0
	for s in stones:
		if s.is_bot == is_bot:
			total += 1
	return total

func _plan_bot() -> void:
	# Prefer clear paths to stones with a short run to the edge.
	var best := INF
	var target := Vector2.ZERO
	var travel := 0.0
	for s in stones:
		if not s.is_bot:
			continue
		for enemy in stones:
			if enemy.is_bot:
				continue
			var dir := s.pos.direction_to(enemy.pos)
			var distance := s.pos.distance_to(enemy.pos)
			var edge := INF
			for axis in 2:
				if absf(dir[axis]) > 0.0001:
					var bound := BOARD.end[axis] if dir[axis] > 0 else BOARD.position[axis]
					edge = minf(edge, (bound - enemy.pos[axis]) / dir[axis])
			var cost := distance + edge * 1.2 + randf_range(0, 105)
			for obstacle in stones:
				if obstacle == s or obstacle == enemy:
					continue
				var along := (obstacle.pos - s.pos).dot(dir)
				if along > 0 and along < distance and absf((obstacle.pos - s.pos).cross(dir)) < R * 2:
					cost += 850 if obstacle.is_bot else 200
			if cost < best:
				best = cost
				selected = s
				target = dir
				travel = distance + edge * 1.2 + 90
	var strength := clampf(sqrt(2 * DRAG * travel) / MAX_SPEED + randf_range(-0.07, 0.07), 0.45, 1.0)
	bot_release = -1.0
	bot_delay = randf_range(1.08, 1.39)
	bot_pull = target.rotated(deg_to_rad(randf_range(-4.5, 4.5))) * MAX_PULL * strength
	aim_phase = 0.0
	phase = Phase.BOT
	_play_pickup()

func _process(delta: float) -> void:
	if phase == Phase.READY or (phase in [Phase.RESULT, Phase.SYNC] and ripples.is_empty()):
		return
	if phase == Phase.WAIT:
		var tick := int(Time.get_ticks_msec() / 450.0)
		if tick != last_draw_tick:
			last_draw_tick = tick
			queue_redraw()
		return
	if phase == Phase.TOSS:
		if toss_time < TOSS_DURATION and toss_time + delta >= TOSS_DURATION:
			_play_cue(COIN_LAND)
		toss_time += delta
		if toss_time >= TOSS_DURATION + TOSS_HOLD:
			_play_cue(PLACE)
			if menu.shared:
				_load_board([])
				_online_turn()
			else:
				_arrange()
				_begin_turn()
			_sync_pieces()
		queue_redraw()
		return
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i].life -= delta
		if ripples[i].life <= 0:
			ripples.remove_at(i)
	if phase in [Phase.HUMAN, Phase.BOT]:
		if menu.shared:
			time_left = maxf(0.0, (deadline - Time.get_ticks_msec()) / 1000.0)
			if time_left <= 0.0:
				_cancel_aim()
				if Time.get_ticks_msec() >= maxf(retry_at, deadline + 250.0):
					_command("timeout")
					retry_at = Time.get_ticks_msec() + 1000
				queue_redraw()
				return
			if phase == Phase.BOT:
				queue_redraw()
				return
		else:
			time_left = maxf(0.0, time_left - delta)
		if time_left <= 0.000001:
			pointer = -1
			selected = null
			pull = Vector2.ZERO
			_end_turn()
			queue_redraw()
			return
	if phase == Phase.BOT and bot_release >= 0.0:
		bot_release -= delta
		if bot_release <= 0.0:
			# Use the same aim state as the player before advancing another frame.
			_fire()
			queue_redraw()
			return
	if phase == Phase.BOT:
		bot_delay -= delta
		pull = bot_pull * smoothstep(0.0, 0.55, 1.08 - bot_delay)
		# React to the approaching arrow without snapping it to the centre.
		if bot_delay <= 0.0 and bot_release < 0.0:
			var swing := sin(aim_phase)
			if bot_delay < -0.75 or (absf(swing) < 0.52 and swing * cos(aim_phase) <= 0.0):
				bot_release = randf_range(0.015, 0.105)
	if phase in [Phase.HUMAN, Phase.BOT] and selected != null:
		_advance_aim(delta)
	elif phase == Phase.MOVING:
		drop_delay = maxf(0.0, drop_delay - delta)
		impact_delay = maxf(0.0, impact_delay - delta)
		accumulator += minf(delta, 0.1)
		while accumulator >= STEP:
			accumulator -= STEP
			if not _step():
				if menu.shared:
					phase = Phase.SYNC
					_finish_move()
				else:
					_end_turn()
				break
		_play_impact()
		_sync_pieces()
	queue_redraw()

func _step() -> bool:
	for i: int in range(stones.size() - 1, -1, -1):
		var s := stones[i]
		if s.vel != Vector2.ZERO:
			s.pos += s.vel * STEP
			s.vel = s.vel.move_toward(Vector2.ZERO, DRAG * STEP)
		if not BOARD.has_point(s.pos):
			ripples.append({"p":s.pos,"life":0.32,"white":_is_white(s.is_bot)})
			if effects_enabled and drop_delay <= 0.0:
				drop_sound.play()
				drop_delay = 0.065
			stones.remove_at(i)
	# Equal mass, with a small energy loss along the contact normal.
	var moving := false
	for i: int in stones.size():
		var a := stones[i]
		var pos := a.pos
		for j: int in range(i + 1, stones.size()):
			var b := stones[j]
			var diff := b.pos - pos
			if diff.length_squared() >= 4 * R * R:
				continue
			var normal := diff.normalized() if diff.length_squared() > 0 else Vector2.RIGHT
			var shift := normal * (R - diff.length() * 0.5)
			pos -= shift
			b.pos += shift
			var approach := (a.vel - b.vel).dot(normal)
			if approach > 0:
				impact_speed = maxf(impact_speed, approach)
				var impulse := normal * approach * 0.93
				a.vel -= impulse
				b.vel += impulse
		a.pos = pos
		if a.vel != Vector2.ZERO or not BOARD.has_point(pos):
			moving = true
	return moving

func _end_turn() -> void:
	var mine := _count(false)
	var theirs := _count(true)
	if mine == 0 or theirs == 0:
		phase = Phase.RESULT
		outcome = "무승부" if mine == theirs else ("승리!" if theirs == 0 else "패배")
		menu.trigger.hide()
		if mine != theirs:
			_play_cue(WIN if theirs == 0 else LOSE)
		_notify_site("result")
		return
	turn += 1
	bot_turn = not bot_turn
	_begin_turn()

func _begin_turn() -> void:
	time_left = TURN_SECONDS
	if bot_turn:
		_plan_bot()
	else:
		phase = Phase.HUMAN

func _box(rect: Rect2, color: Color, radius: int, target: CanvasItem = self) -> void:
	var key := (color.to_rgba32() << 8) | radius
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		styles[key] = style
	target.draw_style_box(styles[key], rect)

func _text(value: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(FONT, Vector2(x-320, y), value, HORIZONTAL_ALIGNMENT_CENTER, 640, size, color)

func _stone(p: Vector2, white: bool, r := R, target: CanvasItem = self) -> void:
	target.draw_circle(p + Vector2(2, 5), r+1, Color("50290b50"), true, -1, true)
	target.draw_circle(p, r, Color("bca784") if white else Color("090f16"), true, -1, true)
	target.draw_circle(p - Vector2(0, 2), r-1, Color("eaddc6") if white else DARK, true, -1, true)
	target.draw_circle(p - Vector2(2, 4), r*0.83, LIGHT if white else Color("29333b"), true, -1, true)
	target.draw_arc(p, r*0.72, 3.67, 4.92, 16, Color.WHITE if white else Color("607079"), 3, true)
	target.draw_circle(p - Vector2(r*0.38,r*0.4), r*0.13, Color("ffffff88"), true, -1, true)

func _draw_piece(view: Node2D) -> void:
	_stone(Vector2.ZERO, view.get_meta("white", false), R, view)

# CanvasItems keep their draw commands until the stone changes color.
func _sync_pieces() -> void:
	for i in stone_views.size():
		var view := stone_views[i]
		if i >= stones.size():
			view.hide()
			continue
		var stone := stones[i]
		var white := _is_white(stone.is_bot)
		if not view.has_meta("white") or view.get_meta("white") != white:
			view.set_meta("white", white)
			view.queue_redraw()
		view.position = stone.pos
		view.show()

func _board(target: Node2D) -> void:
	target.draw_rect(Rect2(0,0,864,1182),INK)
	_box(BOARD.grow(10), Color("633f28"), 15, target)
	_box(BOARD.grow(7), Color("ffdc90"), 12, target)
	_box(BOARD, Color("eeb569"), 7, target)
	for i in 36:
		var x := BOARD.position.x + (i + 0.5) * BOARD.size.x / 36.0
		var line := PackedVector2Array()
		for j in 37:
			line.append(Vector2(x + sin(j * 0.32 + i) * 3, BOARD.position.y + j * BOARD.size.y / 36.0))
		target.draw_polyline(line, Color("a35e2517"), 2, true)
	for i in 13:
		target.draw_line(_grid(i,0),_grid(i,12),Color("77451cb0"),1.6,true)
		target.draw_line(_grid(0,i),_grid(12,i),Color("77451cb0"),1.6,true)
	for p in [_grid(3,3),_grid(9,3),_grid(6,6),_grid(3,9),_grid(9,9)]:
		target.draw_circle(p,5,Color("724320"),true,-1,true)

func _guide() -> void:
	var p := selected.pos
	var color := RED if bot_turn else Color("00695d")
	draw_circle(p, 31, color, false, 5, true)
	if bot_turn or pull.length() < 9:
		return
	var direction := _direction()
	var spread := _spread()
	var length := 100 + 105 * _power()
	var arc := PackedVector2Array([p])
	for i in 33:
		arc.append(p + pull.normalized().rotated(spread * (i/16.0-1)) * length)
	draw_colored_polygon(arc, Color(color,0.22))
	for side in [-1,1]:
		var edge := pull.normalized().rotated(side * spread)
		draw_dashed_line(p+edge*34,p+edge*length,color,3,8,true,true)
	draw_arc(p,length,pull.angle()-spread,pull.angle()+spread,32,color,3,true)
	var tip := p + direction * length
	draw_line(p+direction*31,tip-direction*16,CREAM,12,true)
	draw_line(p+direction*31,tip-direction*16,color,7,true)
	var base := tip-direction*24
	draw_colored_polygon(PackedVector2Array([tip, base+direction.orthogonal()*14, base-direction.orthogonal()*14]),color)
	draw_dashed_line(p-pull.normalized()*26,p-pull,Color("fff9db"),4,9,true,true)

func _draw_players() -> void:
	for side in 2:
		var is_bot := side == 1
		var x := 24 + 593 * side
		var assigned := phase != Phase.TOSS
		var active := assigned and bot_turn == is_bot and phase != Phase.RESULT
		_box(Rect2(x,28,223,96),Color("28534a") if active else Color("193e39"),23)
		if active:
			_box(Rect2(x+86,117,51,5),GOLD,2)
		var name_text := _opponent() if is_bot else "나"
		if assigned:
			_stone(Vector2(x+43,77),_is_white(is_bot),21.0)
			_text(name_text,x+95,84,24,CREAM)
			_text(str(_count(is_bot)),x+169,90,41,GOLD if active else CREAM)
		else:
			_text(name_text,x+111,86,30,CREAM)

func _draw() -> void:
	if phase not in [Phase.READY, Phase.WAIT]:
		_draw_players()

	for ring in ripples:
		var f: float = ring.life / 0.32
		draw_circle(ring.p,25+35*(1-f),Color(LIGHT if ring.white else DARK,f),false,5,true)
	if selected:
		_guide()
	elif _opponent_pick_visible():
		draw_circle(stones[opponent_pick].pos, 31, RED, false, 5, true)
	if phase == Phase.TOSS:
		_draw_toss()
		return
	if phase == Phase.WAIT:
		_box(Rect2(158,427,548,280),INK,32)
		_text("매칭 대기 중" if outcome.is_empty() else "매칭 안내",432,510,48,CREAM)
		_text("상대를 찾고 있어요" + ".".repeat(1 + int(Time.get_ticks_msec()/450.0)%3) if outcome.is_empty() else outcome,432,563,23,MINT)
		_box(WAIT_BUTTON,GOLD,22)
		_text("매칭 취소" if outcome.is_empty() else "돌아가기",432,655,33,INK)
		return
	if phase == Phase.SYNC:
		_text("대전 동기화 중",432,1082,32,GOLD)
		return
	if phase in [Phase.READY,Phase.RESULT]:
		var ready := phase == Phase.READY
		_box(Rect2(158,436,548,280),Color("653b1f55"),32)
		_box(Rect2(158,427,548,280),INK,32)
		_text("알까기" if ready else outcome,432,512,60,CREAM)
		_text("동전으로 선공을 정해요. 선공은 흑돌!" if ready else "%d턴  ·  내 돌 %d개 남음" % [turn,_count(false)],432,564,25,MINT)
		if ready:
			_box(AI_BUTTON, GOLD, 20)
			_text("AI와 대전", AI_BUTTON.get_center().x, 654, 31, INK)
			_box(MATCH_BUTTON, MINT, 20)
			_text("매칭 대전", MATCH_BUTTON.get_center().x, 654, 31, INK)
			#draw_set_transform(MATCH_BUTTON.position + Vector2(194, -4), deg_to_rad(-9))
			#_box(Rect2(-53, -18, 106, 42), Color("081f1d66"), 12)
			#_box(Rect2(-53, -21, 106, 42), CREAM, 12)
			#_box(Rect2(-50, -18, 100, 36), Color("bd3925"), 10)
			#_text("공사중", 0, 8, 23, CREAM)
			#draw_set_transform(Vector2.ZERO)
		else:
			_box(RETRY_BUTTON, GOLD, 20)
			_text("다시 매칭" if menu.shared else "다시하기", RETRY_BUTTON.get_center().x, 654, 31, INK)
			_box(HOME_BUTTON, MINT, 20)
			_text("시작 화면", HOME_BUTTON.get_center().x, 654, 31, INK)
		return
	if phase == Phase.MOVING:
		_text("돌이 움직이는 중",432,1082,32,GOLD)
		return
	_draw_turn_timer()

func _draw_toss() -> void:
	var t := minf(toss_time / TOSS_DURATION, 1.0)
	var landed := t >= 1.0
	var height := 4.0 * t * (1.0 - t)
	var center := BOARD.get_center()
	_box(BOARD.grow(7), Color("082320aa"), 12)
	_text("선공 결정", center.x, 340, 42, CREAM)
	draw_set_transform(center + Vector2(0, 90), 0, Vector2(1.0 - height * 0.4, 0.16))
	draw_circle(Vector2.ZERO, 72, Color("10231f70"), true, -1, true)
	var face := cos(t * PI * (9.0 if bot_first else 8.0))
	var pos := center + Vector2(0, -122 * height)
	var squash := Vector2(1.0, maxf(absf(face), 0.035))
	draw_set_transform(pos + Vector2(0, 9), 0, squash)
	draw_circle(Vector2.ZERO, 83, Color("a26020"), true, -1, true)
	draw_set_transform(pos, 0, squash)
	draw_circle(Vector2.ZERO, 83, GOLD, true, -1, true)
	draw_circle(Vector2.ZERO, 73, Color("b7762e"), false, 4, true)
	draw_arc(Vector2.ZERO, 78, PI, 1.65 * PI, 32, Color("fff3ad"), 5, true)
	_text(_opponent() if face < 0 else "나", 0, 21, 60, INK)
	draw_set_transform(Vector2.ZERO)
	var title := "동전을 던지는 중"
	if landed:
		title = _opponent() + " 선공  ·  나는 백돌" if bot_first else "내가 선공  ·  나는 흑돌"
	_box(Rect2(169, 686, 526, 89), INK, 28)
	_text(title, center.x, 744, 37, GOLD if landed else CREAM)
	_text("앞면은 나   ·   뒷면은 " + _opponent(),432,1060,30,CREAM)
	_text("선공은 흑돌, 후공은 백돌",432,1110,25,MINT)

func _draw_turn_timer() -> void:
	var fraction := clampf(time_left / TURN_SECONDS, 0.0, 1.0)
	var color := Color("ff907a") if time_left <= 5.0 else GOLD
	var label := _opponent() + " 차례" if bot_turn else "내 차례"
	_text(label,143,1059,32,CREAM)
	_text("%d초" % ceili(time_left),730,1059,34,color)
	var track := Rect2(80,1087,704,26)
	_box(track,Color("335952"),13)
	var width := track.size.x * fraction
	if width > 0.0:
		_box(Rect2(track.position,Vector2(width,track.size.y)),color,mini(13,int(width * 0.5)))

var seat := 0
var deadline := 0.0
var retry_at := 0
var moving_turn := 0
var awaiting_shot := false
var connected := false
var waiting_since := 0

func _opponent() -> String:
	return "상대" if menu.shared or phase == Phase.READY else "AI"

func _join() -> void:
	cue.stop()
	drop_sound.stop()
	impact.stop()
	stones.clear()
	ripples.clear()
	_sync_pieces()
	turn = 1
	moving_turn = 0
	awaiting_shot = false
	connected = false
	retry_at = 0
	outcome = ""
	queue_redraw()
	phase = Phase.WAIT
	menu.shared = true
	waiting_since = Time.get_ticks_msec()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.alkInbox=[]")
		_command("join")
	else:
		outcome = "웹사이트에서 로그인 후 이용해 주세요."

func _command(kind: String, extra := {}) -> void:
	if not OS.has_feature("web"):
		return
	extra.kind = kind
	extra.turn = turn
	JavaScriptBridge.eval("window.parent.alkCommand?.(window, window.alkInbox, %s)" % JSON.stringify(extra))

func _leave() -> void:
	if menu.shared:
		_command("leave")
	_notify_site("abandon")

func _request_pause() -> void:
	if menu.shared:
		_command("pause")

func _request_resume() -> void:
	if menu.shared:
		_command("resume")

func _poll_match() -> void:
	if phase == Phase.RESULT or not OS.has_feature("web"):
		return
	var raw = JavaScriptBridge.eval("window.alkInbox.length ? JSON.stringify(window.alkInbox.splice(0)) : ''")
	if raw:
		for msg in JSON.parse_string(raw):
			connected = true
			if msg.kind == "state":
				_receive(msg)
			elif msg.kind == "pick" and int(msg.turn) == turn:
				_set_opponent_pick(int(msg.index))
			elif msg.kind == "error":
				_pause_state(false, false)
				menu.trigger.hide()
				_cancel_aim()
				stones.clear()
				ripples.clear()
				phase = Phase.WAIT
				_sync_pieces()
				queue_redraw()
				outcome = msg.message
				_notify_site("abandon")
	if not connected and Time.get_ticks_msec() - waiting_since > 10000:
		_command("leave")
		outcome = "매칭 서버에 연결할 수 없습니다."
		queue_redraw()
		connected = true

func _pause_state(paused: bool, mine: bool) -> void:
	if paused:
		_cancel_aim()
	menu.title.text = "일시정지" if mine else "상대가 일시정지했어요"
	menu.resume.disabled = not mine
	menu.resume.text = "게임 재개" if mine else "상대의 재개를 기다리는 중"
	menu.shade.visible = paused
	menu.trigger.visible = not paused
	get_tree().paused = paused

# Store the board in seat zero's orientation, preserving the same indices for both players.
func _orient(pos: Vector2) -> Vector2:
	return pos if seat == 0 else BOARD.get_center() * 2.0 - pos

func _load_board(board: Array) -> void:
	stones.clear()
	if board.is_empty():
		_arrange()
		if seat == 1:
			for s in stones:
				s.pos = _orient(s.pos)
				s.is_bot = not s.is_bot
		return
	for i in range(0, board.size(), 3):
		stones.append(Stone.new(_orient(Vector2(board[i],board[i+1])), int(board[i+2]) != seat))

func _opponent_pick_visible() -> bool:
	return menu.shared and phase == Phase.BOT and time_left > 0.0 and not get_tree().paused \
		and opponent_pick >= 0 and opponent_pick < stones.size() and stones[opponent_pick].is_bot

func _set_opponent_pick(index: int) -> void:
	if index == opponent_pick:
		return
	opponent_pick = index
	if _opponent_pick_visible():
		_play_pickup()
	queue_redraw()

func _online_turn() -> void:
	var was_toss := phase == Phase.TOSS
	bot_turn = bot_first != (turn % 2 == 0)
	phase = Phase.BOT if bot_turn else Phase.HUMAN
	time_left = maxf(0.0, (deadline - Time.get_ticks_msec()) / 1000.0)
	# The other player can finish the coin animation before this client.
	if was_toss and _opponent_pick_visible():
		_play_pickup()

func _finish_move() -> void:
	if bot_turn or awaiting_shot or get_tree().paused:
		return
	var board := []
	for s in stones:
		var pos := _orient(s.pos)
		board.append_array([pos.x,pos.y,1-seat if s.is_bot else seat])
	_command("finish", {"board":board,"end":_count(true)==0 or _count(false)==0})

func _invalid_match() -> void:
	_leave()
	_pause_state(false, false)
	menu.trigger.hide()
	_cancel_aim()
	stones.clear()
	ripples.clear()
	phase = Phase.WAIT
	outcome = "대전 정보가 일치하지 않습니다."

func _receive(msg: Dictionary) -> void:
	_apply_state(msg)
	_sync_pieces()
	queue_redraw()

func _apply_state(msg: Dictionary) -> void:
	if int(msg.turn) < turn:
		return
	opponent_pick = -1
	seat = int(msg.side)
	deadline = Time.get_ticks_msec() + float(msg.ms)
	if phase == Phase.WAIT:
		_start(int(msg.first) != seat)
	_pause_state(msg.paused, msg.mine)
	if awaiting_shot and msg.phase == "aim" and int(msg.turn) == turn:
		# A concurrent pause or expired timer won the transaction. Undo local physics.
		awaiting_shot = false
		moving_turn = 0
		ripples.clear()
		_load_board(msg.board)
		_online_turn()
	if msg.phase == "end" or int(msg.turn) != turn:
		if awaiting_shot:
			ripples.clear()
		awaiting_shot = false
		_cancel_aim()
		turn = int(msg.turn)
		if msg.board.size() % 3 != 0:
			_invalid_match()
			return
		if msg.phase == "end":
			stones.clear()
			if not msg.board.is_empty():
				_load_board(msg.board)
			turn -= 1
			if _count(true) > 0 and _count(false) > 0:
				phase = Phase.RESULT
				outcome = "대전 종료"
				menu.trigger.hide()
				_notify_site("result")
			else:
				_end_turn()
			queue_redraw()
			return
		_load_board(msg.board)
		_online_turn()
	if msg.phase == "move":
		awaiting_shot = false
		if phase == Phase.TOSS:
			_play_cue(PLACE)
			_load_board(msg.board)
			_online_turn()
		if moving_turn != turn:
			_cancel_aim()
			moving_turn = turn
			impact_delay = 0.0
			var index := int(msg.shot[0])
			if index < 0 or index >= stones.size() or stones[index].is_bot != bot_turn:
				_invalid_match()
				return
			stones[index].vel = Vector2(msg.shot[1],msg.shot[2]).limit_length(MAX_SPEED) * (-1 if bot_turn else 1)
			accumulator = 0
			phase = Phase.MOVING
		elif phase == Phase.SYNC and not msg.paused:
			_finish_move()
	elif phase == Phase.SYNC and not msg.paused:
		_online_turn()
	queue_redraw()
