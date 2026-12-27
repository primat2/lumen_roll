extends Control
## A painterly little map of Auralune. Gold diamonds mark where the story is
## pointing next, and Pip is the bright arrow at the centre of the action.

const Palette = preload("res://scripts/palette.gd")

var game
var _time := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_font = get_theme_default_font()


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player):
		return
	var c := size * 0.5
	var outer_r := minf(size.x, size.y) * 0.5 - 5.0
	var scale := (outer_r - 10.0) / 35.0

	# Nightglass frame and the floating island underneath.
	draw_circle(c, outer_r, Palette.alpha(Palette.INK, 0.93))
	draw_circle(c, outer_r - 5.0, Color("#263a53"))
	draw_circle(c, 35.0 * scale, Color("#459894"))
	draw_arc(c, 35.0 * scale, 0.0, TAU, 64, Palette.alpha(Palette.MINT, 0.75), 2.4, true)

	# Soft colour washes for the three districts.
	_draw_disc(c, scale, Vector2(-21.0, 2.0), 9.3, Palette.MEADOW)
	_draw_disc(c, scale, Vector2(21.0, 2.0), 9.3, Palette.QUARRY)
	_draw_disc(c, scale, Vector2(0.0, -26.2), 9.45, Color("#564382"))
	_draw_disc(c, scale, Vector2(0.0, 0.0), 9.1, Palette.PLAZA)

	# Cream paths.
	draw_line(_m(c, scale, Vector2(-7.3, 0.8)), _m(c, scale, Vector2(-14.3, 1.55)), Palette.PATH, 3.4 * scale, true)
	draw_line(_m(c, scale, Vector2(7.3, 0.8)), _m(c, scale, Vector2(14.3, 1.55)), Palette.PATH, 3.4 * scale, true)
	draw_line(_m(c, scale, Vector2(0.0, -7.3)), _m(c, scale, Vector2(0.0, -17.3)), Palette.PATH, 3.4 * scale, true)
	# Gate tick.
	draw_line(_m(c, scale, Vector2(-2.3, -12.2)), _m(c, scale, Vector2(2.3, -12.2)), Palette.GOLD if game.flags.get("gate_open", false) else Palette.CORAL, 3.6, true)
	# Sunstone heart.
	draw_circle(_m(c, scale, Vector2(0, 0)), maxf(4.0, 2.15 * scale), Palette.GOLD)

	# Friendly keepers.
	var npc_colors := {"luma": Palette.GOLD, "moss": Palette.MINT, "tinker": Palette.CYAN}
	for id in npc_colors:
		if game.npcs.has(id):
			var p := _m(c, scale, game.npcs[id].global_position)
			draw_circle(p, 4.0, Palette.INK)
			draw_circle(p, 2.7, npc_colors[id])

	# Rumblings and Crystalbacks (tiny coral dots).
	for enemy in game.enemies:
		if is_instance_valid(enemy) and enemy.is_alive():
			var p := _m(c, scale, enemy.global_position)
			if p.distance_to(c) < outer_r - 13.0:
				draw_circle(p, 4.4 if enemy.is_boss else 2.6, Palette.alpha(Palette.INK, 0.72))
				draw_circle(p, 3.3 if enemy.is_boss else 1.7, Palette.CORAL if enemy.is_boss else Palette.alpha(Palette.CORAL, 0.9))

	# Active quest targets shimmer gently.
	var pulse := 1.0 + sin(_time * 4.5) * 0.16
	for target in game.get_quest_targets():
		var world_pos: Vector3 = target["pos"]
		var p := _m(c, scale, world_pos)
		if p.distance_to(c) > outer_r - 10.0:
			continue
		var color: Color = target.get("color", Palette.GOLD_SOFT)
		_draw_diamond(p, 6.8 * pulse, Palette.INK)
		_draw_diamond(p, 4.7 * pulse, color)
		draw_circle(p, 1.6, Palette.CREAM)

	# Pip: a bright arrowhead so orientation is obvious at a glance.
	var pp := _m(c, scale, game.player.global_position)
	var f: Vector3 = game.player.facing_dir
	var d := Vector2(f.x, f.z)
	if d.length() < 0.01:
		d = Vector2(0, -1)
	d = d.normalized()
	var side := Vector2(-d.y, d.x)
	var arrow := PackedVector2Array([
		pp + d * 8.5,
		pp - d * 5.0 + side * 5.4,
		pp - d * 2.0,
		pp - d * 5.0 - side * 5.4,
	])
	draw_colored_polygon(arrow, Palette.INK)
	var inner := PackedVector2Array([
		pp + d * 6.2,
		pp - d * 3.5 + side * 3.8,
		pp - d * 1.3,
		pp - d * 3.5 - side * 3.8,
	])
	draw_colored_polygon(inner, Palette.WHITE)
	draw_circle(pp, 2.0, Palette.GOLD)

	# North marker.
	draw_circle(c + Vector2(0, -outer_r + 14.0), 9.0, Palette.INK)
	draw_string(_font, c + Vector2(-5.0, -outer_r + 19.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.GOLD_SOFT)


func _m(center: Vector2, scale: float, world_pos) -> Vector2:
	if world_pos is Vector2:
		return center + (world_pos as Vector2) * scale
	return center + Vector2(world_pos.x, world_pos.z) * scale


func _draw_disc(center: Vector2, scale: float, world_xz: Vector2, world_radius: float, color: Color) -> void:
	draw_circle(center + world_xz * scale, world_radius * scale, color)


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -radius),
		center + Vector2(radius, 0),
		center + Vector2(0, radius),
		center + Vector2(-radius, 0),
	]), color)
