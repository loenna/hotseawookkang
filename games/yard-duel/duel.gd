extends Node2D

const FONT := preload("res://Cafe24Ssurround-v2.0.ttf")
const INK := Color("263549")
const GOLD := Color("ffce56")
const SKY := Color("a4dff0")
const CAT := Color("69b6c2")
const DOG := Color("ef9953")
const TARGET := 3
const MAX_TURNS := 40
var hits := [0, 0]
var names := ["나", "멍이 AI"]
var turn := 0
var seed_value := 1
var seat := 0
var online := false
var moves: Array = []
var sending := false
var phase := "aim"
var clock := 0.0
var elapsed := 0.0
var poll := 0.0
var angle := 45
var power := 65
var path := PackedVector2Array()
var outcome := ""
var drag := -1
var banner := ""
var wind := 0
var room := ""

var menu := preload("res://pause_menu.gd").new()

func _ready() -> void:
	add_child(menu)
	menu.setup(FONT, 1.0, Vector2(-150, 106))
	menu.abandoned.connect(_abandon)
	menu.suspended.connect(func(): drag = -1)
	if OS.has_feature("web"):
		online = bool(JavaScriptBridge.eval("location.search.includes('mode=room')"))
	if online:
		menu.trigger.show()
		phase = "sync"
	else:
		seed_value = randi_range(1, 9999)
		phase = "ready"

func new_turn() -> void:
	menu.trigger.show()
	clock = 0
	drag = -1
	if hits.max() >= TARGET or turn >= MAX_TURNS:
		menu.trigger.hide()
		phase = "end"
		return
	wind = ((seed_value + turn * 13 + turn * turn * 7) % 11) - 5
	phase = "aim" if online or turn % 2 == 0 else "bot"

func sync_room() -> void:
	var raw = JavaScriptBridge.eval("JSON.stringify(window.parent.yardState || null)")
	if not raw is String:
		return
	var state = JSON.parse_string(raw)
	if not state is Dictionary:
		return
	banner = state.get("error", "")
	if phase == "sync":
		room = state.code
		seat = int(state.seat)
		seed_value = int(state.seed)
		names = state.names
		new_turn()
	moves = state.moves
	if not banner.is_empty() or moves.size() > turn:
		sending = false
	if phase != "aim":
		return
	while turn < moves.size() and phase == "aim":
		var move: int = int(moves[turn])
		launch(move / 1000, move % 1000)
		if turn + 1 < moves.size():
			resolve()
			turn += 1
			new_turn()

func _process(delta: float) -> void:
	elapsed += delta
	clock += delta
	poll -= delta
	if online and poll <= 0:
		poll = 0.12
		sync_room()
	if phase == "bot" and clock >= 1.25:
		var aim := randi_range(37, 53)
		var best := 65
		var distance := INF
		for strength in range(40, 101):
			var trial := trajectory(aim, strength)
			var gap := absf(trial[-1].x - 150.0)
			if gap < distance:
				distance = gap
				best = strength
		launch(aim, clampi(best + randi_range(-5, 5), 25, 100))
	elif phase == "fly" and clock * 95 >= path.size() - 1:
		resolve()
	elif phase == "result" and clock >= 1.0:
		turn += 1
		new_turn()
	queue_redraw()

func trajectory(degrees: int, strength: int) -> PackedVector2Array:
	var side := 1 if turn % 2 == 0 else -1
	var origin := Vector2(194 if side == 1 else 766, 332)
	var a := deg_to_rad(float(degrees))
	var velocity := Vector2(side * cos(a), -sin(a)) * (300.0 + strength * 5.3)
	var points := PackedVector2Array()
	for i in range(400):
		var t := float(i) / 80.0
		var p := origin + velocity * t + Vector2(wind * 8.0, 350.0) * t * t
		points.append(p)
		if (absf(p.x - 480) <= 41 and p.y >= 238) or p.y >= 411 or p.x < -12 or p.x > 972:
			break
	return points

func launch(degrees: int, strength: int) -> void:
	path = trajectory(degrees, strength)
	phase = "fly"
	drag = -1
	clock = 0
	outcome = "아쉬워요!"
	var target := Vector2(810 if turn % 2 == 0 else 150, 353)
	for i in range(path.size()):
		if path[i].distance_to(target) <= 65:
			outcome = "명중!"
			path.resize(i + 1)
			return
	if absf(path[-1].x - 480) <= 41:
		outcome = "담장에 막혔어요!"

func resolve() -> void:
	if outcome == "명중!":
		hits[turn % 2] += 1
	phase = "result"
	clock = 0

func can_play() -> bool:
	return phase == "aim" and turn % 2 == seat and not sending and moves.size() <= turn

func _input(event: InputEvent) -> void:
	if menu.covers(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position
		if not event.pressed:
			drag = -1
			return
		if phase == "ready" and Rect2(355, 315, 250, 72).has_point(p):
			new_turn()
			return
		if phase == "end" and Rect2(355, 315, 250, 72).has_point(p):
			if online:
				JavaScriptBridge.eval("window.parent.postMessage({type:'yard-exit'}, location.origin)")
			else:
				get_tree().reload_current_scene()
			return
		if not can_play():
			return
		if Rect2(724, 487, 211, 91).has_point(p):
			if online:
				sending = true
				JavaScriptBridge.eval("window.parent.postMessage({type:'yard-move',turn:%d,move:%d}, location.origin)" % [turn, angle * 1000 + power])
			else:
				launch(angle, power)
		elif p.y > 470 and p.x < 710:
			drag = 0 if p.x < 360 else 1
			slide(p.x)
	elif event is InputEventMouseMotion and drag >= 0 and can_play():
		slide(event.position.x)

func slide(x: float) -> void:
	var fraction := clampf((x - 54 - drag * 345) / 260.0, 0, 1)
	if drag == 0:
		angle = roundi(20 + fraction * 50)
	else:
		power = roundi(25 + fraction * 75)

func box(rect: Rect2, color: Color, radius: int = 16) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func label(value: String, x: float, y: float, size: int, color: Color = INK) -> void:
	draw_string(FONT, Vector2(x - 200, y), value, HORIZONTAL_ALIGNMENT_CENTER, 400, size, color)

func disc(p: Vector2, r: float, color: Color) -> void:
	draw_circle(p, r, color, true, -1, true)

func pet(x: int, cat: bool, sad: bool) -> void:
	var fur := CAT if cat else DOG
	draw_set_transform(Vector2(x, 368 + sin(elapsed * 3 + x) * 2), 0, Vector2(1 if cat else -1, 1))
	draw_line(Vector2(-22, 22), Vector2(-60, 2), INK, 20, true)
	draw_line(Vector2(-22, 22), Vector2(-60, 2), fur, 13, true)
	disc(Vector2(0, 15), 37, INK)
	disc(Vector2(0, 15), 33, fur)
	disc(Vector2(7, 23), 23, Color("fff0ce"))
	for s in [-1, 1]:
		if cat:
			var ear := PackedVector2Array([Vector2(s*47,-43), Vector2(s*41,-89), Vector2(s*5,-60)])
			draw_colored_polygon(ear, fur)
			draw_polyline(ear, INK, 4, true)
		else:
			disc(Vector2(s*40,-47), 23, INK)
			disc(Vector2(s*40,-47), 19, Color("89482f"))
		disc(Vector2(s*23, 43), 13, INK)
		disc(Vector2(s*23, 43), 10, fur)
	disc(Vector2(0,-28), 49, INK)
	disc(Vector2(0,-28), 45, fur)
	disc(Vector2(9,-12), 22, Color("ffebc9"))
	for s in [-1, 1]:
		var pos := Vector2(8 + s*19,-34)
		disc(pos, 6, INK)
		disc(pos + Vector2(2,-2), 2, Color.WHITE)
		disc(Vector2(6+s*30,-19), 5, Color("f7948a"))
		if sad:
			disc(pos + Vector2(0,13), 5, SKY)
	disc(Vector2(9,-18), 5, INK)
	if sad:
		draw_arc(Vector2(9,0), 8, PI, TAU, 12, INK, 3, true)
	else:
		draw_arc(Vector2(9,-12), 8, 0, PI, 12, INK, 3, true)
	draw_set_transform(Vector2.ZERO)

func yard() -> void:
	draw_rect(Rect2(0,0,960,600), SKY)
	disc(Vector2(765,155), 49, Color("ffe393"))
	for i in [0, 1, 2]:
		var cloud := Vector2(fmod(elapsed * 8 + i * 409, 1140) - 90, 138 + i * 28)
		for j in range(-1, 2):
			disc(cloud + Vector2(j*34,0), 38 - absf(j)*13, Color("eefbfa"))
	for i in range(7):
		disc(Vector2(i*165,401), 140 + 39*sin(i*4), Color("85cbb0"))
	for i in range(17):
		disc(Vector2(i*62,395), 46+12*cos(i), Color("53ac88"))
	draw_rect(Rect2(0,389,960,80), Color("b6da78"))
	for i in range(29):
		var p := Vector2(i*37,400+(i*17)%54)
		disc(p, 5, Color("fff8db"))
		disc(p, 2, GOLD)
	box(Rect2(452,248,56,181), Color("925438"), 5)
	for i in range(6):
		box(Rect2(450,251+i*29,60,25), Color("d78a51"), 4)
	box(Rect2(444,246,72,14), Color("ffcb82"), 6)
	draw_line(Vector2(480,247), Vector2(480,190), INK, 4)
	draw_colored_polygon(PackedVector2Array([Vector2(480,190),Vector2(480 + (46 if wind >= 0 else -46),202),Vector2(480,214)]), Color("fa6655"))
	for i in range(2):
		var x := 150 + i*660
		box(Rect2(x-73,409,146,19), Color("8abe69"))
		pet(x, i == 0, phase == "result" and outcome == "명중!" and turn%2 != i)
		box(Rect2(x-129,16,258,77), INK)
		label(str(names[i]).left(9), x, 48, 23, Color.WHITE)
		for j in range(3):
			box(Rect2(x-98+j*68,60,60,14), GOLD if j < hits[i] else Color("536377"), 6)
	box(Rect2(310,16,340,77), Color("fff9e8"))
	var breeze := "무풍" if wind == 0 else ("바람  →  " if wind > 0 else "바람  ←  ") + str(absi(wind))
	label(breeze,480,48,25)
	label("먼저 3번 맞히면 승리",480,77,18)

func _draw() -> void:
	yard()
	var msg := "내 차례" if can_play() else "상대 차례"
	if phase == "sync" or sending:
		msg = "연결 중…"
	if phase == "bot":
		msg = "멍이가 고민 중…"
	if can_play():
		var guide := trajectory(angle, power)
		for k in range(0, mini(26,guide.size()), 4):
			disc(guide[k], 6, INK)
			disc(guide[k], 4, Color.WHITE)
	if phase == "fly" or phase == "result":
		var idx := mini(int(clock * 95), path.size()-1) if phase == "fly" else path.size()-1
		var pos := path[idx]
		msg = "날아가는 중" if phase == "fly" else outcome
		if phase == "fly":
			for i in range(1, 6):
				disc(path[maxi(0,idx-i*2)], 7-i, Color("ffffffaf"))
			pos.y = maxf(11,pos.y)
			disc(pos, 14, INK)
			disc(pos, 11, Color("ff6752"))
			draw_arc(pos, 7, clock*9, clock*9+PI, 12, Color.WHITE, 3, true)
		else:
			for i in range(12):
				disc(pos + Vector2.from_angle(i*TAU/12)*(25+clock*58), maxf(1,6-clock*6), GOLD if i%2 else Color.WHITE)
	box(Rect2(316,410,328,47), INK)
	label(msg,480,442,24,GOLD)
	draw_rect(Rect2(0,467,960,133), Color("fff9e8"))
	for i in range(2):
		var x := 54 + 345*i
		var value := angle if i == 0 else power
		var ratio := (angle-20)/50.0 if i == 0 else (power-25)/75.0
		label(("각도  %d°" if i == 0 else "힘  %d%%") % value,x+130,514,26)
		box(Rect2(x,546,260,14),Color("d7dfda"),7)
		box(Rect2(x,546,260*ratio,14),CAT if i==0 else DOG,7)
		disc(Vector2(x+260*ratio,553),18,INK)
		disc(Vector2(x+260*ratio,553),12,Color.WHITE)
	box(Rect2(724,487,211,91),GOLD if can_play() else Color("d7dfda"))
	label("던지기" if can_play() else "대기",829,544,32)
	if phase in ["ready", "end"]:
		draw_rect(Rect2(0,0,960,600),Color("17223699"))
		box(Rect2(240,160,480,260),Color("fff9e8"),28)
		if phase == "ready":
			label("담장 너머 멍냥전",480,233,40)
			label("멍이 AI와 먼저 3번 맞히기",480,288,22)
			box(Rect2(355,315,250,72),GOLD)
			label("게임 시작",480,362,28)
			return
		var result := "무승부" if hits[0]==hits[1] else ("승리!" if hits[seat]>hits[1-seat] else "아쉽게 패배!")
		label(result,480,233,44)
		label("%d  :  %d" % hits,480,288,32)
		box(Rect2(355,315,250,72),GOLD)
		label("대전방 나가기" if online else "다시 대결",480,362,28)

func _abandon() -> void:
	if online:
		JavaScriptBridge.eval("window.parent.postMessage({type: 'yard-exit'}, window.location.origin);")
