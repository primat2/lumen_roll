extends Control
## A little animated Lumen emblem, drawn with CanvasItem primitives.

const Palette = preload("res://scripts/palette.gd")

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.31
	# Soft layered halo.
	for i in 4:
		draw_circle(c, r * (1.62 - float(i) * 0.13), Palette.alpha(Palette.GOLD_SOFT, 0.032 + float(i) * 0.021))
	# Tilted luminous orbit around the hero.
	var ring := PackedVector2Array()
	for i in 65:
		var a := float(i) * TAU / 64.0
		var p := _tilted_ellipse(c, r * 1.38, r * 0.47, a, -0.28)
		ring.append(p)
	draw_polyline(ring, Palette.alpha(Palette.CYAN, 0.86), maxf(2.8, r * 0.062), true)
	var orbit_a := _time * 0.62 - 0.3
	var orbit_star := _tilted_ellipse(c, r * 1.38, r * 0.47, orbit_a, -0.28)
	_draw_spark(orbit_star, r * 0.19, Palette.CREAM)
	# Orb glow and body.
	draw_circle(c, r * 1.04, Palette.alpha(Palette.GOLD, 0.25))
	draw_circle(c, r, Color("#ffc75a"))
	draw_circle(c + Vector2(-r * 0.10, -r * 0.12), r * 0.9, Color("#ffdc7a"))
	draw_circle(c + Vector2(-r * 0.27, -r * 0.3), r * 0.63, Color("#ffe9a8"))
	draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.25, Palette.alpha(Color("#fffbe8"), 0.9))
	# Warm swirl on the lower belly.
	var swirl := PackedVector2Array()
	for i in 15:
		var t := float(i) / 14.0
		var a := lerpf(0.25, 2.72, t)
		swirl.append(c + Vector2(cos(a) * r * 0.72, sin(a) * r * 0.59 + r * 0.12))
	draw_polyline(swirl, Palette.alpha(Color("#e89a42"), 0.64), maxf(3.0, r * 0.085), true)
	# Twitchy blink.
	var blink := fposmod(_time, 4.8) > 4.68
	if blink:
		draw_line(c + Vector2(-r * 0.48, r * 0.01), c + Vector2(-r * 0.14, r * 0.01), Color("#2f1d46"), r * 0.09, true)
		draw_line(c + Vector2(r * 0.14, r * 0.01), c + Vector2(r * 0.48, r * 0.01), Color("#2f1d46"), r * 0.09, true)
	else:
		for side in [-1.0, 1.0]:
			var eye := c + Vector2(side * r * 0.31, r * 0.0)
			draw_circle(eye, r * 0.145, Color("#2f1d46"))
			draw_circle(eye + Vector2(-r * 0.035, -r * 0.065), r * 0.052, Palette.WHITE)
			draw_circle(eye + Vector2(r * 0.035, r * 0.055), r * 0.024, Palette.alpha(Palette.CYAN, 0.9))
	# Rosy cheeks.
	draw_circle(c + Vector2(-r * 0.61, r * 0.24), r * 0.145, Palette.alpha(Palette.ROSE, 0.64))
	draw_circle(c + Vector2(r * 0.61, r * 0.24), r * 0.145, Palette.alpha(Palette.ROSE, 0.64))
	# Happy little smile.
	draw_arc(c + Vector2(0, r * 0.2), r * 0.19, 0.28, PI - 0.28, 16, Color("#5c3448"), maxf(2.7, r * 0.073), true)
	# Four-point gilded sprout.
	_draw_spark(c + Vector2(r * 0.12, -r * 1.25), r * 0.29, Palette.GOLD_SOFT)
	draw_polyline(PackedVector2Array([c + Vector2(r * 0.05, -r * 0.96), c + Vector2(r * 0.11, -r * 1.23)]), Palette.GOLD_SOFT, maxf(3.0, r * 0.085), true)
	draw_circle(c + Vector2(r * 0.12, -r * 1.25), r * 0.105, Palette.GOLD)


func _tilted_ellipse(center: Vector2, rx: float, ry: float, a: float, tilt: float) -> Vector2:
	var p := Vector2(cos(a) * rx, sin(a) * ry)
	p = Vector2(p.x * cos(tilt) - p.y * sin(tilt), p.x * sin(tilt) + p.y * cos(tilt))
	return center + p


func _draw_spark(center: Vector2, radius: float, color: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius * 0.27, -radius * 0.25),
		center + Vector2(radius, 0),
		center + Vector2(radius * 0.27, radius * 0.25),
		center + Vector2(0, radius),
		center + Vector2(-radius * 0.27, radius * 0.25),
		center + Vector2(-radius, 0),
		center + Vector2(-radius * 0.27, -radius * 0.25),
	])
	draw_colored_polygon(pts, color)
