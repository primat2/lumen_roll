extends CharacterBody3D
## Pip, the little lantern orb. Everything here is tuned to feel bouncy and
## forgiving: gentle acceleration, a snappy Roll Tackle, and no death penalty.

const Palette = preload("res://scripts/palette.gd")

signal stats_changed
signal leveled_up(new_level: int)
signal hurt(amount: float)
signal died
signal dash_started(direction: Vector3)
signal dash_hit(enemy)
signal pulse_requested(origin: Vector3, radius: float, damage: float)
signal sound_requested(sound_name: String)
signal notice_requested(text: String)

const RADIUS := 0.72
const JUMP_SPEED := 8.7
const GRAVITY := 25.0
const DASH_TIME := 0.2
const DASH_SPEED := 20.5
const DASH_COOLDOWN := 0.95
const PULSE_COST := 100.0
const MAX_WORLD_RADIUS := 34.3

var active := false
var camera_yaw := 0.0
var level := 1
var xp := 0
var max_hp := 100.0
var hp := 100.0
var attack_damage := 14.0
var move_speed := 7.3
var stardust := 0
var resonance := 0.0
var star_burst_unlocked := false
var clover_charm := false

var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var invulnerable := 0.0
var dash_dir := Vector3.ZERO
var facing_dir := Vector3(0, 0, -1)
var _hit_this_dash: Dictionary = {}
var _pulse_cooldown := 0.0
var _time := 0.0
var _was_on_floor := true
var _squash_timer := 0.0
var _blink_timer := 2.2
var _blink_clock := 0.0
var _trail: CPUParticles3D
var _visual_root: Node3D
var _body_pivot: Node3D
var _face_root: Node3D
var _eyes: Node3D
var _star: Node3D
var _spark_light: OmniLight3D
var _body_material: StandardMaterial3D
var _body_color := Color("#ffe39b")
var _last_no_spark_notice := -10.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	safe_margin = 0.02
	_build_visuals()
	_build_collision()
	_build_trail()
	# The very first frame should already look cute while the title is fading.
	_visual_root.rotation.y = 0.0
	emit_signal("stats_changed")


func _build_collision() -> void:
	var collider := CollisionShape3D.new()
	collider.name = "BallCollider"
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	collider.shape = sphere
	add_child(collider)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "PipVisual"
	add_child(_visual_root)
	_body_pivot = Node3D.new()
	_body_pivot.name = "RollingBody"
	_visual_root.add_child(_body_pivot)

	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = _body_color
	_body_material.roughness = 0.32
	_body_material.metallic = 0.06
	_body_material.emission_enabled = true
	_body_material.emission = Color("#ffb36b")
	_body_material.emission_energy_multiplier = 0.18
	_mi(_body_pivot, _sphere_mesh(0.72, 32, 18), _body_material, Vector3.ZERO)

	# A bright candy-coloured wrap that rolls with Pip and shows the spin.
	var gold_mat := _solid_mat(Palette.GOLD, 0.9, 0.3, 0.35)
	var cyan_mat := _solid_mat(Palette.CYAN, 1.0, 0.28, 0.22)
	var rose_mat := _solid_mat(Palette.ROSE, 0.4, 0.38, 0.1)
	_mi(_body_pivot, _torus_mesh(0.685, 0.762, 44, 10), gold_mat, Vector3.ZERO, Vector3(1.0, 0.35, 1.0), Vector3(deg_to_rad(62), 0, deg_to_rad(24)))
	_mi(_body_pivot, _torus_mesh(0.69, 0.75, 44, 8), cyan_mat, Vector3.ZERO, Vector3(1.0, 0.32, 1.0), Vector3(deg_to_rad(-48), 0, deg_to_rad(-20)))
	# Three tiny candy freckles on the rolling shell.
	for i in 3:
		var a := float(i) * TAU / 3.0 + 0.5
		var dot := _mi(_body_pivot, _sphere_mesh(0.085, 10, 6), rose_mat, Vector3(cos(a) * 0.65, sin(a * 2.0) * 0.55 + 0.25, sin(a) * 0.65), Vector3(1.0, 0.65, 0.65))
		dot.rotation.y = a

	# A friendly face that stays upright and looks gently in the travel direction.
	_face_root = Node3D.new()
	_face_root.name = "Face"
	_visual_root.add_child(_face_root)
	_eyes = Node3D.new()
	_eyes.name = "Eyes"
	_eyes.position = Vector3(0, 0.16, 0)
	_face_root.add_child(_eyes)
	var eye_white := _solid_mat(Palette.WHITE, 0.18, 0.25, 0.0, true)
	var eye_dark := _solid_mat(Color("#302045"), 0.0, 0.2, 0.0, true)
	var eye_glint := _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.215
		_mi(_eyes, _sphere_mesh(0.16, 18, 10), eye_white, Vector3(x, 0.0, 0.63), Vector3(0.86, 1.14, 0.52))
		_mi(_eyes, _sphere_mesh(0.079, 16, 8), eye_dark, Vector3(x - side * 0.008, 0.0, 0.714), Vector3(0.88, 1.15, 0.55))
		_mi(_eyes, _sphere_mesh(0.027, 10, 6), eye_glint, Vector3(x - side * 0.026, 0.042, 0.752), Vector3.ONE)
		var cheek := _mi(_face_root, _sphere_mesh(0.102, 14, 8), _solid_mat(Palette.ROSE, 0.3, 0.45, 0.0, true), Vector3(side * 0.405, -0.095, 0.585), Vector3(1.0, 0.55, 0.28))
		cheek.rotation.y = side * 0.52
	var mouth_mat := _solid_mat(Color("#5c354a"), 0.0, 0.6, 0.0)
	for mouth_point in [
		[Vector3(-0.085, -0.155, 0.697), 0.031],
		[Vector3(0.0, -0.185, 0.711), 0.036],
		[Vector3(0.085, -0.155, 0.697), 0.031],
	]:
		var mp: Vector3 = mouth_point[0]
		var mr: float = mouth_point[1]
		_mi(_face_root, _sphere_mesh(mr, 8, 5), mouth_mat, mp, Vector3(1.0, 0.8, 0.55))

	# A four-point golden star bobs above Pip like a tiny personal sun.
	_star = Node3D.new()
	_star.name = "LittleStar"
	_star.position = Vector3(0, 1.05, 0)
	_visual_root.add_child(_star)
	var star_mat := _solid_mat(Palette.GOLD, 2.8, 0.22, 0.25)
	_mi(_star, _sphere_mesh(0.115, 12, 6), star_mat, Vector3.ZERO)
	_mi(_star, _sphere_mesh(0.075, 10, 5), star_mat, Vector3(0.145, 0, 0), Vector3(1.75, 0.44, 0.44))
	_mi(_star, _sphere_mesh(0.075, 10, 5), star_mat, Vector3(-0.145, 0, 0), Vector3(1.75, 0.44, 0.44))
	_mi(_star, _sphere_mesh(0.075, 10, 5), star_mat, Vector3(0, 0.135, 0), Vector3(0.44, 1.75, 0.44))
	_mi(_star, _sphere_mesh(0.06, 10, 5), star_mat, Vector3(0, 0, 0.10), Vector3(0.44, 0.44, 1.4))
	_spark_light = OmniLight3D.new()
	_spark_light.name = "PipGlow"
	_spark_light.position = Vector3(0, 1.15, 0)
	_spark_light.light_color = Palette.GOLD_SOFT
	_spark_light.light_energy = 0.58
	_spark_light.omni_range = 4.8
	_spark_light.omni_attenuation = 1.6
	_spark_light.shadow_enabled = false
	_visual_root.add_child(_spark_light)


func _build_trail() -> void:
	_trail = CPUParticles3D.new()
	_trail.name = "RollingSparkles"
	_trail.amount = 26
	_trail.lifetime = 0.55
	_trail.preprocess = 0.2
	_trail.local_coords = false
	_trail.emitting = false
	_trail.direction = Vector3.UP
	_trail.spread = 62.0
	_trail.gravity = Vector3(0, 0.55, 0)
	_trail.initial_velocity_min = 0.2
	_trail.initial_velocity_max = 0.85
	_trail.scale_amount_min = 0.35
	_trail.scale_amount_max = 0.9
	_trail.angular_velocity_min = -90.0
	_trail.angular_velocity_max = 90.0
	_trail.color = Palette.GOLD_SOFT
	_trail.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 8, 10))
	var particle_material := StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_material.billboard_keep_scale = true
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.albedo_color = Color.WHITE
	particle_material.vertex_color_use_as_albedo = true
	particle_material.vertex_color_is_srgb = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	quad.material = particle_material
	_trail.mesh = quad
	_trail.material_override = particle_material
	add_child(_trail)


func _solid_mat(color: Color, emission: float = 0.0, roughness: float = 0.75, metallic: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _mi(parent: Node, mesh: Mesh, material: Material, pos: Vector3, scale: Vector3 = Vector3.ONE, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale = scale
	instance.rotation = rotation
	parent.add_child(instance)
	return instance


func _sphere_mesh(radius: float, segments: int = 16, rings: int = 8) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


func _torus_mesh(inner: float, outer: float, rings: int = 32, ring_segments: int = 8) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	return mesh


func _physics_process(delta: float) -> void:
	_time += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	_pulse_cooldown = maxf(0.0, _pulse_cooldown - delta)

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		velocity.x = dash_dir.x * DASH_SPEED
		velocity.z = dash_dir.z * DASH_SPEED
		if dash_timer == 0.0:
			velocity.x *= 0.78
			velocity.z *= 0.78
	elif active:
		var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var cam_forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
		var cam_right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
		var wish_dir := cam_right * input_vector.x + cam_forward * (-input_vector.y)
		if wish_dir.length() > 1.0:
			wish_dir = wish_dir.normalized()
		var target_speed := wish_dir * move_speed
		var acceleration := 54.0 if is_on_floor() else 27.0
		velocity.x = move_toward(velocity.x, target_speed.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, target_speed.z, acceleration * delta)
		if wish_dir.length() > 0.15:
			facing_dir = wish_dir.normalized()
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_SPEED
			_squash_timer = 0.14
			emit_signal("sound_requested", "jump")
		if Input.is_action_just_pressed("dash"):
			_start_dash(wish_dir)
		if Input.is_action_just_pressed("pulse"):
			_try_pulse()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 48.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 48.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5

	var pre_land_velocity := velocity.y
	move_and_slide()
	if is_on_floor() and not _was_on_floor and pre_land_velocity < -5.0:
		_squash_timer = 0.16
		emit_signal("sound_requested", "land")
	_was_on_floor = is_on_floor()
	_clamp_to_island()
	if dash_timer > 0.0:
		_check_dash_hits()


func _start_dash(wish_dir: Vector3) -> void:
	if dash_cooldown_timer > 0.0 or dash_timer > 0.0:
		return
	var direction := wish_dir
	direction.y = 0.0
	if direction.length() < 0.1:
		direction = facing_dir
	direction = direction.normalized()
	dash_dir = direction
	facing_dir = direction
	dash_timer = DASH_TIME
	dash_cooldown_timer = DASH_COOLDOWN
	_hit_this_dash.clear()
	emit_signal("dash_started", direction)
	emit_signal("sound_requested", "dash")


func _check_dash_hits() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if not enemy.is_alive():
			continue
		var enemy_id: int = enemy.get_instance_id()
		if _hit_this_dash.has(enemy_id):
			continue
		var hit_radius: float = RADIUS + float(enemy.contact_radius) + 0.42
		if global_position.distance_to(enemy.global_position) <= hit_radius:
			_hit_this_dash[enemy_id] = true
			var did_hit: bool = enemy.take_damage(attack_damage * 1.5, global_position, dash_dir)
			if did_hit:
				resonance = clampf(resonance + 16.0, 0.0, PULSE_COST)
				velocity = -dash_dir * 5.2 + Vector3.UP * 4.3
				dash_timer = 0.0
				dash_cooldown_timer = minf(dash_cooldown_timer, 0.32)
				emit_signal("dash_hit", enemy)
				emit_signal("stats_changed")
				emit_signal("sound_requested", "bonk")
				break


func _try_pulse() -> void:
	if _pulse_cooldown > 0.0:
		return
	if not star_burst_unlocked:
		_notice("Star Burst is still sleeping. Tinker in Prism Hollow may know how to wake it!", 3.5)
		emit_signal("sound_requested", "deny")
		return
	if resonance < PULSE_COST:
		_notice("Your spark meter is still filling — dash into grumbles and collect stardust!", 3.0)
		emit_signal("sound_requested", "deny")
		return
	resonance = 0.0
	_pulse_cooldown = 0.45
	var pulse_damage := 42.0 + float(level) * 5.0
	emit_signal("pulse_requested", global_position, 6.5, pulse_damage)
	emit_signal("sound_requested", "pulse")
	emit_signal("stats_changed")


func _notice(text: String, cooldown: float = 0.0) -> void:
	if cooldown > 0.0 and _time - _last_no_spark_notice < cooldown:
		return
	_last_no_spark_notice = _time
	emit_signal("notice_requested", text)


func take_damage(amount: float, source_position: Vector3) -> bool:
	if not active or invulnerable > 0.0 or hp <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	invulnerable = 0.95
	resonance = maxf(0.0, resonance - 10.0)
	var away := global_position - source_position
	away.y = 0.0
	if away.length() < 0.05:
		away = -facing_dir
	away = away.normalized()
	velocity = away * 8.2 + Vector3.UP * 4.2
	dash_timer = 0.0
	emit_signal("hurt", amount)
	emit_signal("sound_requested", "hurt")
	emit_signal("stats_changed")
	if hp <= 0.0:
		active = false
		_trail.emitting = false
		emit_signal("died")
	return true


func heal(amount: float) -> void:
	hp = clampf(hp + amount, 0.0, max_hp)
	emit_signal("stats_changed")


func heal_full() -> void:
	hp = max_hp
	emit_signal("stats_changed")


func add_resonance(amount: float) -> void:
	resonance = clampf(resonance + amount, 0.0, PULSE_COST)
	emit_signal("stats_changed")


func add_stardust(amount: int) -> void:
	stardust += amount
	add_resonance(float(amount) * 2.0)
	emit_signal("stats_changed")


func xp_needed() -> int:
	return 30 + (level - 1) * 26


func gain_xp(amount: int) -> int:
	xp += amount
	var levels_gained := 0
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		max_hp += 12.0
		attack_damage += 3.0
		move_speed = minf(9.0, move_speed + 0.12)
		hp = max_hp
		levels_gained += 1
		emit_signal("leveled_up", level)
	emit_signal("stats_changed")
	return levels_gained


func apply_clover_charm() -> void:
	if clover_charm:
		return
	clover_charm = true
	max_hp += 20.0
	hp = max_hp
	emit_signal("stats_changed")


func _clamp_to_island() -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() <= MAX_WORLD_RADIUS:
		return
	var outward := flat.normalized()
	var clamped := outward * MAX_WORLD_RADIUS
	global_position.x = clamped.x
	global_position.z = clamped.y
	var outward_speed := velocity.x * outward.x + velocity.z * outward.y
	if outward_speed > 0.0:
		velocity.x -= outward.x * outward_speed
		velocity.z -= outward.y * outward_speed
	velocity.x *= 0.93
	velocity.z *= 0.93


func _process(delta: float) -> void:
	_time += delta
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var target_yaw := atan2(facing_dir.x, facing_dir.z)
	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, 1.0 - exp(-13.0 * delta))
	if is_on_floor() and horizontal_speed > 0.25:
		_body_pivot.rotate(Vector3.RIGHT, horizontal_speed * delta / RADIUS)
	elif not is_on_floor():
		_body_pivot.rotate(Vector3.RIGHT, horizontal_speed * delta / RADIUS * 0.45)

	_squash_timer = maxf(0.0, _squash_timer - delta)
	var target_scale := Vector3.ONE
	if dash_timer > 0.0:
		target_scale = Vector3(0.94, 0.93, 1.11)
	elif _squash_timer > 0.0 and is_on_floor():
		target_scale = Vector3(1.07, 0.9, 1.07)
	elif not is_on_floor():
		target_scale = Vector3(0.96, 1.06, 0.96)
	_body_pivot.scale = _body_pivot.scale.lerp(target_scale, 1.0 - exp(-14.0 * delta))
	# Eyes stay upright and blink now and then.
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.6, 5.5)
		_blink_clock = 0.13
	if _blink_clock > 0.0:
		_blink_clock = maxf(0.0, _blink_clock - delta)
		_eyes.scale.y = 0.12
	else:
		_eyes.scale.y = 1.0
	_eyes.position.y = 0.16 + sin(_time * 3.3) * 0.012
	_star.position.y = 1.05 + sin(_time * 2.8) * 0.075
	_star.rotation.y += delta * 1.5
	_star.scale = Vector3.ONE * (0.95 + sin(_time * 3.1) * 0.07)
	_visual_root.position.y = 0.015 + sin(_time * 3.0) * 0.022
	_spark_light.light_energy = 0.56 + sin(_time * 2.4) * 0.07
	# Warm flash when Pip gets bonked.
	var flash := clampf((invulnerable - 0.58) / 0.37, 0.0, 1.0)
	_body_material.albedo_color = _body_color.lerp(Palette.CORAL, flash * 0.72)
	_body_material.emission_energy_multiplier = 0.18 + flash * 0.8
	if is_instance_valid(_trail):
		_trail.emitting = active and is_on_floor() and horizontal_speed > 2.2


func set_active(value: bool) -> void:
	active = value
	if not active and is_instance_valid(_trail):
		_trail.emitting = false


func reset_for_new_game(spawn_position: Vector3) -> void:
	active = false
	level = 1
	xp = 0
	max_hp = 100.0
	hp = 100.0
	attack_damage = 14.0
	move_speed = 7.3
	stardust = 0
	resonance = 0.0
	star_burst_unlocked = false
	clover_charm = false
	dash_timer = 0.0
	dash_cooldown_timer = 0.0
	invulnerable = 0.0
	facing_dir = Vector3(0, 0, -1)
	velocity = Vector3.ZERO
	_hit_this_dash.clear()
	global_position = spawn_position
	_visual_root.rotation.y = 0.0
	_body_pivot.basis = Basis.IDENTITY
	_trail.emitting = false
	emit_signal("stats_changed")


func respawn(spawn_position: Vector3) -> void:
	hp = max_hp
	resonance = 0.0
	dash_timer = 0.0
	dash_cooldown_timer = 0.0
	invulnerable = 1.4
	velocity = Vector3.ZERO
	global_position = spawn_position
	facing_dir = Vector3(0, 0, -1)
	_visual_root.rotation.y = 0.0
	set_active(true)
	emit_signal("stats_changed")


func get_save_data() -> Dictionary:
	return {
		"level": level,
		"xp": xp,
		"hp": hp,
		"max_hp": max_hp,
		"attack_damage": attack_damage,
		"move_speed": move_speed,
		"stardust": stardust,
		"resonance": resonance,
		"star_burst_unlocked": star_burst_unlocked,
		"clover_charm": clover_charm,
		"position": [global_position.x, global_position.y, global_position.z],
	}


func apply_save_data(data: Dictionary) -> void:
	level = int(data.get("level", 1))
	xp = int(data.get("xp", 0))
	max_hp = float(data.get("max_hp", 100.0))
	hp = clampf(float(data.get("hp", max_hp)), 1.0, max_hp)
	attack_damage = float(data.get("attack_damage", 14.0))
	move_speed = float(data.get("move_speed", 7.3))
	stardust = int(data.get("stardust", 0))
	resonance = clampf(float(data.get("resonance", 0.0)), 0.0, 100.0)
	star_burst_unlocked = bool(data.get("star_burst_unlocked", false))
	clover_charm = bool(data.get("clover_charm", false))
	var pos_data: Variant = data.get("position", null)
	if pos_data is Array and pos_data.size() >= 3:
		global_position = Vector3(float(pos_data[0]), float(pos_data[1]), float(pos_data[2]))
	velocity = Vector3.ZERO
	dash_timer = 0.0
	invulnerable = 0.8
	emit_signal("stats_changed")
