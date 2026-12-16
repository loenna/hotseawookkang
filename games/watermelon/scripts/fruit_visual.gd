extends Node2D

const RADII := [19.0, 28.125, 38.0, 50.0, 61.25, 73.75, 87.5, 102.5, 118.75, 137.5, 157.5]
const COLORS := ["e75260", "f36b73", "7652a8", "f5a43b", "ef7138", "d84d4e", "97b95d", "f5a6a0", "eac846", "a8d856", "329d58"]
const OUTLINE := Color("000000ff")
const HALLABONG_BUMP_CENTER := Vector2(0, -0.75)
const HALLABONG_BUMP_RADIUS := 0.28


func _draw() -> void:
	var level := clampi(int(get_meta("level", 0)), 0, RADII.size() - 1)
	var radius: float = RADII[level]
	var color := Color(COLORS[level])
	match level:
		0:
			_draw_cherry(radius, color)
		1:
			_draw_strawberry(radius, color)
		2:
			_draw_grapes(radius, color)
		3:
			_draw_citrus(radius, color)
		4:
			_draw_persimmon(radius, color)
		5:
			_draw_apple(radius, color)
		6:
			_draw_pear(radius, color)
		7:
			_draw_peach(radius, color)
		8:
			_draw_pineapple(radius, color)
		9:
			_draw_melon(radius, color)
		10:
			_draw_watermelon(radius, color)
	_draw_face(radius, level)


func _draw_cherry(r: float, color: Color) -> void:
	var body := _ellipse_points(r * 0.91, r * 0.94, Vector2(0, r * 0.02))
	_draw_shape(body, color)
	draw_line(Vector2(0, -r * 0.78), Vector2(r * 0.18, -r * 1.25), Color("547c37"), maxf(2.0, r * 0.09), true)
	_draw_leaf(Vector2(r * 0.16, -r * 1.06), r * 0.32, Color("65a83d"), -0.3)
	draw_circle(Vector2(-r * 0.5, -r * 0.32), r * 0.15, Color(1, 0.77, 0.78, 0.42))


func _draw_strawberry(r: float, color: Color) -> void:
	var points := PackedVector2Array([
		Vector2(-0.87, -0.37), Vector2(-0.83, -0.63), Vector2(-0.59, -0.84),
		Vector2(-0.28, -0.88), Vector2(0, -0.72), Vector2(0.28, -0.88),
		Vector2(0.59, -0.84), Vector2(0.83, -0.63), Vector2(0.87, -0.37),
		Vector2(0.69, 0.18), Vector2(0.58, 0.43), Vector2(0.43, 0.66),
		Vector2(0.25, 0.82), Vector2(0.10, 0.90), Vector2(0, 0.92),
		Vector2(-0.10, 0.90), Vector2(-0.25, 0.82), Vector2(-0.43, 0.66),
		Vector2(-0.58, 0.43), Vector2(-0.69, 0.18),
	])
	_draw_shape(_scaled(points, r), color)
	_draw_leaf(Vector2(-r * 0.2, -r * 0.67), r * 0.33, Color("74b942"), -0.45)
	_draw_leaf(Vector2(r * 0.22, -r * 0.67), r * 0.33, Color("62a83d"), 0.35)
	for seed in [Vector2(-0.42, -0.25), Vector2(0.0, -0.38), Vector2(0.43, -0.22), Vector2(-0.3, 0.18), Vector2(0.30, 0.20), Vector2(0.0, 0.55)]:
		draw_circle(seed * r, maxf(1.2, r * 0.045), Color("ffe89a"))


func _draw_grapes(r: float, color: Color) -> void:
	var berries := [
		Vector2(-0.32, -0.36), Vector2(0.12, -0.43), Vector2(0.48, -0.22),
		Vector2(-0.53, 0.03), Vector2(-0.12, 0.01), Vector2(0.31, 0.12),
		Vector2(-0.31, 0.42), Vector2(0.10, 0.45),
	]
	var berry_radii: Array[float] = []
	var outline_width := maxf(1.5, float(get_meta("level", 0)) * 0.35 + 1.6)
	for index in range(berries.size()):
		berry_radii.append(r * (0.36 if index < 3 else 0.35))
	var centers: Array[Vector2] = []
	for berry in berries:
		centers.append(berry * r)
	for index in range(berries.size()):
		var center: Vector2 = centers[index]
		var berry_radius: float = berry_radii[index]
		draw_circle(center + Vector2(0, 2), berry_radius, color.darkened(0.17))
	for index in range(berries.size()):
		draw_circle(centers[index], berry_radii[index] + outline_width * 0.7, OUTLINE)
	for index in range(berries.size()):
		var center: Vector2 = centers[index]
		var berry_radius: float = berry_radii[index]
		draw_circle(center, berry_radius, color.lightened(0.08 if index % 2 == 0 else 0.0))
		draw_circle(center + Vector2(-berry_radius * 0.28, -berry_radius * 0.32), berry_radius * 0.16, Color(1, 1, 1, 0.42))
	draw_line(Vector2(0, -r * 0.72), Vector2(0, -r * 1.1), Color("678e3c"), maxf(2.0, r * 0.08), true)
	_draw_leaf(Vector2(r * 0.12, -r * 0.93), r * 0.32, Color("72ae45"), 0.2)


func _draw_citrus(r: float, color: Color) -> void:
	var bump := HALLABONG_BUMP_CENTER * r
	var radius := HALLABONG_BUMP_RADIUS * r
	var outline_width := 2.65
	draw_circle(bump, radius + outline_width * 0.5, OUTLINE, true, -1.0, true)
	_draw_shape(_ellipse_points(r * 0.90, r * 0.90), color)
	# Cover the body's outline where the two circles meet.
	draw_circle(bump, radius - outline_width * 0.5, color, true, -1.0, true)
	_draw_leaf(bump + Vector2(0.16, -HALLABONG_BUMP_RADIUS - 0.07) * r, r * 0.24, Color("75ad46"), -0.52)
	draw_circle(Vector2(-r * 0.45, -r * 0.18), r * 0.13, Color(1, 0.9, 0.63, 0.35))


func _draw_persimmon(r: float, color: Color) -> void:
	_draw_shape(_ellipse_points(r * 0.90, r * 0.90), color)
	for angle in [-2.5, -1.2, 0.0, 1.2, 2.5]:
		var direction := Vector2(cos(angle), sin(angle))
		var leaf := PackedVector2Array([Vector2.ZERO, direction * r * 0.47 + Vector2(0, -r * 0.68), Vector2(direction.x * r * 0.18, -r * 0.58)])
		draw_colored_polygon(leaf, Color("72a842" if int(angle * 10) % 2 == 0 else "61953b"))
	draw_line(Vector2(0, -r * 0.68), Vector2(0, -r * 0.9), Color("648c39"), maxf(2.0, r * 0.06), true)


func _draw_apple(r: float, color: Color) -> void:
	_draw_shape(_ellipse_points(r * 0.90, r * 0.90), color)
	draw_line(Vector2(0, -r * 0.82), Vector2(r * 0.08, -r * 1.02), Color("735237"), maxf(2.0, r * 0.075), true)
	_draw_leaf(Vector2(r * 0.2, -r * 0.91), r * 0.28, Color("63a343"), 0.45)


func _draw_pear(r: float, color: Color) -> void:
	_draw_shape(_ellipse_points(r * 0.90, r * 0.90), color)
	draw_line(Vector2(0, -r * 0.82), Vector2(r * 0.04, -r * 1.05), Color("74563a"), maxf(2.0, r * 0.065), true)
	_draw_leaf(Vector2(r * 0.18, -r * 0.94), r * 0.25, Color("65a746"), 0.45)


func _draw_peach(r: float, color: Color) -> void:
	_draw_shape(_ellipse_points(r * 0.90, r * 0.90), color)
	draw_arc(Vector2(0, -r * 0.05), r * 0.66, PI * 1.29, PI * 1.72, 20, color.darkened(0.22), maxf(1.2, r * 0.035), true)
	draw_circle(Vector2(-r * 0.52, -r * 0.36), r * 0.19, Color(1, 0.55, 0.62, 0.28))
	draw_circle(Vector2(r * 0.52, -r * 0.36), r * 0.19, Color(1, 0.55, 0.62, 0.28))
	_draw_leaf(Vector2(0, -r * 0.77), r * 0.26, Color("69a442"), -0.4)


func _draw_pineapple(r: float, color: Color) -> void:
	for index in range(5):
		var leaf_angle := -PI * 0.5 + float(index - 2) * 0.38
		var leaf_color := Color("57943d" if index % 2 == 0 else "77ad43")
		_draw_leaf(Vector2(0, -r * 0.73), r * 0.36, leaf_color, leaf_angle)
	var body := _ellipse_points(r * 0.82, r * 0.82 * 1.05, Vector2(0, r * 0.10))
	_draw_shape(body, color)
	for band in range(-1, 2):
		var x := float(band) * r * 0.28
		draw_line(Vector2(x - r * 0.25, -r * 0.3), Vector2(x + r * 0.25, r * 0.48), Color(0.69, 0.46, 0.12, 0.32), maxf(1.0, r * 0.025), true)
		draw_line(Vector2(x + r * 0.25, -r * 0.3), Vector2(x - r * 0.25, r * 0.48), Color(0.69, 0.46, 0.12, 0.32), maxf(1.0, r * 0.025), true)


func _draw_melon(r: float, color: Color) -> void:
	var body := _ellipse_points(r * 0.90, r * 0.90)
	_draw_shape(body, color.lightened(0.12))
	var stripe_factors := [-0.72, -0.36, 0.0, 0.36, 0.72]
	for stripe_factor in stripe_factors:
		var stripe := PackedVector2Array()
		for index in range(25):
			var t := -0.78 + float(index) * 1.56 / 24.0
			var inside_width := sqrt(maxf(0.0, 0.86 * 0.86 - t * t))
			var bend := 0.06 * sin((t + 0.78) / 1.56 * PI)
			var x := (float(stripe_factor) * inside_width + bend) * r
			stripe.append(Vector2(x, t * r))
		draw_polyline(stripe, Color("5e9d43"), maxf(1.2, r * 0.028), true)


func _draw_watermelon(r: float, color: Color) -> void:
	var body := _ellipse_points(r * 0.92, r * 0.92)
	_draw_shape(body, color)
	for band in range(-2, 3):
		var stripe := PackedVector2Array()
		# Keep the full stroke inside the outline, including at the poles.
		for index in range(33):
			var angle := lerpf(-1.32, 1.32, float(index) / 32.0)
			var x := (float(band) * 0.39 + 0.035 * sin(angle * 9.0)) * cos(angle)
			stripe.append(Vector2(x, sin(angle)) * r * 0.84)
		var band_color := Color("1d7544") if band % 2 == 0 else Color("57b94a")
		draw_polyline(stripe, band_color, maxf(2.0, r * 0.07), true)


func _draw_face(r: float, level: int) -> void:
	var eye_radius := maxf(1.8, r * 0.075)
	var eye_y := r * 0.06
	var eye_spacing := r * (0.27 if level != 2 else 0.30)
	draw_circle(Vector2(-eye_spacing, eye_y), eye_radius, Color("49332f"))
	draw_circle(Vector2(eye_spacing, eye_y), eye_radius, Color("49332f"))
	draw_circle(Vector2(-eye_spacing - eye_radius * 0.25, eye_y - eye_radius * 0.28), eye_radius * 0.25, Color.WHITE)
	draw_circle(Vector2(eye_spacing - eye_radius * 0.25, eye_y - eye_radius * 0.28), eye_radius * 0.25, Color.WHITE)
	draw_arc(Vector2(0, r * 0.18), r * 0.12, 0.15, PI - 0.15, 16, Color("633c38"), maxf(1.2, r * 0.035), true)
	if level in [1, 7]:
		draw_circle(Vector2(-r * 0.47, r * 0.22), r * 0.10, Color(1, 0.52, 0.62, 0.48))
		draw_circle(Vector2(r * 0.47, r * 0.22), r * 0.10, Color(1, 0.52, 0.62, 0.48))


func _draw_leaf(center: Vector2, size: float, color: Color, angle: float) -> void:
	var axis := Vector2(cos(angle), sin(angle))
	var side := Vector2(-axis.y, axis.x)
	var leaf := PackedVector2Array([
		center - axis * size * 0.7,
		center + axis * size * 0.45 + side * size * 0.38,
		center + axis * size * 1.1,
		center + axis * size * 0.35 - side * size * 0.38,
	])
	draw_colored_polygon(leaf, color)
	draw_line(center - axis * size * 0.45, center + axis * size * 0.82, color.darkened(0.28), maxf(1.0, size * 0.07), true)


func _draw_shape(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, OUTLINE, maxf(1.5, float(get_meta("level", 0)) * 0.35 + 1.6), true)
	var level := clampi(int(get_meta("level", 0)), 0, RADII.size() - 1)
	var r: float = RADII[level]
	draw_circle(Vector2(-r * 0.28, -r * 0.30), maxf(1.8, r * 0.12), Color(1, 1, 1, 0.28))


func _ellipse_points(radius_x: float, radius_y: float, center := Vector2.ZERO, segments := 36) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	return points


func _scaled(points: PackedVector2Array, factor: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point * factor)
	return result
