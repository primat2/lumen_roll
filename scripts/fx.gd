extends Node3D
## Small one-shot visual effects: bursts, shockwave rings, telegraphs, and
## floating numbers. Every effect cleans itself up, so gameplay scripts stay tidy.

const Palette = preload("res://scripts/palette.gd")

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("fx_layer")
	_rng.seed = 8802


func burst(pos: Vector3, color: Color, count: int = 24, speed: float = 6.0, size: float = 0.18, lifetime: float = 0.7, gravity: float = -7.0) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = count
	particles.lifetime = lifetime
	particles.explosiveness = 0.94
	particles.randomness = 0.6
	particles.local_coords = false
	particles.position = pos
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.gravity = Vector3(0, gravity, 0)
	particles.initial_velocity_min = speed * 0.38
	particles.initial_velocity_max = speed
	particles.scale_amount_min = size * 0.55
	particles.scale_amount_max = size * 1.5
	particles.angular_velocity_min = -180.0
	particles.angular_velocity_max = 180.0
	particles.color = color
	particles.visibility_aabb = AABB(Vector3(-18, -16, -18), Vector3(36, 32, 36))
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	quad.material = material
	particles.mesh = quad
	particles.material_override = material
	add_child(particles)
	particles.emitting = true
	particles.finished.connect(particles.queue_free)
	# A safety timer in case a particle system is hidden before finishing.
	var particle_id := particles.get_instance_id()
	get_tree().create_timer(lifetime + 1.2).timeout.connect(func() -> void:
		var node := instance_from_id(particle_id)
		if is_instance_valid(node):
			node.queue_free()
	)


func ring_wave(pos: Vector3, color: Color, radius: float, duration: float = 0.48, thickness: float = 0.13) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 1.0 - thickness
	mesh.outer_radius = 1.0
	mesh.rings = 44
	mesh.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 0.86)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.8
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(pos.x, maxf(pos.y, 0.06) + 0.085, pos.z)
	ring.scale = Vector3(radius * 0.18, 0.22, radius * 0.18)
	add_child(ring)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, 0.28, radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


func staggered_ring(pos: Vector3, color: Color, radius: float, delay: float = 0.08, duration: float = 0.5) -> void:
	var timer := get_tree().create_timer(delay)
	timer.timeout.connect(func() -> void:
		if is_inside_tree():
			ring_wave(pos, color, radius, duration)
	)


func telegraph(pos: Vector3, radius: float, windup: float, color: Color = Palette.CORAL) -> void:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.105, pos.z)
	add_child(root)
	var disc_material := StandardMaterial3D.new()
	disc_material.albedo_color = Color(color.r, color.g, color.b, 0.2)
	disc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc_material.no_depth_test = false
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 1.0
	disc_mesh.bottom_radius = 1.0
	disc_mesh.height = 0.035
	disc_mesh.radial_segments = 56
	var disc := MeshInstance3D.new()
	disc.mesh = disc_mesh
	disc.material_override = disc_material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.scale = Vector3(radius, 1.0, radius)
	root.add_child(disc)
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(color.r, color.g, color.b, 0.95)
	ring_material.emission_enabled = true
	ring_material.emission = color
	ring_material.emission_energy_multiplier = 2.0
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.93
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 56
	ring_mesh.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.material_override = ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(0.2, 0.16, 0.2)
	root.add_child(ring)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, 0.2, radius), windup).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(disc_material, "albedo_color:a", 0.42, windup * 0.85)
	tween.tween_property(ring_material, "albedo_color:a", 1.0, windup * 0.5)
	tween.chain().tween_property(disc_material, "albedo_color:a", 0.0, 0.18)
	tween.parallel().tween_property(ring_material, "albedo_color:a", 0.0, 0.18)
	tween.chain().tween_callback(root.queue_free)


func floating_text(pos: Vector3, text: String, color: Color = Palette.CREAM, big: bool = false) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 84 if big else 62
	label.pixel_size = 0.0058
	label.outline_size = 16
	label.modulate = color
	label.outline_modulate = Palette.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.position = pos + Vector3(_rng.randf_range(-0.25, 0.25), 0.8, 0.0)
	label.render_priority = 5
	add_child(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + 1.25, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.15)
	tween.chain().tween_callback(label.queue_free)


func damage_number(pos: Vector3, amount: float, color: Color = Palette.CREAM, big: bool = false) -> void:
	floating_text(pos, "-%d" % int(round(amount)), color, big)


func heal_number(pos: Vector3, amount: float) -> void:
	floating_text(pos, "+%d" % int(round(amount)), Palette.MINT, false)


func pulse_burst(origin: Vector3, radius: float) -> void:
	burst(origin + Vector3(0, 0.4, 0), Palette.GOLD, 42, 8.5, 0.22, 0.65, -3.0)
	ring_wave(origin, Palette.GOLD_SOFT, radius, 0.5, 0.12)
	staggered_ring(origin, Palette.CYAN, radius * 0.68, 0.06, 0.46)
	staggered_ring(origin, Palette.ROSE, radius * 0.4, 0.12, 0.4)


func level_up(origin: Vector3) -> void:
	burst(origin + Vector3(0, 0.7, 0), Palette.GOLD, 46, 7.5, 0.2, 1.0, -2.0)
	burst(origin + Vector3(0, 0.5, 0), Palette.MINT, 24, 5.0, 0.17, 0.9, -3.0)
	ring_wave(origin, Palette.GOLD, 2.2, 0.55, 0.14)
	staggered_ring(origin, Palette.GOLD_SOFT, 3.2, 0.1, 0.55)
	staggered_ring(origin, Palette.MINT, 4.2, 0.2, 0.6)


func death_burst(origin: Vector3, color: Color, large: bool = false) -> void:
	burst(origin + Vector3(0, 0.2, 0), color, 40 if large else 26, 8.0 if large else 6.0, 0.24 if large else 0.18, 0.9, -5.0)
	ring_wave(origin, color, 3.3 if large else 1.7, 0.48)
	if large:
		staggered_ring(origin, Palette.GOLD, 5.2, 0.1, 0.62)


func pickup_sparkle(origin: Vector3, color: Color) -> void:
	burst(origin, color, 13, 3.2, 0.13, 0.52, -3.0)
	ring_wave(origin, color, 1.0, 0.3, 0.12)


func dash_spark(origin: Vector3, direction: Vector3) -> void:
	burst(origin - direction * 0.3 + Vector3(0, -0.2, 0), Palette.GOLD_SOFT, 10, 2.8, 0.13, 0.38, 0.5)
